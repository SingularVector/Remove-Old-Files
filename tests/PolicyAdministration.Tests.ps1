BeforeAll (
    {
        Import-Module (Join-Path $PSScriptRoot '../src/RetentionEngine/RetentionEngine.psd1') -Force
    }
)

Describe 'SQL cleanup rule administration' (
    {
        BeforeEach (
            {
                $script:connection =
                @{
                    ServerInstance         = 'SQL01'
                    Database               = 'Automation'
                    TrustServerCertificate = $true
                }

                $script:id = [guid]'0e3db0b5-617e-43f7-b357-019bc7865c22'

                Mock Invoke-RetentionSqlQuery -ModuleName RetentionEngine (
                    {
                        [pscustomobject](
                            @{
                                RuleId  = [guid]'0e3db0b5-617e-43f7-b357-019bc7865c22'
                                JobName = 'AppLogs'
                                Enabled = $false
                            }
                        )
                    }
                )
            }
        )

        It 'lists configuration including disabled rows without touching history' (
            {
                $rule = Get-RetentionPolicy @connection
                $rule.RuleId | Should -Be $id
                $rule.Enabled | Should -BeFalse
                Should -Invoke Invoke-RetentionSqlQuery -ModuleName RetentionEngine -Exactly -Times 1 -ParameterFilter (
                    {
                        $Query -match 'FROM dbo.CleanupRules' -and $Query -notmatch 'Enabled = 1|CleanupJobRuns|CleanupRuleRuns|\b(UPDATE|INSERT|DELETE)\b' -and
                        $Parameters.Count -eq 0 -and $TrustServerCertificate
                    }
                )
            }
        )

        It 'parameterises the job filter and can restrict results to enabled rules' (
            {
                $job = "AppLogs'; DELETE FROM dbo.CleanupRules;--"
                $null = Get-RetentionPolicy @connection -JobName $job -EnabledOnly
                Should -Invoke Invoke-RetentionSqlQuery -ModuleName RetentionEngine -Exactly -Times 1 -ParameterFilter (
                    {
                        $Query -match 'JobName = @JobName' -and $Query -match 'Enabled = 1' -and
                        $Query -notmatch 'DELETE' -and $Parameters.Count -eq 1 -and
                        $Parameters[0].DbType -eq [Data.DbType]::String -and
                        $Parameters[0].Value -eq "AppLogs'; DELETE FROM dbo.CleanupRules;--"
                    }
                )
            }
        )

        It 'filters by a typed rule identifier' (
            {
                $null = Get-RetentionPolicy @connection -RuleId $id
                Should -Invoke Invoke-RetentionSqlQuery -ModuleName RetentionEngine -Exactly -Times 1 -ParameterFilter (
                    {
                        $Query -match 'RuleId = @RuleId' -and $Parameters.Count -eq 1 -and
                        $Parameters[0].DbType -eq [Data.DbType]::Guid -and
                        $Parameters[0].Value -eq [guid]'0e3db0b5-617e-43f7-b357-019bc7865c22'
                    }
                )
            }
        )

        It 'returns no rows for missing rules' (
            {
                Mock Invoke-RetentionSqlQuery -ModuleName RetentionEngine (
                    {
                        return @()
                    }
                )
                @(Get-RetentionPolicy @connection -RuleId $id).Count | Should -Be 0
            }
        )

        It 'changes only one rule Enabled value with <Command>' -ForEach @(
            @{
                Command  = 'Enable-RetentionPolicy'
                Expected = $true
            }
            @{
                Command  = 'Disable-RetentionPolicy'
                Expected = $false
            }
        ) (
            {
                Mock Invoke-RetentionSqlQuery -ModuleName RetentionEngine (
                    {
                        [pscustomobject](
                            @{
                                RuleId  = $Parameters[0].Value
                                Enabled = $Parameters[1].Value
                            }
                        )
                    }
                )

                $rule = & $Command @connection -RuleId $id -Confirm:$false
                $rule.Enabled | Should -Be $Expected
                $rule.RuleId | Should -Be $id
                Should -Invoke Invoke-RetentionSqlQuery -ModuleName RetentionEngine -Exactly -Times 1 -ParameterFilter (
                    {
                        $Query -match 'UPDATE dbo.CleanupRules\s+SET Enabled = @Enabled' -and
                        $Query -match 'WHERE RuleId = @RuleId' -and $Query -match 'OUTPUT INSERTED\.\*' -and
                        $Query -notmatch 'CleanupJobRuns|CleanupRuleRuns|DELETE' -and
                        $Parameters.Count -eq 2 -and $Parameters[0].DbType -eq [Data.DbType]::Guid -and
                        $Parameters[1].DbType -eq [Data.DbType]::Boolean -and $TrustServerCertificate
                    }
                )
            }
        )

        It 'removes only the identified configuration row and returns its values' (
            {
                $rule = Remove-RetentionPolicy @connection -RuleId $id -Confirm:$false
                $rule.RuleId | Should -Be $id
                Should -Invoke Invoke-RetentionSqlQuery -ModuleName RetentionEngine -Exactly -Times 1 -ParameterFilter (
                    {
                        $Query -match 'DELETE FROM dbo.CleanupRules\s+OUTPUT DELETED\.\*\s+WHERE RuleId = @RuleId;' -and
                        $Query -notmatch 'CleanupJobRuns|CleanupRuleRuns' -and
                        $Parameters.Count -eq 1 -and $Parameters[0].Value -eq [guid]'0e3db0b5-617e-43f7-b357-019bc7865c22' -and
                        $TrustServerCertificate
                    }
                )
            }
        )

        It 'does not contact SQL during WhatIf for <Command>' -ForEach @(
            @{
                Command = 'Enable-RetentionPolicy'
            }
            @{
                Command = 'Disable-RetentionPolicy'
            }
            @{
                Command = 'Remove-RetentionPolicy'
            }
        ) (
            {
                @(& $Command @connection -RuleId $id -WhatIf).Count | Should -Be 0
                Should -Invoke Invoke-RetentionSqlQuery -ModuleName RetentionEngine -Exactly -Times 0
            }
        )

        It 'rejects unconfirmed changes for <Command>' -ForEach @(
            @{
                Command = 'Enable-RetentionPolicy'
            }
            @{
                Command = 'Disable-RetentionPolicy'
            }
            @{
                Command = 'Remove-RetentionPolicy'
            }
        ) (
            {
                Mock Invoke-RetentionSqlQuery -ModuleName RetentionEngine (
                    {
                        return @()
                    }
                )
                (
                    {
                        & $Command @connection -RuleId $id -Confirm:$false
                    }
                ) | Should -Throw '*not found or*not confirmed*'
            }
        )

        It 'rejects empty rule identifiers before issuing queries for <Command>' -ForEach @(
            @{
                Command = 'Get-RetentionPolicy'
            }
            @{
                Command = 'Enable-RetentionPolicy'
            }
            @{
                Command = 'Disable-RetentionPolicy'
            }
            @{
                Command = 'Remove-RetentionPolicy'
            }
        ) (
            {
                (
                    {
                        & $Command @connection -RuleId ([guid]::Empty)
                    }
                ) | Should -Throw '*RuleId must not be empty*'
                Should -Invoke Invoke-RetentionSqlQuery -ModuleName RetentionEngine -Exactly -Times 0
            }
        )

        It 'rejects whitespace-only job names before issuing a query' (
            {
                (
                    {
                        Get-RetentionPolicy @connection -JobName ' '
                    }
                ) | Should -Throw '*JobName must not be blank*'
                Should -Invoke Invoke-RetentionSqlQuery -ModuleName RetentionEngine -Exactly -Times 0
            }
        )

        It 'propagates SQL permission errors' (
            {
                Mock Invoke-RetentionSqlQuery -ModuleName RetentionEngine (
                    {
                        throw 'DELETE denied'
                    }
                )
                (
                    {
                        Remove-RetentionPolicy @connection -RuleId $id -Confirm:$false
                    }
                ) | Should -Throw '*DELETE denied*'
            }
        )

        It 'requires confirmation by default for removal and publishes examples for administration' (
            {
                (Get-Command Remove-RetentionPolicy).ScriptBlock.Attributes.ConfirmImpact | Should -Contain 'High'
                foreach ($name in 'Get-RetentionPolicy', 'Enable-RetentionPolicy', 'Disable-RetentionPolicy', 'Remove-RetentionPolicy')
                {
                    (Get-Help $name -Examples).examples.example.Count | Should -BeGreaterThan 0
                }
            }
        )
    }
)
