# Remove-Old-Files

Centralised SQL Server cleanup rules, executed sequentially by a Windows scheduled task. RetentionEngine plans by default; deletion requires Execute. Real executions record separate job and rule history (UTC timestamps, host, counts, exceptions and configuration snapshots).

**Current version: 2.0.0-rc1.** Windows x64, PowerShell 7.4 or later and SQL Server. Integrated authentication is the default; SQL credentials are optional. The maintained SQL client and its dependencies are bundled for offline deployment.

SQL connections validate certificates by default. For isolated labs, `-TrustServerCertificate` explicitly skips certificate validation while retaining encryption. Do not enable it in production.

Install `database/sqlserver/001_cleanup_schema.sql` once in an existing automation database. The installer refuses existing cleanup objects and never drops data. The runtime never writes configuration during cleanup.

## Start here

- [Implementation and operations guide](docs/implementation-guide.md): architecture, SQL setup, permissions, policies, reports, execution and scheduling.
- [Release readiness](docs/release-readiness.md): the final validation gates.
- [Verification evidence](docs/verification.md): checks actually performed and their limits.
- [Contributing](CONTRIBUTING.md): code style, tests, module packaging and dependency maintenance.

![Solution architecture](docs/architecture.svg)

## Quick preview

From the repository or deployed runtime root:

```powershell
Import-Module ./src/RetentionEngine/RetentionEngine.psd1 -Force

Get-RetentionJob -ServerInstance SQL01 -Database Automation

Invoke-RetentionCleanup -ServerInstance SQL01 -Database Automation -JobName AppLogs -Execute -WhatIf
```

The root Invoke-RetentionJob.ps1 is the Task Scheduler entry point. Production needs that file and the complete src/RetentionEngine directory; tests and build/lab tools stay in the source repository. No task, database or table is created automatically.

Use Get-RetentionPolicy to list configuration and Enable-RetentionPolicy, Disable-RetentionPolicy or Remove-RetentionPolicy to administer a rule by RuleId. Existing run history is preserved. See the guide for permissions and safe rule changes.

The former single-script implementation and environment-specific CSV are available in Git history. Current CSV commands remain report-only migration helpers. See the guide for their supported format.
