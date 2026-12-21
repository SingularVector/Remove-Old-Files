# Remove-Old-Files

**PowerShell file retention for Windows, with central SQL Server rules and an execution history.**

Deleting files older than 30 days is easy. Managing different retention periods, protecting exceptions, reviewing what will be removed and finding out what happened overnight is a different problem.

Remove-Old-Files puts those decisions in one place. Define named jobs in SQL Server, run them with Windows Task Scheduler and keep the same code on each execution host. No worker service, dashboard or custom scheduler to maintain.

## What it does

- **Central configuration:** group enabled rules by job name, each with its own directory, extension, age and recursion setting.
- **Preview first:** report-only is the default; use `-Execute -WhatIf` to preview removal and `-Execute` to opt in.
- **Reviewable HTML:** standalone reports show candidates, exclusions, errors and observed file sizes.
- **Protection:** an `ignore` file protects a subtree; links are skipped, incomplete scans block deletion for the affected rule and candidates are rechecked.
- **Run history:** separate SQL job and rule records retain previous failures even after a successful retry or rule removal.
- **Unattended execution:** the launcher returns JSON and useful process exit codes for Task Scheduler.

![SQL rules, sequential cleanup, report and run history](docs/architecture.svg)

## Requirements

**Version 2.0.0** is the first stable release of the rewritten module. Windows x64, PowerShell 7.4 or later (use a supported PowerShell release for new deployments), and an existing SQL Server database. Integrated authentication is the default. The SQL client and dependencies ship with the module; no additional PowerShell SQL module or online dependency restore is needed on the execution host.

## Quick start

Start in a disposable Windows lab, not a production folder.

1. Obtain the complete repository/release source, including `src/RetentionEngine/lib`.
2. Install [the SQL schema](database/sqlserver/001_cleanup_schema.sql) once in an existing disposable database. It refuses existing objects; it never drops or overwrites data.
3. Open PowerShell in the repository root. Generate test data in a **new** directory and configure a uniquely named job:

```powershell
Import-Module ./src/RetentionEngine/RetentionEngine.psd1 -Force

$lab = ./tools/New-RetentionTestData.ps1 -LiteralPath 'C:\RetentionLab01'

$connection =
@{
    ServerInstance = 'SQL01'
    Database       = 'AutomationLab'
}

$rule =
@{
    JobName           = 'AppLogsLab'
    CleanupPath       = $lab.Policy.RootPath
    FileExtension     = 'log'
    RetentionDays     = 30
    IncludeSubfolders = $true
}

New-RetentionPolicy @connection @rule -WhatIf
$created = New-RetentionPolicy @connection @rule
```

Use a fresh database or a distinct job name; repeated inserts create additional rules. Replace SQL01 with your lab server. If it has an untrusted certificate, add `TrustServerCertificate = $true` to the connection splat **only in an isolated lab**. Connections encrypt and validate certificates by default.

### Review before deleting

```powershell
$plan = Invoke-RetentionCleanup @connection -JobName AppLogsLab

$plan | Select-Object Status, PlannedCount, ErrorCount

Export-RetentionReportHtml -Report $plan.Rules[0].ExecutionResult.ScanReport -LiteralPath 'C:\RetentionLab01\reports\preview.html'

Invoke-RetentionCleanup @connection -JobName AppLogsLab -Execute -WhatIf
```

The fresh lab should have four eligible logs. Neither preview removes files or writes run history. Review the report and investigate errors before trying real execution.

```powershell
# Deletes eligible synthetic files only after confirmation.
Invoke-RetentionCleanup @connection -JobName AppLogsLab -Execute -Confirm
```

## Deploy and operate

Copy `Invoke-RetentionJob.ps1` and the complete `src/RetentionEngine` directory to the execution host, preserving the layout. Register the Windows scheduled task from an elevated session if required, using an absolute launcher path and the deployment directory as Start in. The [implementation and operations guide](docs/implementation-guide.md) covers permissions, SQL configuration, administration, captured output and exit codes.

Inspect jobs with `Get-RetentionJob` and rules with `Get-RetentionPolicy`. Enable, disable or remove rules without editing scripts or erasing history. Stop the task and wait for a running instance before changing its configuration.

Deletion is permanent. Previews and checks reduce mistakes but do not guarantee a later filesystem state or provide rollback. Keep backups and test the actual task account, paths, permissions and schedule.

## Documentation

- [Implementation and operations guide](docs/implementation-guide.md)
- [Release checklist](docs/release-readiness.md) and [verification evidence](docs/verification.md)
- [Change history and migration notes](CHANGELOG.md)
- [Contributing and building the module](CONTRIBUTING.md)
- [MIT licence](LICENSE)

The previous standalone CSV script is preserved in Git history. CSV import and batch reporting remain available for migration and inspection, but do not import SQL rules or delete files. Version 2 is not an in-place upgrade of the old script or a pre-release database schema.
