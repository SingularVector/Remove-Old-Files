# Change history

## Version 2.0.0 — 2026-12-21

**Breaking change:** this is the first stable release of the rewritten RetentionEngine, not an in-place upgrade of the original CSV-driven script. Deploy the new runtime layout and SQL schema; recreate and review rules before enabling deletion.

- Add Get-RetentionPolicy, Enable-RetentionPolicy, Disable-RetentionPolicy and Remove-RetentionPolicy to administer SQL rules without touching files or run history.

- Separate configuration from job/rule history, recording start and terminal states, counts, policy snapshots and exceptions. Add a latest-run view and a single transactional schema installer.

- Add an opt-in TrustServerCertificate switch across SQL commands, scheduled entry and live acceptance; encryption and certificate validation remain enabled by default.

- Make HTML report details collapsible without scripts, with visible counts, expanded errors and full-detail print styling.

- Omit routine age/pattern skip rows from HTML reports while preserving aggregate totals and structured scan details.

- Replace the former standalone CSV script with a Windows x64 PowerShell module and central SQL Server rules table.
- Discover named jobs, create rules and execute enabled rules sequentially with per-rule UTC completion, exception flag and machine-name updates.
- Plan by default; require Execute for deletion and keep WhatIf free of file deletion and SQL status writes.
- Retain scope, link, ignore-marker and metadata checks; support hidden-file deletion while refusing read-only files.
- Check status-write permissions before deletion and stop on later recording failures.
- Bundle maintained Microsoft.Data.SqlClient 6.1.7 LTS and locked dependencies for offline deployment.
- Provide standalone scan HTML, structured execution results, CSV migration/reporting helpers and an opt-in live SQL acceptance exercise.
- Harden table deployment with an existing-object guard and rollback/rethrow handling.
- Place the scheduled-task entry point at the repository root as Invoke-RetentionJob.ps1; group lab and maintenance utilities under tools.
- Remove superseded legacy files, generated sample/build outputs and duplicate milestone documents; consolidate implementation and operations guidance with an architecture diagram.
- Validate live SQL acceptance, including retained failure history, and Windows Task Scheduler success, controlled failure and recovery. See [verification](docs/verification.md).
- Document elevated task registration, absolute launcher paths, working directory and non-destructive schema installation.

## Version 1.1.0

- Update the logging function, logging-message spelling and file encoding.

## Version 1.0.0

- Initial standalone script release.
