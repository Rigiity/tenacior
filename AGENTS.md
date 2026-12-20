# Project guidance

This file guides work on the Tenacior repository itself. `protocol/AGENTS.md` is the org-neutral protocol text shipped to users, not this project's own instruction file. See `CONTRIBUTING.md` for layout and conventions.

## Protocol size

Keep `protocol/AGENTS.md` at 16 KiB (16,384 bytes) or less. Devin automatically injects only the first 16 KiB of each `AGENTS.md`, and other agents cap always-on instruction files too; files over the cap get truncated, making the model read the rest at the start of each session. Check the byte count (for example with `wc -c protocol/AGENTS.md`) before finishing a change to it.

## Testing

- Linux and macOS: run `./tests/run.sh` locally.
- Windows: `tests/install-windows.ps1` runs in GitHub Actions on `windows-latest` via `.github/workflows/windows-tests.yml`.

Do not look for or install local PowerShell to run the Windows installer tests. Changes to `install.bat` or `install-blocks.ps1` belong in `tests/install-windows.ps1`, with verification handled by the `windows-tests` CI workflow.
