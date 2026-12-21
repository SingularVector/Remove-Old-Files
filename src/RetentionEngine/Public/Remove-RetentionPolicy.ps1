function Remove-RetentionPolicy
{
    <#
    .SYNOPSIS
    Removes one SQL cleanup rule from configuration.
    .DESCRIPTION
    Deletes the configuration row and returns its former values.
    Returns the affected configuration. Preserves all existing run history and does
    not scan or delete files. Stop the scheduled job before editing its rules;
    this command does not interrupt an execution that has already loaded them.
    An unknown RuleId raises an error. WhatIf does not contact SQL Server.
    .PARAMETER ServerInstance
    SQL Server instance hosting the automation database.
    .PARAMETER Database
    Existing database containing dbo.CleanupRules.
    .PARAMETER RuleId
    Unique identifier of the configuration row.
    .PARAMETER Credential
    Optional SQL login; omit to use the current Windows identity.
    .PARAMETER TrustServerCertificate
    Opt-in for isolated labs: encrypts SQL traffic but skips server certificate validation.
    .EXAMPLE
    Remove-RetentionPolicy -ServerInstance SQL01 -Database Automation -RuleId $ruleId -WhatIf
    Previews the configuration change without contacting SQL Server.
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$ServerInstance,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Database,

        [Parameter(Mandatory)]
        [guid]$RuleId,

        [pscredential]$Credential,
        [switch]$TrustServerCertificate
    )

    if ([string]::IsNullOrWhiteSpace($ServerInstance) -or [string]::IsNullOrWhiteSpace($Database))
    {
        throw [ArgumentException]::new('ServerInstance and Database must not be blank.')
    }

    if ($RuleId -eq [guid]::Empty)
    {
        throw [ArgumentException]::new('RuleId must not be empty.')
    }

    if ($PSCmdlet.ShouldProcess("$ServerInstance/$Database : $RuleId", 'Remove cleanup rule'))
    {
        Set-RetentionSqlPolicyState -ServerInstance $ServerInstance -Database $Database -RuleId $RuleId -Credential $Credential -TrustServerCertificate:$TrustServerCertificate -Operation Remove
    }
}
