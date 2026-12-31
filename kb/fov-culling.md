# FOV, projection and culling

> A headset shows 85 to 110 degrees; game cameras are often 45 to 60 degrees and differ per camera mode. Showing the
> game's FOV 1:1 gives a small window; magnifying it amplifies head motion; widening the game camera costs GPU and needs
> the culling to follow.

## Symptoms
- Black borders around the picture: the layer declares the game's FOV (correct but narrow).
- The world turns faster than the head: the picture is magnified (a zoom factor *z* turns the world *z* times faster).
- Empty or dark band at the edge after a head turn or a FOV change: culling uses the unwidened camera.

## Techniques

### Widen the camera FOV at its producer **[ours]**
- **Mechanism:** at the same logical-to-render camera copy used for the head pose ([camera](camera.md)), scale the
  projection's x and y terms by `1/k`. Render and culling widen together. Declare the widened FOV on the projection layer.
- **Finding it:** the FOV is usually per-camera data (it varied by camera and mode in our case), so look for the copy of
  the projection rows, not a constant. Write watchpoints on the projection terms or on `tan(fov/2)` pairs found in memory,
  then walk the callers.
- **Pitfall:** the first copy we found widened the render but kept a culling band; one step upstream fixed both. If the
  band persists, you are still downstream of the culling camera.

### Culling for two eyes: middle pose and union FOV **[source]**
- Give the game's culling (and LOD) camera the **middle pose between the eyes** and the **union of both eyes' FOVs**, and
  render each eye with its own pose and projection. One head sample serves culling and both eyes ("culling and both eyes
  have to use the same head pose"). The generic answer to edge bands with off-axis per-eye frusta.
  `Crementif/BotW-BetterVR@07abe22303 src/game/botw/camera/stereo_view.cpp:161`.

### FOV lock **[ours]**
- **Mechanism:** compute `k` per frame as `target tan / game tan` (clamped), so the rendered FOV stays constant while the
  game zooms between cameras. Detect camera modes by FOV ranges with hysteresis (in our case flight used a markedly
  narrower FOV than walking) and give each mode its own target; glide between targets over a fraction of a second.
- **Measured:** without the lock the zoom factor ranged 1.1 to 3.3 in one session; with it 98 % of samples stayed within
  1.25 to 1.30, the rest at camera cuts. Setting the target to the headset's own vertical FOV removes magnification
  entirely, at a GPU cost (a much wider render).

### Zoom the layer **[ours]**
- Crop the game picture to fill the headset (a "fill" factor between whole-picture and fill). Cheap, but it magnifies:
  use it only on top of a widened FOV, to remove the last borders.

### Swap in the headset projection, keep the game's depth **[source]**
- **Mechanism:** build one projection from the average of both eyes' FOV angles, use it for both eyes and declare the
  same FOV on the layer, so render and declaration match. Copy the signs of the game's matrix (handedness, Y flip). In
  the vertex shader compute both the game's and the new clip position and keep the game's depth rescaled to the new
  `w` (`z' = z_game * w_new / w_game`): depth then still agrees with draws that were not changed (2D, clears).
- **Applies to:** clip-space or projection replacement in any shader-level layer; also a fix for the depth mismatch of
  our clip-space correction ([camera](camera.md)).
- Source: `hrydgard/ppsspp@b00192d54b Common/VR/PPSSPPVR.cpp:543`, `GPU/Common/VertexShaderGenerator.cpp:567`.

### Make GPU-side visibility tests always pass **[source]**
- When the game culls through a GPU query or a bounding-box test (common on consoles), force the answer to "visible"
  in VR. It does not help with culling done on the CPU.
- Source: `hrydgard/ppsspp@b00192d54b GPU/Common/DrawEngineCommon.cpp:194`.

### Shrink clip space to show off-screen geometry **[source]**
- Dividing clip x, y by a factor (3 for a "180-degree wrap-around") shows geometry the game sent beyond the frame, onto
  a wide cylinder. The project's own UI warns that "large visual artifacts are common": the game culled the rest. It
  confirms our dead end: widening at the consumer leaves culling narrow.
- Source: `amwatson/CitraVR@f71bf657d5 src/video_core/shader/generator/glsl_shader_gen.cpp:129`.

### Other culling consumers **[source]**
- **Gameplay visibility queries** ("can the camera see this sphere"), used by game logic rather than rendering: answer
  them per eye (visible if either eye sees it), with a margin for third-person cameras.
  `Crementif/BotW-BetterVR@07abe22303 resources/BreathOfTheWild_BetterVR/patch_FixVisibilityChecks.asm:53`.
- **GPU occlusion culling** built from one view's depth (hierarchical Z, instance occlusion): turn it off in stereo
  ("doesn't work with native stereo mode (sometimes)"). Another cause of pop-in at the edges besides the CPU frustum.
  `praydog/UEVR@4ee5c6b616 src/mods/VR.cpp:1541`.

### Visibility computed from the mono camera, everywhere **[source]**
- CPU readbacks of depth for occlusion culling (one engine): objects the other eye or the head can see get culled; hand
  the readback a blank buffer. Scissor rectangles built for the mono view clip shifted geometry; region copies (glass
  refraction) sized for the mono view need widening. `bo3b/3Dmigoto@b52b130412 Dependencies/d3dx.ini:1020`, `:731`.

### Find the culling function automatically **[source]**
- For each function in a symbol map: patch it to return 0 (or 1), load a savestate, render, count primitives and draws,
  screenshot when the count changes; keep the functions that changed it, restart and skip on crashes. Hours per game,
  but unattended. The resulting "disable culling" patches make a function return at once.
  `CarlKenner/dolphin@b457afd609 Source/Core/Core/ARBruteForcer.cpp:1`.

### Turn zoom into a dolly **[source]**
- When the game zooms below a minimum FOV, keep the headset's FOV and move the camera forward so objects at an aim
  distance fill the same angle. An alternative to the FOV lock for zoomed views (scopes, close-ups).
  `CarlKenner/dolphin@b457afd609 Source/Core/VideoCommon/VertexShaderManager.cpp:1395`. A "telescope eye" (one eye magnified) is the other
  option, see [comfort](comfort.md).

### Replace the projection outright **[source]**
- Overwrite the engine's per-eye projection with the runtime's off-axis one (reverse-Z, infinite far, the game's near
  plane): game zoom is ignored by construction. Optional symmetric or matched frusta (each eye fills a sub-rectangle,
  cropped at submit) for effects that assume a centred frustum. `praydog/UEVR@4ee5c6b616 src/mods/vr/FFakeStereoRenderingHook.cpp:5057`.
- Effects that use a "screen centre" constant must be shifted for each eye's asymmetric frustum, or centre-based
  effects and targeting drift. `Crementif/BotW-BetterVR@07abe22303 src/game/botw/camera/stereo_view.cpp:317`.

### Lock the rendered FOV to the headset through the game's FOV scale **[ours]**
- **Mechanism:** when a port exposes a live FOV multiplier (a float the camera code multiplies the FOV by), steer it from
  the frame's observed projection: `scale *= target / current` in angle terms (the rendered angle is linear in the
  multiplier). The camera update that uses it runs a frame before you observe it: apply a partial step (about a third)
  each frame, or it oscillates. Converged in about a second from 50 to 108 degrees vertical.
- **Pitfalls:** it also cancels zooms (aiming down sights): usually wanted in VR. A 16:9 frustum as tall as a headset's
  view is about 145 degrees wide: the frame rate fell by 40 % for pixels the headset never shows (next entry).

### Render the headset's frustum shape into the game's image **[ours]**
- **Mechanism:** find the one function that builds the view frustum (projection and CPU culling both from it; an
  ultrawide or Hor+ fix in a port often hooks it) and scale its aspect by `headset_aspect / (16/9)`. Keep the render
  target 16:9: an OpenXR projection layer gives each eye its own field of view, so non-square pixels are fine.
- **Cost and risk:** frees the work of the unseen width (37 -> 42 fps measured at 108 degrees vertical). The UI and
  any separately projected view model are still laid out for 16:9: correct the HUD's aspect in its transform.
- **Leave alone:** the generic frustum helper that lights, shadows and probes also call.

## Headset FOV is asymmetric **[ours]**
Each eye sees further outward (temporal) than inward (nasal). With a symmetric layer, the part of the picture visible
to both eyes is limited by the **narrowest** side. Size HUD fits and margins with the narrowest side, not the widest:
using the widest side put the HUD edges outside what the eyes could see.

### Fit asymmetric lens bounds to a fixed game projection **[ours]**

- **When to use it.** If the game already renders a symmetric image and changing its projection breaks culling,
  submit a different OpenXR image rectangle and matching field of view per eye. This preserves angular scale
  within the rendered area. It cannot reveal missing geometry or reduce the cost of drawing the original image.
- For source width `W` and horizontal half-angle tangent `X`, map each signed lens tangent `t` to
  `W × (1 + t / X) / 2`. For height `H` use `H × (1 - t / Y) / 2` with vertical half-angle tangent `Y`.
  We multiplied lens tangents by 1.05 for reprojection margin. Round the outer bounds outwards and clamp to the
  texture. Recompute the submitted FOV **from the final pixel edges** with the inverse mapping and arctangent.
  A smaller rectangle with the old FOV stretches the world. Fall back to the full view for invalid bounds.
- **Verify.** One simulated profile selected 777 × 540 regions from 960 × 540 at horizontal origins 0 and 183.
  Check the forward ray stays fixed in angle as the crop changes. Use the [common HUD area](hud-ui.md) for text.

## Dead ends **[ours]**
- Scaling the projection in the main scene constant buffer, in the render-side camera object, or at a later hand-off:
  no visible change. The draws used matrices built from an earlier camera copy.
- Shader-side clip scaling: equivalent to zoom, the culling band returns.

## Verify
- Captures at several `k` (1.0, 1.4, 2.0): wider picture, no band at the edges, smaller objects.
- Log the game's FOV, the factor and the resulting rendered FOV per second; check the distribution over a session.
