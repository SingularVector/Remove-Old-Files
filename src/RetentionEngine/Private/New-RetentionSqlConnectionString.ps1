function New-RetentionSqlConnectionString
{
    param(
        [string]$ServerInstance,
        [string]$Database,
        [switch]$SqlAuthentication,
        [switch]$TrustServerCertificate
    )

    $builder = [System.Data.Common.DbConnectionStringBuilder]::new()
    $builder['Data Source'] = $ServerInstance
    $builder['Initial Catalog'] = $Database
    $builder['Integrated Security'] = -not $SqlAuthentication
    $builder['Encrypt'] = $true
    $builder['TrustServerCertificate'] = [bool]$TrustServerCertificate
    $builder['Connect Timeout'] = 15
    $builder['Application Name'] = 'Remove-Old-Files'
    $builder['Persist Security Info'] = $false
    return $builder.ConnectionString
}
