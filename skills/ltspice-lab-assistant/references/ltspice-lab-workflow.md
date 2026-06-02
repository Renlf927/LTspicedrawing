# LTspice Lab Workflow Reference

## Extraction Checklist

When reading lab materials, identify:

- Experiment title and requested file name.
- Circuit topology, device models, and visible component designators.
- Feedback paths, cross-coupled branches, highlighted elements, and red-boxed
  changes in screenshots.
- Supply rails, source waveforms, bias values, and component values.
- Whether component values are numeric or placeholders such as `R`, `C`, `V`,
  `NMOS`, or `NPN`.
- Simulation modes: `.op`, `.tran`, `.ac`, `.dc`, or parameter sweeps.
- Measurement points: node voltages, branch currents, gain, bandwidth,
  frequency response, ripple, rise/fall time, or operating point values.
- Deliverables: schematic only, simulation-ready netlist, report data, or all.

## Diagram-to-Schematic Checklist

Use this when the source is a circuit image, PPT screenshot, hand drawing, or a
text description of a circuit:

- Treat the visible circuit as the source of truth.
- Trace rails first, then input path, bias network, active devices, coupling
  capacitors, load, supply, ground, and feedback or cross-connection paths.
- Map every highlighted or boxed component explicitly. A feedback resistor or
  branch must be represented as a real connected component, not as a note.
- Preserve designators from the source image when visible, even if they differ
  from earlier screenshots.
- Preserve placeholder values from the source image instead of inventing values.
- Check LTspice symbol pin coordinates before finalizing unfamiliar symbols.
- Read `ltspice-schematic-style.md` before generating `.asc` from an image or
  visual description.
- Visually review the `.asc` for disconnected pins, labels covering symbols,
  cramped ground symbols, and wires that attach to the middle of a resistor or
  capacitor instead of a pin.

## Circuit Generation Defaults

- Prefer `.asc` for the final user-facing deliverable.
- Use `.cir` only as an optional validation aid, fallback netlist, or when the
  user explicitly asks for a netlist.
- Name nodes clearly when simulation or measurement requires node labels.
- Add comments, directives, and measurement text only when the user requested a
  simulation-ready file or supporting notes.
- For schematic-only requests, do not include any `TEXT` directives, analysis
  commands, measurement commands, local model definitions, or explanatory notes
  inside the `.asc`.
- Keep model includes explicit when a lab requires a specific device model and
  simulation is requested.
- Set component values when the user or source gives them, even for
  schematic-only output.

## Measurement Directives

Add `.meas` for lab targets when the target is clear and simulation output is
requested. Examples:

```spice
.meas ac gain_1khz FIND mag(V(out)/V(in)) AT=1k
.meas ac f3db WHEN mag(V(out)/V(in))=0.707
.meas tran vout_max MAX V(out)
.meas tran vout_min MIN V(out)
.meas tran vout_pp PARAM vout_max-vout_min
```

If the exact measurement is unclear, create the circuit and note the missing
measurement requirement instead of inventing one. If the user asked for a clean
schematic only, skip measurement directives entirely.

## Validation

From the repository root, run:

```powershell
.\scripts\run-ltspice.ps1 -Input "<experiment-file>"
```

Report:

- Whether LTspice exited successfully.
- Any `ERROR` or `WARNING` lines from the log.
- Parsed `.meas` values.
- Any assumptions or missing values.

Do not run validation when the user only wants a clean schematic and validation
would add unwanted files or side effects.

## Handoff

Tell the user:

- The generated circuit file path.
- Whether the file is schematic-only or simulation-ready.
- What assumptions were made.
- Whether validation was run and where `summary.json` was written, if relevant.
