function Set-RetentionSqlPolicyState
{
    param(
        [string]$ServerInstance,
        [string]$Database,
        [guid]$RuleId,
        [pscredential]$Credential,
        [switch]$TrustServerCertificate,
        [ValidateSet('Enable', 'Disable', 'Remove')]
        [string]$Operation
    )

    # All three operations target exactly one configuration row, never its history.
    $parameters = @(
        [pscustomobject](
            @{
                Name   = '@RuleId'
                DbType = [Data.DbType]::Guid
                Size   = 0
                Value  = $RuleId
            }
        )
    )

    if ($Operation -eq 'Remove')
    {
        $query = @'
DELETE FROM dbo.CleanupRules
OUTPUT DELETED.*
WHERE RuleId = @RuleId;
'@
    }
    else
    {
        $query = @'
UPDATE dbo.CleanupRules
SET Enabled = @Enabled
OUTPUT INSERTED.*
WHERE RuleId = @RuleId;
'@

        $parameters += [pscustomobject](
            @{
                Name   = '@Enabled'
                DbType = [Data.DbType]::Boolean
                Size   = 0
                Value  = ($Operation -eq 'Enable')
            }
        )
    }

    # OUTPUT returns the affected configuration; never report success on a missing row.
    $rows = @(Invoke-RetentionSqlQuery -ServerInstance $ServerInstance -Database $Database -Credential $Credential -TrustServerCertificate:$TrustServerCertificate -Query $query -Parameters $parameters)

    if ($rows.Count -ne 1 -or $rows[0].RuleId -ne $RuleId)
    {
        throw "Rule $RuleId was not found or the $Operation operation was not confirmed."
    }

    return $rows[0]
}
