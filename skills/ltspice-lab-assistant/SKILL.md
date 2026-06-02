---
name: ltspice-lab-assistant
description: Create and validate LTspice-ready analog electronics lab circuits from PPTs, PDFs, screenshots, or user instructions. Use when Codex is asked to draw/build LTspice circuits, convert analog lab materials into .cir/.asc files, add .meas directives, organize experiment folders, or check LTspice logs for lab work.
---

# LTspice Lab Assistant

Use this skill to turn analog electronics lab materials into LTspice-ready
experiment files and validation notes.

## Workflow

1. Inspect the uploaded PPT, PDF, screenshot, circuit diagram, or user notes.
2. Extract the experiment objective, topology, feedback paths, component values,
   sources, required simulations, and required measurements.
3. Ask only for missing details that materially affect the circuit, such as an
   unspecified supply voltage or required file name.
4. Create an experiment folder under the configured workspace, usually
   `D:\LTSpicefile\<experiment-name>`.
5. Generate `.asc` as the default final deliverable because it is the LTspice
   schematic file the user can open and edit.
6. Use `.cir` only as an optional validation aid, fallback netlist, or when the
   user explicitly asks for a netlist.
7. For schematic creation from an image or description, read
   `references/ltspice-schematic-style.md` and follow the user's layout style.
8. Add simulation directives and `.meas` directives only when the user asks for
   simulation-ready output or the lab requirement clearly includes them.
9. Validate with `scripts/run-ltspice.ps1` when LTspice is available and
   validation is useful.
10. Handoff with the generated path, what was generated, assumptions, and any
   validation warnings.

## Schematic-Only Requests

When the user asks for only a circuit diagram, schematic, or clean `.asc`:

- Create only the `.asc` schematic unless the user asks for notes or netlists.
- Do not add `.op`, `.tran`, `.ac`, `.dc`, `.meas`, `.model`, analysis text,
  measurement notes, or explanatory `TEXT` blocks.
- Preserve the visible topology first. Recreate every branch, coupling element,
  load, bias divider, feedback resistor, cross-connection, and highlighted path.
- If a value is not shown, keep the visible placeholder such as `R`, `C`, `V`,
  `NMOS`, or `NPN` instead of inventing a numeric value.
- If a value is shown or stated by the user, set it directly on the component.
  For example, `12V` on a DC source means `SYMATTR Value 12`.
- Every component must have an instance name and a value, even when the value is
  a placeholder copied from the source image.
- Keep the layout readable: no overlapping labels, no cramped ground symbol,
  no component values covering wires or devices.

## Safety Rules

- Do not modify the user's existing LTspice top-level files.
- Do not overwrite old `.asc`, `.cir`, `.log`, `.raw`, or `.plt` files unless
  the user explicitly asks.
- Keep generated experiments in a dedicated workspace subfolder.
- Respect explicit storage restrictions from the user.
- State assumptions when the lab material is ambiguous.
- Treat validation failures as useful circuit feedback, not as script failure
  by default.

## Output Standard

Each generated experiment should include:

- A circuit file named as requested by the user.
- Prefer `.asc`; include `.cir` only when useful or requested.
- A short note file with extracted requirements and assumptions, unless the
  user asked for a schematic only.
- `.meas` directives for measurable lab targets only when simulation output is
  requested.
- A validation summary if the runner was used.

Read `references/ltspice-lab-workflow.md` for the detailed checklist when the
task involves PPT extraction, file naming, validation, or handoff wording.
