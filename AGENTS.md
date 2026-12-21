# Remove-Old-Files: working instructions

Use [CONTRIBUTING.md](CONTRIBUTING.md) for code style, module boundaries, build, tests and dependency maintenance. Use [docs/implementation-guide.md](docs/implementation-guide.md) for the supported deployment model and [docs/verification.md](docs/verification.md) for verified behaviour and its limits. Preserve unrelated changes and do not commit, push or publish without explicit authorisation.

## Changelog

- Format each change as a Markdown bullet beginning with a bold action: **New**, **Update**, **Fix** or **Remove**.
- Follow the action with the affected cmdlet in italics, then a short description. For a change outside a cmdlet, use the affected component or file in italics instead.
- Use the actual public command name and keep distinct changes separately identifiable. Group closely related changes only when that improves readability.
- Preserve existing release numbers and dates and identify breaking changes explicitly. Describe only behaviour actually implemented or verified.

Examples:

- **New** *Get-RetentionPolicy* — Added a cmdlet to retrieve SQL cleanup rules.
- **Update** *Invoke-RetentionCleanup* — Record job and rule execution history.
- **Fix** *Export-RetentionReportHtml* — Preserve aggregate counts when routine exclusions are omitted.
- **Remove** *FilePaths.csv* — Replaced the legacy environment-specific configuration with SQL Server rules.
