# LTspice Workflow

A reusable Windows project for LTspice batch simulation and Codex-assisted
analog electronics lab work.

The project has two jobs:

- Run `.asc` and `.cir` files in LTspice batch mode.
- Give Codex a repeatable workflow for turning lab PPTs into LTspice-ready
  circuits, measurement directives, and validation notes.

## Requirements

- Windows
- LTspice installed
- PowerShell 5.1 or newer

## Quick Start

1. Edit `ltspice-workflow.config.json` if LTspice is not installed at the
   configured path.
2. Run the schematic smoke test:

```powershell
.\scripts\run-ltspice.ps1 -Input .\examples\rc-lowpass.asc
```

3. Batch-run schematics or netlists:

```powershell
.\scripts\run-ltspice.ps1 -Input "C:\path\to\*.asc"
.\scripts\run-ltspice.ps1 -Input "C:\path\to\*.cir"
```

The runner writes isolated simulation copies and `summary.json` files under
the configured workspace. In this project the default workspace is:

```text
D:\LTSpicefile\runs
```

## Configuration

The default config file is `ltspice-workflow.config.json`:

```json
{
  "ltspiceExe": "D:\\Apps\\LTspice\\LTspice.exe",
  "workspaceDir": "D:\\LTSpicefile",
  "safeCopy": true,
  "defaultOutputDir": "D:\\LTSpicefile\\runs",
  "preferredCircuitFormat": "asc"
}
```

Command-line parameters override config values:

```powershell
.\scripts\run-ltspice.ps1 -Config .\ltspice-workflow.config.json
.\scripts\run-ltspice.ps1 -Input .\examples\rc-lowpass.cir -LtspiceExe "C:\Program Files\ADI\LTspice\LTspice.exe"
.\scripts\run-ltspice.ps1 -Input "C:\path\to\*.asc" -OutDir ".\runs"
```

## Codex Lab Workflow

This repo includes an optional Codex skill at:

```text
skills/ltspice-lab-assistant
```

Copy that folder into your Codex skills directory if you want Codex to use it
automatically. Then you can ask:

```text
Use the uploaded analog electronics lab PPT to create an LTspice circuit named Lab6_CE_Amp.
```

Codex should create an experiment folder in the configured workspace, generate
an `.asc` schematic by default, add simulation directives and reasonable
`.meas` directives, and optionally run this project's LTspice runner to check
logs for errors.


### Schematic-only requests

When the user asks for only a circuit diagram or clean `.asc`, generate a plain
LTspice schematic with components and wires only. Do not add simulation
commands, `.meas` directives, local model text, explanatory `TEXT` blocks,
netlists, or notes unless requested. When a source image or description shows a
feedback branch or highlighted component, reproduce it as an actual wired
component in the `.asc`. Preserve placeholder values when the image shows
placeholders, but set concrete values directly on the components when the user
or source provides them, such as `12` for a 12 V DC source.

See `docs/quickstart.md` and `docs/codex-workflow.md` for details.

