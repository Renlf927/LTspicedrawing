# Quick Start

## 1. Install LTspice

Install LTspice for Windows from Analog Devices. Note the full path to the
executable, for example:

```text
C:\Program Files\ADI\LTspice\LTspice.exe
D:\Apps\LTspice\LTspice.exe
```

## 2. Configure the Project

Edit `ltspice-workflow.config.json`:

```json
{
  "ltspiceExe": "D:\\Apps\\LTspice\\LTspice.exe",
  "workspaceDir": "D:\\LTSpicefile",
  "safeCopy": true,
  "defaultOutputDir": "D:\\LTSpicefile\\runs",
  "preferredCircuitFormat": "asc"
}
```

If your LTspice path is different, update `ltspiceExe`.

## 3. Run the Smoke Test

```powershell
.\scripts\run-ltspice.ps1 -Input .\examples\rc-lowpass.asc
```

Expected measurements:

- `gain_low`
- `gain_1khz`
- `cutoff_freq`

## 4. Batch Run Files

```powershell
.\scripts\run-ltspice.ps1 -Input "C:\path\to\*.asc"
.\scripts\run-ltspice.ps1 -Input "C:\path\to\*.cir"
.\scripts\run-ltspice.ps1 -Input "C:\path\to\folder" -Recurse
```

By default, `safeCopy` is enabled. Inputs are copied into a timestamped run
folder before LTspice runs, so original files are not overwritten.

## 5. Read Results

Each run creates:

- `summary.json`
- copied input files
- LTspice `.log` files
- LTspice `.raw` files when the simulation produces waveforms

The console output marks each input as `OK`, `WARNING`, or `ERROR`.
