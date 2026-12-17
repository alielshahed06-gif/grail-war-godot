# From-scratch head rebuild — plan and state

Live build: 261217-0712 (touch controls work; face is the 0346 patch-up version).
Rule from Main: do NOT deploy a new head unless a face crop shows it is clearly better than 0346.

## What is wrong with the current (0346) face
1. Dark curved seam above each eye. Comes from the base model's eyelid ridge geometry lit by the
   toon ramp, not from a texture. Flattening the socket area did not remove it.
2. Head is round; the reference has a narrow skull tapering to a pointed chin.
3. Katana reads as a thin line; sleeves read as rounded boxes; chest V renders dark; crests small.
   (Separate from the head work.)

## Approach (head only, built in Blender in charref.py)
- Skull: a low-poly form that narrows from the temples to a pointed chin. Build with bmesh
  (Blender operators silently skip applied scale; mesh handles go stale after joins).
- Face plane: a flat quad-ish plate in front of the skull, slightly proud of it, so features sit on
  one surface and no ridge geometry survives. Skin must be its own mesh excluded from Godot's
  outline pass, or the outline pass draws a dark rim round the face (doll-mask effect).
- Eyes: two dark almonds on the plane. No lashes, no iris, no highlight.
- Brows: two thin dark lines. Mouth: one flat line, no teeth.
- Hair: dome over the skull, a few tapered bangs in front, ponytail behind.

## Fixes for the last failed attempt
- Hair dome was too low and read as a hood: raise it so it sits on the skull, not over the face.
- Bangs floated above the crown: anchor their roots inside the dome.
- Face plane sat too far back: bring it forward so the features are not sunken.

## Procedure
1. Restyle the head in charref.py, output fate/char.glb.
2. Godot: --headless --path . --import, then export-release "Web" docs/index.html.
   Clear .godot/exported before exporting or the converted scene is stale and the stamp lags.
3. Serve locally, render a face crop with dev/shot2.py, compare against /downloads/fate/face-crop-0346.png
   with PIL (cheap pixel diff proves the change reached the render).
4. Deploy only if the crop is clearly better. Otherwise keep 0712 live and report the attempt honestly.

## Harness notes
- probe4.py (phone 390x844, touch, taps/drags, reads window.__state) needs ~100s against the live URL;
  run it alone with a 110s budget, and warm the site with curl first.
- Frame capture latency hides effects shorter than ~0.5s; slow the effect down temporarily to prove it
  renders, then restore the real duration before deploying.
