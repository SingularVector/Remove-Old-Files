# Release readiness: 2.0.0

The rewritten module uses SQL rules and separate job/rule history, sequential named jobs, read-only previews, standalone HTML and explicit deletion. Version 2 is a breaking replacement for the earlier standalone CSV script.

## Acceptance baseline (21 December 2026)

- Windows [CI run](https://github.com/SingularVector/Remove-Old-Files/actions/runs/50748531531) passed for revision `29762114b648585b9e368a7cc8c2a1d66c7f0096`. The exact release commit `18daf6e2b7110ad31b8bfa350e9435d9ab6cf6cc` also passed [Windows CI on `main`](https://github.com/SingularVector/Remove-Old-Files/actions/runs/50885465612).
- Live Windows/SQL acceptance passed on FS01 with PowerShell 7.7.1, integrated authentication and the lab-only certificate override. Both previews, deletion, history and failure/recovery were exercised.
- Windows Task Scheduler on-demand execution passed success, controlled read-only failure and recovery. Correcting the action working directory fixed its initial launch error. The scheduled logon used the lab account, not a production service identity.

See [verification](verification.md) for results and limits. The manually copied lab files could not be identified by Git on FS01. These results validate the tested lab configuration, not every production permission, remote path or authentication mode.

## Release preparation

1. Review the changes, ensure the manifest and report version both read 2.0.0 (no prerelease marker), and exclude private lab evidence.
2. Run source style, Pester and module packaging checks on the final tree; obtain a passing Windows CI run on the exact release commit.
3. Merge the reviewed changes into the default branch only after approval. Tag that commit `v2.0.0` and publish a GitHub release using the 2.0.0 changelog entry. Do not reuse a tag or publish from an unreviewed dirty tree.
4. Provide a complete release-source archive for scheduled deployment (GitHub's generated tag ZIP is sufficient). The module-only builder has a different purpose; it does not include the launcher or schema. Verify both artifacts before distributing them.
5. Update the blog and tools index after the release is available.

The existing schema installer is intentionally non-destructive. Use a fresh disposable database for retesting; for an earlier schema with retained data, plan a migration rather than rerunning the installer or dropping tables.

## Repeat acceptance for your environment

After installing the schema in a disposable database, run from the repository root (with a fresh directory):

```powershell
$acceptance =
@{
    ServerInstance = 'SQL01'
    Database       = 'AutomationLab'
    LiteralPath    = 'C:\RetentionRelease01'
}

./tools/Test-SqlServerRelease.ps1 @acceptance -Execute
```

For an isolated lab with an untrusted certificate, add `TrustServerCertificate = $true` to the splat. Use trusted certificates in production. Test SQL authentication if used, and verify the actual scheduled account, recurring trigger, remote SQL and share rights where applicable. The acceptance script creates two synthetic rules and deletes their disposable eligible files only.

A code rollback cannot restore deleted files.
