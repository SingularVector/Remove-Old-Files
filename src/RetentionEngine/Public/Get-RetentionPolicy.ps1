function Get-RetentionPolicy
{
    <#
    .SYNOPSIS
    Lists SQL cleanup rule configuration.
    .DESCRIPTION
    Returns the seven configuration columns, including RuleId and Enabled. Includes
    disabled rules by default. Does not scan files or read or modify run history.
    .PARAMETER ServerInstance
    SQL Server instance hosting the automation database.
    .PARAMETER Database
    Existing database containing dbo.CleanupRules.
    .PARAMETER JobName
    Optional job-name filter, using the database collation.
    .PARAMETER RuleId
    Optional unique rule identifier. An unknown identifier returns no rows.
    .PARAMETER EnabledOnly
    Returns only enabled rules.
    .PARAMETER Credential
    Optional SQL login; omit to use the current Windows identity.
    .PARAMETER TrustServerCertificate
    Opt-in for isolated labs: encrypts SQL traffic but skips server certificate validation.
    .EXAMPLE
    Get-RetentionPolicy -ServerInstance SQL01 -Database Automation -JobName AppLogs
    Lists all rules for AppLogs, including disabled rules.
    .EXAMPLE
    Get-RetentionPolicy -ServerInstance SQL01 -Database Automation -RuleId $ruleId
    Finds a single rule by its unique identifier.
    #>
    [CmdletBinding(DefaultParameterSetName = 'All')]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ServerInstance,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Database,

        [Parameter(Mandatory, ParameterSetName = 'Job')]
        [ValidateLength(1, 128)]
        [string]$JobName,

        [Parameter(Mandatory, ParameterSetName = 'Rule')]
        [guid]$RuleId,

        [switch]$EnabledOnly,
        [pscredential]$Credential,
        [switch]$TrustServerCertificate
    )

    if ([string]::IsNullOrWhiteSpace($ServerInstance) -or [string]::IsNullOrWhiteSpace($Database))
    {
        throw [ArgumentException]::new('ServerInstance and Database must not be blank.')
    }

    $query = @'
SELECT RuleId, JobName, CleanupPath, FileExtension, RetentionDays, IncludeSubfolders, Enabled
FROM dbo.CleanupRules
WHERE 1 = 1
'@

    $parameters = @()

    switch ($PSCmdlet.ParameterSetName)
    {
        Job
        {
            if ([string]::IsNullOrWhiteSpace($JobName))
            {
                throw [ArgumentException]::new('JobName must not be blank.')
            }

            $query += "`nAND JobName = @JobName"
            $parameters = @(
                [pscustomobject](
                    @{
                        Name   = '@JobName'
                        DbType = [Data.DbType]::String
                        Size   = 128
                        Value  = $JobName
                    }
                )
            )
        }
        Rule
        {
            if ($RuleId -eq [guid]::Empty)
            {
                throw [ArgumentException]::new('RuleId must not be empty.')
            }

            $query += "`nAND RuleId = @RuleId"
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
        }
    }

    if ($EnabledOnly)
    {
        $query += "`nAND Enabled = 1"
    }

    $query += "`nORDER BY JobName, RuleId;"

    Invoke-RetentionSqlQuery -ServerInstance $ServerInstance -Database $Database -Credential $Credential -TrustServerCertificate:$TrustServerCertificate -Query $query -Parameters $parameters
}
