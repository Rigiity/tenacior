# Project guidance

This file guides work on the Tenacior repository itself. `protocol/AGENTS.md` is the org-neutral protocol text shipped to users, not this project's own instruction file. See `CONTRIBUTING.md` for layout and conventions.

## Testing

- Linux and macOS: run `./tests/run.sh` locally.
- Windows: `tests/install-windows.ps1` runs in GitHub Actions on `windows-latest` via `.github/workflows/windows-tests.yml`.

Do not look for or install local PowerShell to run the Windows installer tests. Changes to `install.bat` or `install-blocks.ps1` belong in `tests/install-windows.ps1`, with verification handled by the `windows-tests` CI workflow.
