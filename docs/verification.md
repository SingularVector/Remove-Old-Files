# Verification evidence

Evidence applies to the stated revision and environment. The supported production target is Windows x64; macOS is used for local development tests only.

## 21 December 2026 — release acceptance

Hosted Windows CI passed on [run 50748531531](https://github.com/SingularVector/Remove-Old-Files/actions/runs/50748531531), revision `29762114b648585b9e368a7cc8c2a1d66c7f0096`. The final release-preparation tree was checked locally on macOS: source style passed, Pester passed 189 tests (0 failures, 5 platform-dependent skips), and Build-Module produced RetentionEngine/2.0.0. The exact release commit `18daf6e2b7110ad31b8bfa350e9435d9ab6cf6cc` subsequently passed hosted Windows CI on [`main` (run 50885465612)](https://github.com/SingularVector/Remove-Old-Files/actions/runs/50885465612) and on [`feature/report-only-engine` (run 50884121592)](https://github.com/SingularVector/Remove-Old-Files/actions/runs/50884121592). These hosted checks do not replace the live SQL and scheduler acceptance below.

Live acceptance on a Windows lab server (FS01, PowerShell 7.7.1, integrated authentication, isolated SQL Server with TrustServerCertificate enabled) returned Passed. The files were copied manually; Git was not available on the VM, so the exact deployed commit was not independently verified. The acceptance JSON and exported SQL rows establish:

| Live SQL check | Result |
| --- | --- |
| ReportOnly and WhatIf | 8 planned candidates; neither preview writes history |
| First execution | Completed; 8 deleted across two rules |
| Read-only failure | Partial job; one failed rule and one completed rule |
| Recovery | Completed; 1 deleted, latest exception cleared |
| Persisted history | 3 job runs, 6 rule runs; previous failure retained |

Standalone preview HTML was produced. Rule administration was exercised against the disposable database. Private transcripts, reports and SQL result exports are excluded from release artifacts.

### Windows Task Scheduler

The task was manually registered in an elevated session. It initially returned 0x40 with a relative launcher path and a working directory outside the deployment root. Correcting Start in allowed it to run. With the lab account and S4U logon, limited run level, three on-demand runs produced:

| Local time | Scenario | Exit | Filesystem result |
| --- | --- | --- | --- |
| 20:02 | Execute | 0 | 4 eligible files removed; 7 retained |
| 20:03 | Read-only candidate | 1 | Candidate retained |
| 20:04 | Recovery | 0 | Candidate removed after clearing read-only |

The last three scheduled SQL history rows were not independently re-queried. The interactive acceptance verified SQL history separately. No recurring trigger, unattended boot/logoff, different account, SQL authentication, remote server or UNC share was validated by these scheduler runs. The certificate override is for isolated labs only.

## Historical Windows baseline

Revision bad36eb5faaae1cfa7c9156549e30f46a48aa706 passed [Windows CI](https://github.com/SingularVector/Remove-Old-Files/actions/runs/40590227876): 164 tests passed, none failed and 2 were skipped. The run includes driver construction, Windows filesystem cases and scheduled-entry process checks. It does not demonstrate a live SQL Server connection, account permissions or deployment to a real automation database.

The repository-cleanup revision relocated the launcher and lab tool without changing the module interface. Its local verification is recorded below; the later hosted result is recorded above.

After cleanup, the full local suite passed 161 tests with 5 platform-dependent skips. The root launcher and relocated lab utility were exercised by the existing process/fixture tests. Source style checks, relative documentation links, all PowerShell guide examples and the standalone SVG were validated. The diagram was rendered and inspected. Removed files were backed up outside the repository; the local editorial outline was preserved separately.

## Local checks

An earlier complete run passed 163 tests with 5 platform-dependent skips on macOS, PowerShell 7.6.9 and Pester 5.7.1. Tests use disposable directories for actual removal and mocks at the SQL boundary. They cover configuration preflight, sequential cleanup, disabled rules, unchanged previews, per-rule status values, inaccessible/read-only failures, stop-on-status-write-failure behaviour and process exit codes.

Collapsible sections were checked in the in-app browser: policy/candidate/exclusion sections started closed, errors started open, and keyboard/mouse toggles exposed the expected rows. A separate fixture applied the print rules and confirmed that closed sections exposed all their contents without changing their open state. No scripts or external resources were added.

HTML tests verify that 2,000 routine age/pattern skips produce no detail rows while retaining aggregate totals and the original scan data. Protected directories, skipped links and recursion exclusions remain visible. The refreshed synthetic sample was checked against the same rules.

Package tests verify the complete manifest file list, the pinned SQL bundle's checksums and fresh-process import outside the checkout. Source style checks enforce valid PowerShell syntax, four-space indentation, brace-only lines and aligned hashtable assignments.

## SQL deployment review

The original and revised table-creation scripts passed Microsoft's ScriptDom 170.191.0 parser under T-SQL 110, 140, 150, 160 and 170 grammars (SQL Server 2012, 2017, 2019, 2022 and 2025), with zero parse errors. An AST-generated comparison confirmed unchanged columns, defaults, constraints and index definitions after transaction/error-handling changes. The parser was used from temporary development storage, not added as a runtime dependency.

Syntax checks are not a live deployment and do not reproduce an unspecified editor diagnostic. The DDL must still be exercised against the intended SQL Server environment.

## Run-history revision

The 19 December 2026 interactive FS01 lab passed the earlier schema creation, SQL connectivity, rule creation, both previews, four file deletions, exception and recovery, and HTML export. That evidence belongs to the pre-history schema. The consolidated schema installation and history recording require a fresh live acceptance run on Windows SQL Server. The updated local suite on macOS (PowerShell 7.7.0, Pester 5.7.1) passed 168 tests, with 5 platform-dependent skips and no failures; source style passed. At that point, SQL Server execution of the consolidated schema had not been verified. Local Pester covers history preflight, confirmed start/completion, preservation of no-write previews and stop-on-history-failure behavior.

## Repeatable live acceptance

The live SQL test is tools/Test-SqlServerRelease.ps1. The 21 December Windows results above supersede the earlier pending acceptance notes; the historical checks above concern earlier revisions. Its assertions cover INSERT/SELECT/UPDATE, both preview modes, actual synthetic-file deletion, timestamps/machine names, separate job/rule histories, a recorded exception and a later success updating the latest view without erasing the failure.

Run it in the Windows VM using the intended account and authentication mode. ACL failures, locked files and real UNC shares require those environments when used. The hosted runtimes are not a pinned certification of the minimum supported PowerShell 7.4 runtime.

See [release readiness](release-readiness.md) for the acceptance command and [implementation and operations](implementation-guide.md) for the supported workflow.
