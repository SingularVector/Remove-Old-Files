# Change history

## Version 2.0.0 — 2026-12-21

**Breaking change:** this is the first stable release of the rewritten RetentionEngine, not an in-place upgrade of the original CSV-driven script. Deploy the new runtime layout and SQL schema; recreate and review rules before enabling deletion.

- **New** *RetentionEngine* — Introduced a Windows x64 PowerShell module backed by central SQL Server rules.
- **New** *Get-RetentionJob* — Discover named cleanup jobs and rule counts.
- **New** *New-RetentionPolicy* — Create SQL cleanup rules with WhatIf support.
- **New** *Get-RetentionPolicy* — Retrieve and filter SQL cleanup rules.
- **New** *Enable-RetentionPolicy* — Enable a configured rule without touching files or run history.
- **New** *Disable-RetentionPolicy* — Disable a configured rule without touching files or run history.
- **New** *Remove-RetentionPolicy* — Remove a configuration row while preserving files and existing run history.
- **New** *Get-RetentionReport* — Scan eligible files and report candidates, exclusions and errors without deleting files.
- **New** *Export-RetentionReportHtml* — Export standalone HTML reports with collapsible details, expanded errors and print styling.
- **New** *Import-RetentionPolicyCsv* — Validate and convert legacy CSV rules for migration and reporting.
- **New** *Get-RetentionBatchReport* — Validate CSV configurations and generate read-only policy reports.
- **New** *Invoke-RetentionCleanup* — Process named SQL jobs sequentially or run a local policy. Plan by default; require Execute for deletion and keep WhatIf free of deletion and history writes.
- **New** *SQL run history* — Separate configuration from job and rule attempts; record UTC timestamps, host, counts, policy snapshots and exceptions, with a latest-run view.
- **New** *TrustServerCertificate* — Add an explicit lab-only certificate override to SQL commands, the scheduled entry point and acceptance tests; encryption and certificate validation remain enabled by default.
- **New** *Invoke-RetentionJob.ps1* — Provide a scheduled-task launcher at the repository root with JSON output and meaningful exit codes.
- **New** *Microsoft.Data.SqlClient* — Bundle version 6.1.7 LTS and locked dependencies for offline deployment.
- **New** *Test-SqlServerRelease.ps1* — Exercise live SQL previews, deletion, failure recovery and retained history using disposable files.
- **Update** *Invoke-RetentionCleanup* — Check scope, links, ignore markers and candidate metadata; remove eligible hidden files but refuse read-only files.
- **Update** *Invoke-RetentionCleanup* — Verify history-write permissions before deletion and stop before subsequent rules if history recording fails.
- **Update** *Export-RetentionReportHtml* — Omit routine age and pattern exclusions from detail rows while preserving aggregate counts and structured scan results.
- **Update** *001_cleanup_schema.sql* — Install the rules, history tables and latest-run view in one transaction, refusing existing cleanup objects and rolling back failed installation.
- **Update** *Documentation* — Consolidate deployment and operations guidance, including elevated task registration, absolute paths, working directory and non-destructive schema installation.
- **Update** *Verification* — Record live SQL acceptance and Windows Task Scheduler success, controlled failure and recovery. See [verification](docs/verification.md).
- **Update** *Release metadata* — Remove prerelease metadata, align report version with the manifest and add a regression test for version consistency.
- **Remove** *Remove-OldFiles.ps1* — Supersede the legacy standalone cleanup script with RetentionEngine.
- **Remove** *FilePaths.csv* — Remove the old environment-specific sample configuration; CSV migration and reporting remain supported.
- **Remove** *Legacy artifacts* — Remove obsolete generated reports, build outputs and duplicate milestone documents; group lab and maintenance utilities under tools.

## Version 1.1.0

- **Update** *New-LogEntry* — Update the logging function.
- **Fix** *Logging* — Correct logging-message spelling and file encoding.

## Version 1.0.0

- **New** *Remove-OldFiles.ps1* — Initial standalone cleanup script release.
