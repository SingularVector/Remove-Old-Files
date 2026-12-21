function Invoke-RetentionSqlJob
{
    param(
        [string]$ServerInstance,
        [string]$Database,
        [string]$JobName,
        [pscredential]$Credential,
        [switch]$TrustServerCertificate,
        [bool]$Execute,
        [bool]$Preview,
        [hashtable]$Confirmation
    )

    $connection =
    @{
        ServerInstance         = $ServerInstance
        Database               = $Database
        Credential             = $Credential
        TrustServerCertificate = [bool]$TrustServerCertificate
    }

    $definition = Get-RetentionSqlJobDefinition @connection -JobName $JobName

    # Preflight the history tables before any deletion; no writes occur for previews.
    $recordHistory = $Execute -and -not $Preview -and $definition.Rules.Count -gt 0
    if ($recordHistory)
    {
        $permissionQuery = @'
SELECT CASE WHEN
    HAS_PERMS_BY_NAME(N'dbo.CleanupJobRuns', N'OBJECT', N'SELECT') = 1 AND
    HAS_PERMS_BY_NAME(N'dbo.CleanupJobRuns', N'OBJECT', N'INSERT') = 1 AND
    HAS_PERMS_BY_NAME(N'dbo.CleanupJobRuns', N'OBJECT', N'UPDATE') = 1 AND
    HAS_PERMS_BY_NAME(N'dbo.CleanupRuleRuns', N'OBJECT', N'SELECT') = 1 AND
    HAS_PERMS_BY_NAME(N'dbo.CleanupRuleRuns', N'OBJECT', N'INSERT') = 1 AND
    HAS_PERMS_BY_NAME(N'dbo.CleanupRuleRuns', N'OBJECT', N'UPDATE') = 1
THEN 1 ELSE 0 END AS CanRecordStatus;
'@

        $permission = @(Invoke-RetentionSqlQuery @connection -Query $permissionQuery)

        if ($permission.Count -ne 1 -or $permission[0].CanRecordStatus -ne 1)
        {
            throw 'The SQL account cannot read, insert and update history tables. No cleanup was attempted.'
        }
    }

    $mode = switch ($true)
    {
        {
            $Preview
        }
        {
            'WhatIf'
            break
        }
        {
            $Execute
        }
        {
            'Execute'
            break
        }
        default
        {
            'ReportOnly'
        }
    }

    $results = [Collections.Generic.List[object]]::new()

    $errors = [Collections.Generic.List[object]]::new()

    $job = [pscustomobject](
        @{
            RunId                = $null
            HistoryRecorded      = $false
            JobName              = $JobName
            Mode                 = $mode
            Status               = 'Completed'
            ExecutionHost        = [Environment]::MachineName
            StartedAtUtc         = [datetime]::UtcNow
            EndedAtUtc           = $null
            ConfiguredRuleCount  = $definition.ConfiguredRuleCount
            EnabledRuleCount     = $definition.Rules.Count
            ProcessedRuleCount   = 0
            UnattemptedRuleCount = $definition.Rules.Count
            PlannedCount         = 0
            DeletedCount         = 0
            DeletedBytesObserved = [long]0
            SkippedCount         = 0
            ErrorCount           = 0
            Rules                = @()
            Errors               = @()
        }
    )

    if ($recordHistory)
    {
        $job.RunId = [guid]::NewGuid()
        Write-RetentionSqlHistory @connection -Operation StartJob -Job $job
    }

    foreach ($rule in $definition.Rules)
    {
        $entry = [pscustomobject](
            @{
                RuleId          = $rule.RuleId
                RuleRunId       = $null
                StartedAtUtc    = [datetime]::UtcNow
                EndedAtUtc      = $null
                Status          = 'Failed'
                HadExceptions   = $false
                StatusRecorded  = $false
                ExecutionResult = $null
                ErrorMessage    = $null
            }
        )

        if ($recordHistory)
        {
            $entry.RuleRunId = [guid]::NewGuid()
            try
            {
                Write-RetentionSqlHistory @connection -Operation StartRule -Job $job -Rule $rule -Entry $entry
            }
            catch
            {
                $job.ErrorCount++
                $errors.Add([pscustomobject](
                        @{
                            RuleId    = $rule.RuleId
                            Operation = 'StartRuleHistory'
                            Message   = $_.Exception.Message
                        }
                    ))
                break
            }
        }

        try
        {
            # Preserve the caller's confirmation choice and run one fresh scan at a time.
            $cleanup =
            @{
                Policy  = $rule.Policy
                Execute = $Execute
                WhatIf  = $Preview
            }

            foreach ($name in $Confirmation.Keys)
            {
                $cleanup[$name] = $Confirmation[$name]
            }

            $execution = Invoke-RetentionCleanup @cleanup

            $entry.ExecutionResult = $execution

            $entry.Status = $execution.Status

            $entry.HadExceptions = ($execution.ErrorCount -gt 0 -or $execution.ScanReport.ErrorCount -gt 0 -or $execution.Status -in 'Failed', 'Blocked')

            $job.PlannedCount += $execution.PlannedCount

            $job.DeletedCount += $execution.DeletedCount

            $job.DeletedBytesObserved += $execution.DeletedBytesObserved

            $job.SkippedCount += $execution.SkippedCount

            $job.ErrorCount += $execution.ErrorCount + $execution.ScanReport.ErrorCount
        }
        catch
        {
            $entry.HadExceptions = $true

            $entry.ErrorMessage = $_.Exception.Message

            $job.ErrorCount++
        }

        $entry.EndedAtUtc = [datetime]::UtcNow

        $results.Add($entry)

        $job.ProcessedRuleCount++

        $job.UnattemptedRuleCount--

        if ($recordHistory)
        {
            try
            {
                Write-RetentionSqlHistory @connection -Operation CompleteRule -Job $job -Rule $rule -Entry $entry

                $entry.StatusRecorded = $true
            }
            catch
            {
                $entry.ErrorMessage = $_.Exception.Message

                $job.ErrorCount++

                $errors.Add([pscustomobject](
                        @{
                            RuleId    = $rule.RuleId
                            Operation = 'CompleteRuleHistory'
                            Message   = $_.Exception.Message
                        }
                    ))

                # Deletions cannot be rolled back. Do not retry or continue deleting
                # when the database can no longer record the work already attempted.
                break
            }
        }
    }

    $completed = @($results | Where-Object Status -EQ 'Completed').Count

    $failed = @($results | Where-Object Status -In 'Failed', 'Blocked').Count

    $job.Status = switch ($true)
    {
        {
            $definition.Rules.Count -eq 0
        }
        {
            'Disabled'
            break
        }
        {
            $errors.Count -gt 0 -or $failed -gt 0
        }
        {
            if ($job.DeletedCount -gt 0 -or ($completed -gt 0 -and $errors.Count -eq 0))
            {
                'Partial'
            }
            else
            {
                'Failed'
            }

            break
        }
        {
            $completed -ne $definition.Rules.Count
        }
        {
            'Partial'
            break
        }
        default
        {
            'Completed'
        }
    }

    $job.EndedAtUtc = [datetime]::UtcNow

    $job.Rules = $results.ToArray()

    # Leave an uncertified history row Running if any history operation was uncertain.
    # Never claim a completed job when the history store did not acknowledge the writes.
    if ($recordHistory -and $errors.Count -eq 0)
    {
        try
        {
            Write-RetentionSqlHistory @connection -Operation CompleteJob -Job $job
            $job.HistoryRecorded = $true
        }
        catch
        {
            $job.ErrorCount++
            $job.Status = 'Failed'
            if ($job.DeletedCount -gt 0)
            {
                $job.Status = 'Partial'
            }
            $errors.Add([pscustomobject](
                    @{
                        RuleId    = $null
                        Operation = 'CompleteJobHistory'
                        Message   = $_.Exception.Message
                    }
                ))
        }
    }

    $job.Errors = $errors.ToArray()

    return $job
}
