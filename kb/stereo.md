# Stereo

> Two eyes, two viewpoints. The options trade GPU cost and engine work against artefacts.

## Techniques

### Reuse a stereoscopic TV mode **[ours]**

- **Find it.** Check the display settings, per-eye viewport changes and the surface passed to the desktop
  compositor. Enable the mode for this process. Inspect the image before mirror conversion. Two half-width
  viewports in the scene can become two vertically stacked views with blank rows between them at presentation.
- **Extract it.** Identify the active row intervals with a capture. Scale their boundaries to the source height,
  add the rectangle origin and copy each interval to its eye. Splitting exactly in half includes padding.
  Keep a single-image fallback for menus and movies. [Check the raster size separately](performance.md).
- **Trade-off.** The game supplies both viewpoints and its own convergence. It still needs head tracking,
  and TV depth may feel wrong at headset scale. Verify the top and bottom edges, eye order and near/far disparity
  at two resolutions. A stereo pair alone does not imply that the player controls the [camera](cutscenes-menus.md).

### Two Vulkan passes from one game update **[ours]**

- **Where it fits.** A mono port translates the game's GPU commands into a list of render passes. Record game
  state once. Replay each relevant pass for a second framebuffer before its consumers run. Reuse geometry,
  duplicate writable colour and depth targets, and remap sampled views, resolves and post passes to the same
  eye. Run game-visible queries once. Both images carry the same simulation step and sampled head orientation.
- **Separation.** With a centred perspective camera, one world unit per metre and clip `w` equal to forward
  distance, use opposite horizontal clip shifts of magnitude `(IPD_metres / 2) / tan(horizontal_FOV / 2)`
  before perspective division. Give the second pass its own aligned uniform range. Limit near disparity by
  tapering the shift towards zero as `w` approaches zero. Check the sign against a nearby object.
- **Pitfalls.** Full-screen quads also used the main depth target. Classify flat draws separately and exclude
  point sprites. A constant `w = 1` was a useful clue in one renderer. Shared visibility, off-camera shadows
  and screen effects can still disagree. Duplicating attachments costs memory and replay costs GPU time.
- **Verify.** Compare against mono and alternating eyes at the same resolution. Count both eyes, check
  [image disparity](01-testing-without-a-headset.md#testing-stereo-with-image-patches-ours) and inspect a moving
  object for a one-tick lead. Equal counts alone cannot prove the second pass reached presentation.

### Native stereo: both eyes in one pass (multiview / instanced) **[ours]**
- **Mechanism:** render the main view into two-layer images with a view mask (Vulkan multiview); each draw writes both
  layers, with a per-eye clip-space offset (`P * (-eye offset)`, about ±IPD/2 in view space). Compute passes on main-view
  images run once per eye. Uploads, copies, resolves and clears of main-view images must handle both layers.
- **Pros:** both eyes from the same game frame, full frame rate per eye; the game's own TAA, blur and DoF run per eye
  with no cross-eye history.
- **Pitfalls:** key the shader cache separately for the stereo variant: a stale mono cache made both eyes identical.
  Every image the main view touches must become layered; missed ones show as wrong-eye content. Porting it into a core
  that has diverged from the reference means hand-porting the image, pipeline and shader-emission parts.
- **Verify:** measure disparity: near objects a few pixels of crossed disparity, distant ones about zero, correct sign.

### Alternate-eye rendering (AER / AFR) **[ours]**
- **Mechanism:** each game frame renders one eye (camera offset ±IPD/2), alternating; each eye keeps its last image and
  the compositor reprojects both for head rotation.
- **Pros:** no renderer changes beyond the camera offset.
- **Pitfalls:** each eye updates at half the game rate (a 30 FPS game gives 15 Hz per eye: unusable; 60 FPS gives 30);
  TAA and motion vectors mix the eyes' histories (ghosting); the image presented at a flip may belong to the *previous*
  frame, so the eye label must be swapped, check it with a near object.

### Delayed flips and centred sights **[ours]**

- **Symptom.** Swapping the eyes fixes depth at rest, but the scene still swims on a head turn. One port's
  display flip presented the preceding camera update. Track the eye, orientation and serial together through
  the flip queue. Match the displayed buffer, preserving order when buffer IDs are reused. Cache the pose with
  each eye's image. A fixed one-frame delay only applies if a trace shows that delay.
- **Transitions.** Seed both eye caches from the first gameplay image after a menu. For a single-camera optic
  whose reticle doubles, send a fresh centred projection to both eyes while sighted. Keep it through the lowering
  animation (160 ms in one port). This trades depth for alignment, with head tracking still active.
- **Verify.** Turn during a menu exit and through repeated sight changes. Trace each displayed serial back to
  the camera sample. Look for a stale menu, a jump in the reticle or an eye stuck on the last sighted frame.

### Synthesise the second view from depth (depth-image-based rendering) **[source]**
- **Mechanism (the general, published technique):** take the final colour image and the depth buffer, linearise depth,
  and shift each pixel horizontally by a parallax that grows with distance from a zero-parallax plane; fill the holes
  that open beside foreground objects (stretching, blur, or background seen in earlier frames). Public references:
  screen-space re-projection stereo as shipped in CryEngine 3 titles, and the depth-image-based rendering literature.
- **Artefacts:** halos where colour and depth disagree (hair, fur, antialiased edges, TAA or upscaler jitter); UI and
  transparencies take the depth of what is behind them; a first-person weapon with its own near plane and FOV gets the
  wrong depth; holes grow with eye separation and nearness, so VR-scale separation on near objects is the worst case;
  no head parallax without a separate reprojection.
- **Where it is acceptable:** a 3D "theatre" for cut-scenes and menus (we have the depth buffer and the exact
  projection, so the linearisation would be exact), slow third-person cameras, games whose camera cannot be hooked, a
  stopgap. Not as the main path. Not for pre-rendered movies (no depth).
- Seen in: `BlueSkyDefender/Depth3D@18144f178c` (ReShade shaders). Its main files are proprietary ("All Rights Reserved"; the author asks that their
  code not be copied, ported or rewritten), so only the general concept is described here.

### The clip-space stereo model and what it breaks **[source]**
- Driver-level "automatic" stereo draws everything twice and shifts each vertex shader's output: `clip.x += sep * (clip.w
  - conv)` (zero at the convergence depth, growing with depth). Our first camera attempt (a clip-space correction in every
  vertex shader) is a generalisation of it, so the catalogue of fixes made for that model is the list of what such an
  approach breaks: every consumer of camera data that does not go through the vertex position.
  `bo3b/3Dmigoto@b52b130412 nvstereo.h:216`, `Dependencies/d3dx.ini:747`.
- Composing the head pose into the render camera at its producer ([camera](camera.md)) avoids that whole class, except
  values computed once from a single camera (see [lighting-shadows](lighting-shadows.md)).

### Which resources must be per eye **[source]**
- Automatic stereo guesses per surface (square surfaces such as shadow maps mono, screen-sized targets per eye); wrong
  guesses give "one eye" rendering, and compute shaders had to be forced per eye to fix "a lot of one eye issues". For a
  multiview port the same split: **shared** = view-independent (shadow maps, probes, lookup tables); **per eye** =
  view-dependent (screen-space reflections, ambient occlusion, TAA history, bloom chains, compute light buffers).
  `bo3b/3Dmigoto@b52b130412 Dependencies/d3dx.ini:1011`.


### Mono with head tracking as the safe default **[source]**
- One emulator ships mono (one view, head-tracked) by default and marks stereo experimental: stereo needs an accurate
  world scale per game (a table of about 900 entries), and some games cannot be rendered twice at all.
- Source: `hrydgard/ppsspp@b00192d54b assets/compatvr.ini:152`, `Core/Config.cpp:1603`.

### Every target layered, not only the main pass **[source]**
- With multiview, every emulated framebuffer has two layers; framebuffer-fetch emulation and internal blits sample the
  current eye's layer; presentation copies each layer to the eye's swapchain slice. A checklist for any multiview port.
- Source: `hrydgard/ppsspp@b00192d54b GPU/Vulkan/GPU_Vulkan.cpp:236`, `GPU/Common/Draw2D.cpp:221`.

### Use the game's own stereo **[source]**
- A platform with native stereo (a handheld rendering both eyes) gives a stereo pair for free; to apply your own head
  tracking instead, push the game's own disparity near zero and use its per-eye flag to know which eye a draw is for.
- Source: `amwatson/CitraVR@f71bf657d5 src/core/hle/service/hid/hid.cpp:315`, `src/video_core/rasterizer_accelerated.cpp:568`.

### Render twice per game frame without advancing the world (synchronized sequential) **[source]**
- **Mechanism:** after the first eye, draw the viewport again for the second eye, then skip the next engine tick (its
  time goes to the following tick) or the next draw, so world time does not move between the eyes. In a job-based
  engine, replay the render part of the frame's job list for the second eye, leaving out simulation jobs (physics,
  movie update: "movies play twice as fast", cloth: an extra physics step, particle and fluid updates) and raise the
  maximum frame delta so the halved rate does not slow the game.
- **Artefacts (from the project's documentation):** native stereo is best and keeps TAA and upscalers but crashes some
  games; synchronized sequential ghosts with TAA and needs motion blur off; skipping draws can run particles at the wrong
  speed; alternate frames cause eye desync and nausea, and motion blur "freaks out" with it (forced off).
- Source: `praydog/UEVR@4ee5c6b616 README.md:69`, `praydog/UEVR@4ee5c6b616 src/mods/VR.cpp:1578`, `praydog/REFramework@22c713cef9 src/mods/VR.cpp:3063` (`:3124` the movie comment).

### Give each eye its own temporal history **[source]**
- TAA history, the previous-frame matrices behind motion vectors, occlusion history and eye adaptation live in a per-view
  state. Allocate two and swap them per eye ("ghosting fix"), and when rendering the second eye as a separate pass rewind
  the frame counter first: the comment says it "fixes motion vectors in the right eye". This keeps TAA usable where we
  switched it off. `praydog/UEVR@4ee5c6b616 src/mods/vr/FFakeStereoRenderingHook.cpp:5339`, `:3418`.

### Record the frame once, replay it for both eyes with explicit mono sections **[source]**
- The game builds its GPU command list once; a wrapper recomputes every camera-dependent constant for the left eye,
  then emits custom command packets: open a stereo scope (drawn once with multiview), the right eye's values as overlays,
  and mono sections (shadow cascades and environment cube faces drawn once from the centre camera). Simulation runs once
  per frame, which suits a CPU-bound emulator. `Crementif/BotW-BetterVR@07abe22303 resources/BreathOfTheWild_BetterVR/patch_RND_StereoReplay.asm:148`.
- An older emulator used geometry-shader layered instancing (each primitive sent to layer 0 and 1, clip x shifted by
  the eye separation, parallel eyes) and kept render-to-texture passes mono. `CarlKenner/dolphin@b457afd609 Source/Core/VideoCommon/GeometryShaderGen.cpp:201`.

### Porting a multiview implementation to a sibling port **[ours]**
- **Mechanism:** ports of one lineage share their recompiler and renderer layout: the multiview hunks of one (shader
  epilogue clip offset per view, arrayed 2D images, twin pipelines, view mask, second compute dispatch, copies and uploads
  to both layers) applied to the other with a few rejects, fixed by hand. Rename every variable and cache key.
- **Eye images:** take them from the guest's display buffer, whose layers are the eyes, by a raw image copy into the
  swapchain-format ring: the buffer's real channel order can differ from its format (BGRA scan-out in an RGBA-typed image).
- **Pitfalls:** the shaders change (push data, arrays, view index): give them their own cache folder and bump the shader
  cache version, or stale SPIR-V loads. Editing CRLF sources with a text tool can rewrite every line ending: check the diff.
- **Measured (laptop GPU, 1080p per eye, 108 degrees):** alternate eyes 42 fps = 21 Hz per eye; multiview 30 fps = 30 Hz
  per eye, both eyes from the same game state.

## Scale
- A "world scale" setting (game units per metre) drives both eye separation and head translation; take the IPD from the
  runtime's view poses, with a manual override.

### Match the world cameras to headset IPD **[ours]**

- **Where it fits.** A TV stereo engine generates a centre camera, two world frusta and a separate weapon camera.
  Measure the distance between valid OpenXR view positions. Keep the native spacing until a plausible sample
  arrives, then retain the last good value on brief tracking loss. In this implementation 40–80 mm was a guard
  range and an explicit manual setting took precedence. Latch one value for the pair.
- At the frustum builder, identify the centre and its unit right vector. Accept a matching basis and
  near plane, with nonzero displacement confined to that vector. Preserve the sign and set each transient position
  to `centre ± right × IPD_metres × units_per_metre / 2`. Leave convergence, weapon depth and saved TV settings alone.
  Skip unfamiliar cameras. Incorrect units or applying separation twice will change perceived scale.
- **Verify.** Read the resulting positions back. Simulator settings of 64 and 70 mm gave world displacements
  of ±32 and ±35 mm in a metre-based port. Confirm the weapon camera is unchanged. Only a physical headset
  can establish whether convergence and world scale feel right.
