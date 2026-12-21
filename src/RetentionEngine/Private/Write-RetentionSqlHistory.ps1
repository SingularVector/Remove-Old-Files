function Write-RetentionSqlHistory
{
    param(
        [string]$ServerInstance,
        [string]$Database,
        [pscredential]$Credential,
        [switch]$TrustServerCertificate,
        [ValidateSet('StartJob', 'StartRule', 'CompleteRule', 'CompleteJob')]
        [string]$Operation,
        [object]$Job,
        [object]$Rule,
        [object]$Entry
    )

    $id = $Job.RunId
    $definitions = switch ($Operation)
    {
        StartJob
        {
            $query = @'
INSERT INTO dbo.CleanupJobRuns
    (RunId, JobName, MachineName, StartedAtUtc, Status, ConfiguredRuleCount, EnabledRuleCount)
OUTPUT INSERTED.RunId AS HistoryId
VALUES (@RunId, @JobName, @MachineName, @StartedAtUtc, N'Running', @ConfiguredRuleCount, @EnabledRuleCount);
'@
            @('RunId', 'Guid', 0, $id),
            @('JobName', 'String', 128, $Job.JobName),
            @('MachineName', 'String', 128, $Job.ExecutionHost),
            @('StartedAtUtc', 'DateTime2', 0, $Job.StartedAtUtc),
            @('ConfiguredRuleCount', 'Int32', 0, $Job.ConfiguredRuleCount),
            @('EnabledRuleCount', 'Int32', 0, $Job.EnabledRuleCount)
        }
        StartRule
        {
            $id = $Entry.RuleRunId
            $query = @'
INSERT INTO dbo.CleanupRuleRuns
    (RuleRunId, RunId, RuleId, CleanupPath, FilePattern, RetentionDays, IncludeSubfolders, StartedAtUtc, Status)
OUTPUT INSERTED.RuleRunId AS HistoryId
VALUES (@RuleRunId, @RunId, @RuleId, @CleanupPath, @FilePattern, @RetentionDays, @IncludeSubfolders, @StartedAtUtc, N'Running');
'@
            @('RuleRunId', 'Guid', 0, $id),
            @('RunId', 'Guid', 0, $Job.RunId),
            @('RuleId', 'Guid', 0, $Rule.RuleId),
            @('CleanupPath', 'String', 2048, $Rule.Policy.RootPath),
            @('FilePattern', 'String', 66, $Rule.Policy.FilePattern),
            @('RetentionDays', 'Int32', 0, $Rule.Policy.RetentionDays),
            @('IncludeSubfolders', 'Boolean', 0, $Rule.Policy.Recurse),
            @('StartedAtUtc', 'DateTime2', 0, $Entry.StartedAtUtc)
        }
        CompleteRule
        {
            $id = $Entry.RuleRunId
            $execution = $Entry.ExecutionResult
            $planned = $deleted = $bytes = $skipped = 0
            $errors = 1
            $messages = [Collections.Generic.List[string]]::new()
            if ($Entry.ErrorMessage)
            {
                $messages.Add($Entry.ErrorMessage)
            }
            if ($null -ne $execution)
            {
                $planned = $execution.PlannedCount
                $deleted = $execution.DeletedCount
                $bytes = $execution.DeletedBytesObserved
                $skipped = $execution.SkippedCount
                $errors = $execution.ErrorCount + $execution.ScanReport.ErrorCount
                foreach ($action in $execution.Actions)
                {
                    if ($action.Status -eq 'Failed')
                    {
                        $messages.Add("$($action.Path): $($action.Message)")
                    }
                }
                foreach ($scanError in $execution.ScanReport.Errors)
                {
                    $messages.Add("$($scanError.Path): $($scanError.Message)")
                }
            }
            $message = if ($messages.Count -gt 0)
            {
                $messages -join [Environment]::NewLine
            }
            else
            {
                [DBNull]::Value
            }
            $query = @'
UPDATE dbo.CleanupRuleRuns
SET EndedAtUtc = @EndedAtUtc, Status = @Status, PlannedCount = @PlannedCount,
    DeletedCount = @DeletedCount, DeletedBytesObserved = @DeletedBytesObserved,
    SkippedCount = @SkippedCount, ErrorCount = @ErrorCount,
    HadExceptions = @HadExceptions, ErrorMessage = @ErrorMessage
OUTPUT INSERTED.RuleRunId AS HistoryId
WHERE RuleRunId = @RuleRunId AND RunId = @RunId AND Status = N'Running';
'@
            @('RuleRunId', 'Guid', 0, $id),
            @('RunId', 'Guid', 0, $Job.RunId),
            @('EndedAtUtc', 'DateTime2', 0, $Entry.EndedAtUtc),
            @('Status', 'String', 32, $Entry.Status),
            @('PlannedCount', 'Int64', 0, [long]$planned),
            @('DeletedCount', 'Int64', 0, [long]$deleted),
            @('DeletedBytesObserved', 'Int64', 0, [long]$bytes),
            @('SkippedCount', 'Int64', 0, [long]$skipped),
            @('ErrorCount', 'Int64', 0, [long]$errors),
            @('HadExceptions', 'Boolean', 0, $Entry.HadExceptions),
            @('ErrorMessage', 'String', -1, $message)
        }
        CompleteJob
        {
            $query = @'
UPDATE dbo.CleanupJobRuns
SET EndedAtUtc = @EndedAtUtc, Status = @Status, ProcessedRuleCount = @ProcessedRuleCount,
    UnattemptedRuleCount = @UnattemptedRuleCount, PlannedCount = @PlannedCount,
    DeletedCount = @DeletedCount, DeletedBytesObserved = @DeletedBytesObserved,
    SkippedCount = @SkippedCount, ErrorCount = @ErrorCount
OUTPUT INSERTED.RunId AS HistoryId
WHERE RunId = @RunId AND Status = N'Running';
'@
            @('RunId', 'Guid', 0, $id),
            @('EndedAtUtc', 'DateTime2', 0, $Job.EndedAtUtc),
            @('Status', 'String', 32, $Job.Status),
            @('ProcessedRuleCount', 'Int32', 0, $Job.ProcessedRuleCount),
            @('UnattemptedRuleCount', 'Int32', 0, $Job.UnattemptedRuleCount),
            @('PlannedCount', 'Int64', 0, [long]$Job.PlannedCount),
            @('DeletedCount', 'Int64', 0, [long]$Job.DeletedCount),
            @('DeletedBytesObserved', 'Int64', 0, [long]$Job.DeletedBytesObserved),
            @('SkippedCount', 'Int64', 0, [long]$Job.SkippedCount),
            @('ErrorCount', 'Int64', 0, [long]$Job.ErrorCount)
        }
    }

    $parameters = foreach ($definition in $definitions)
    {
        [pscustomobject](
            @{
                Name   = '@' + $definition[0]
                DbType = [Data.DbType]$definition[1]
                Size   = $definition[2]
                Value  = $definition[3]
            }
        )
    }

    $rows = @(Invoke-RetentionSqlQuery -ServerInstance $ServerInstance -Database $Database -Credential $Credential -TrustServerCertificate:$TrustServerCertificate -Query $query -Parameters @($parameters))
    if ($rows.Count -ne 1 -or [guid]$rows[0].HistoryId -ne $id)
    {
        throw "History operation $Operation was not confirmed for $id."
    }
}
