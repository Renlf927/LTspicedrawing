# Codex Workflow

Use this project as a reusable helper for analog electronics labs.

## Typical Request

```text
I uploaded an analog electronics lab PPT.
Create LTspice files for the experiment.
Name the circuit Lab6_CE_Amp.
Put it in the project workbench and add measurement directives.
```

## Expected Codex Behavior

Codex should:

1. Read the PPT, lab handout, screenshot, circuit diagram, or user description.
2. Extract the experiment objective, topology, feedback paths, component values,
   sources, simulation tasks, and required measurements.
3. Determine whether the user wants a clean schematic only or a simulation-ready
   schematic with directives.
4. Create an experiment folder under the configured workspace.
5. Generate `.asc` as the default deliverable because it is the LTspice
   schematic file users can open and edit.
6. Add simulation directives and `.meas` directives only when requested or when
   the lab deliverable clearly requires them.
7. Run `scripts/run-ltspice.ps1` when validation is useful and available.
8. Tell the user which file to open in LTspice and what was assumed.

## Schematic-Only / Diagram Recreation

When the user asks for only a circuit diagram, schematic, or clean `.asc`,
Codex should produce a plain `.asc` containing only components and wires. Do not
add `.op`, `.tran`, `.ac`, `.dc`, `.meas`, `.model`, analysis notes, or extra
files unless the user asks for them.

When the source is an image or description, recreate the visible topology first:
rails, input path, bias dividers, active devices, coupling capacitors, loads,
supplies, grounds, and all feedback or cross-connection branches. Highlighted or
boxed elements in the source image are high priority and must become real wired
components in the schematic.

If the source shows placeholder values such as `R`, `C`, `V`, or `NMOS`, keep
those placeholders. Do not invent numeric values unless they are visible in the
material or supplied by the user.

If the source or user gives concrete values, set them directly on the matching
components even when the request is schematic-only. For example, a 12 V DC
source should have value `12`, and a 1 uF capacitor should have value `1u`.

For visual style, prefer the user's LTspice convention: left-to-right signal
flow, top supply rail, bottom ground rail, DC supply at the far right, a single
ground symbol pulled down below the bottom rail, visible feedback branches, and
spacious labels that do not overlap wires or devices.

Keep generated folders lean. For schematic-only requests, create the `.asc`
only; skip helper netlists, notes, and measurement-plan files unless the user
asks for them.

## File Placement

Do not place generated experiment files in a user's existing LTspice top-level
folder unless they explicitly ask. Prefer:

```text
D:\LTSpicefile\<experiment-name>
```

## Naming

Use the name requested by the user. If no name is supplied, derive a short
ASCII name from the experiment title, such as:

```text
Lab3_RC_Filter
Lab6_CE_Amp
```

## Validation

Use:

```powershell
.\scripts\run-ltspice.ps1 -Input "<generated-file>"
```

Validation may run the generated `.asc` directly or use LTspice's netlist
fallback. It is a check, not a replacement for the user's final LTspice GUI
review. The handoff should list assumptions and any parameters that were not
clear in the PPT.
