# LTspice Schematic Style

Use these rules when generating `.asc` schematics from circuit images,
screenshots, PPTs, or text descriptions.

## Visual Layout

- Prefer left-to-right signal flow: input source at the left, amplifier or
  processing stages in the middle, output/load at the right.
- Put the positive supply rail across the top and the common return/ground rail
  across the bottom.
- Put the DC supply source at the far right when the source image uses a shared
  top/bottom rail.
- Keep one clean ground symbol below the bottom rail, connected by a short
  vertical wire. Do not place the ground triangle tight against the rail.
- Keep the schematic spacious. Avoid label overlap, device overlap, and wires
  passing through value text.
- Prefer orthogonal routes with simple doglegs. Keep feedback branches visible
  as real horizontal or dogleg connections, not hidden behind node labels.
- For multistage amplifiers, place bias dividers vertically, active devices in
  the center of each stage, drain/load resistors above devices, and source or
  emitter resistors below devices.
- Preserve the user's visible designator order and general arrangement when the
  source image is clear.

## Values And Designators

- Every placed component must have both `SYMATTR InstName` and `SYMATTR Value`.
- If the source shows placeholders such as `R`, `C`, `V`, `NMOS`, `NPN`, or
  `PNP`, keep those placeholders as the component values.
- If the source or user gives a concrete value, set it on the component. For
  example, a 12 V DC source should use `SYMATTR Value 12`; a 1 uF capacitor
  should use `SYMATTR Value 1u`; a 2N7002 MOSFET should use
  `SYMATTR Value 2N7002`.
- Do not invent numeric values when the source only shows placeholders.
- Keep source waveforms, AC amplitudes, and model names only when they are
  explicitly visible or requested.

## Schematic-Only Output

- For a clean circuit diagram, include components and wires only.
- Do not add analysis commands such as `.op`, `.tran`, `.ac`, `.dc`, `.meas`,
  `.model`, or explanatory `TEXT` blocks unless the user asks for simulation
  settings or validation.
- Do not create extra `.cir`, notes, or helper files for schematic-only
  requests unless the user asks for them.

## Pre-Handoff Checks

- Verify every visible branch in the source appears in the `.asc`, especially
  feedback resistors, highlighted/red-boxed components, jumpers, and coupling
  capacitors.
- Check that no component pin is visually disconnected.
- Check that ground is readable and not cramped.
- Check that labels and values do not overlap devices, wires, or each other.
- Check that all explicitly provided values are present in `SYMATTR Value`.
