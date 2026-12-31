# Camera: making the head move the view

> The head must turn the view at the headset's rate, without lag, and without breaking what the game derives from its
> camera: culling, lighting, post effects, aiming. In a third-person game the view should also stay centred on the
> character.

## Symptoms
- Edges of the view empty or black after a head turn: culling still uses the game's camera (see [fov-culling](fov-culling.md)).
- Textures or effects that stay fixed while the view moves, ghost images: screen-space passes use another camera than
  the geometry.
- Sun and shadows moving with the head: lighting built from the original camera (see [lighting-shadows](lighting-shadows.md)).
- The view drifting from the head, or turning the wrong way in some camera modes.

## Techniques (most robust first)

### Compose the head pose at the camera's producer **[ours]**
- **Mechanism:** find the one place where game code copies its *logical* camera (what gameplay uses) into the *render*
  camera, and apply the head transform there: `M' = M * X`. Everything the renderer derives from that copy (inverse,
  view-projection, the previous-frame camera used by TAA and motion vectors, the culling frustum, per-draw constants,
  lighting) then agrees, while gameplay (controls, aim, camera logic) still sees the original camera.
- **Finding it:** dump the camera structures (view rows, inverse, projection, look-at target, up, forward, fov/aspect/
  near/far) at two poses; follow the copies with hardware write watchpoints and walk the caller chain; test a candidate
  with an execute breakpoint before writing anything permanent. The right point is the earliest copy; a later copy
  changed the picture but left culling behind.
- **Shipping it:** replace a few instructions with a jump to a small stub (do the displaced work, write the transformed
  rows, jump back). Check a signature of the bytes first and refuse to patch an unknown version; make sure no branch
  lands inside the patched range and the stub only uses registers that are dead there. Do not ship debug-register or
  exception-handler tracing: it is fragile and looks like cheating to anti-tamper code.
- **Third-person orbit:** rotate about the camera's look-at target (the character), not the camera's position:
  `t = K - O*K`. Clamp the orbit pitch so the camera never goes under the target (a minimum elevation of a few degrees
  below it), and offer a "level horizon" option.
- **Use the camera's own up**, not world up: games with gravity changes, flight or wall-walking roll the camera about the
  character's up.
- **Give the compositor the exact pose.** Keep a ring of the head transforms you published (with a serial). When a frame
  is rendered, recognise which transform it used (match its view rows) and submit the projection layer with that pose.
  Measured: head versus shown pose 0.3 to 1.3 degrees mean, every frame matched, against about 10 degrees for the
  stick loop below.
- **Applies to:** any entry point where you can patch game code (native ports, proxy DLLs, engine injectors use the
  engine's own camera object for the same effect).
- **Cost and risk:** per-game reverse engineering; one hook point per game version.

### The same principle in engine injectors **[source]**
- **Per-view callback:** an engine with a stereo device asks for each view's offset; compose game rotation x recentre x
  head x eye there, and subtract the head offset scaled by the world scale. Game logic never sees the head.
  `praydog/UEVR@4ee5c6b616 src/mods/vr/FFakeStereoRenderingHook.cpp:4745`.
- **Write before render, restore after:** set the camera joint to game x head at the start of rendering and restore it at
  the end, so the head never feeds back into game logic; set the camera's FOV and aspect from the headset so CPU culling
  widens too. `praydog/REFramework@22c713cef9 src/mods/VR.cpp:1450`.
- **Unity:** setting the camera's view matrix directly "breaks culling" (the comment's words, matching our clip-space
  experience); swapping the camera transform at frame start and restoring it at frame end keeps culling right.
  `Raicuparta/uuvr@de8e9218f8 Uuvr/VrCamera/VrCamera.cs:46`.
- **A recompiled console game:** hook the engine's render-camera and projection getters per layer, return a modified copy
  for perspective 3D layers only, and force any branch that culls from the raw camera onto the modified getter.
  `Crementif/BotW-BetterVR@07abe22303 src/game/botw/camera/stereo_view.cpp:132`.

### Keep the game's yaw, take pitch and roll from the head **[source]**
- **Mechanism:** reduce the game camera to its yaw; pitch and roll come only from the head (a level horizon). The mod
  owns a base yaw to which the game's stick yaw and snap or smooth turning add; the difference is written back into the
  chase camera so it follows. A new camera object (load, warp) resets the yaw. `Crementif/BotW-BetterVR@07abe22303 src/game/botw/camera/camera.cpp:390`.
- UEVR's "decoupled pitch" does the same and applies the removed pitch to the UI layer so menus stay where the game
  looks. `praydog/UEVR@4ee5c6b616 src/mods/VR.cpp:1390`.
- **Versus ours:** an alternative to orbiting the look-at target for third person (both projects rotate in place). The
  game's own stick or scripted pitch is lost unless aiming follows the head.

### Read the camera from the draws when you cannot reach game code **[source]**
- Take the modelview of the first 3D draw of each frame as the camera, split it into yaw, pitch and roll, skip frames
  with few primitives (menus) and position jumps over 2 m (another object). Draw-order dependent: "only works in some
  games". `CarlKenner/dolphin@b457afd609 Source/Core/VideoCommon/VertexShaderManager.cpp:2125`.

### Third person to first person **[source]**
- Attach the camera to a head bone or any component picked in an object browser, saved per game by object path; hide the
  head by collapsing that joint's matrix (shadows too, "hopefully"); skip the camera-shake update.
  `praydog/UEVR@4ee5c6b616 src/mods/UObjectHook.cpp:547`, `praydog/REFramework@22c713cef9 src/mods/FirstPerson.cpp:1801`.

### Make the game turn its own camera (head to right stick) **[ours]**
- **Mechanism:** a closed loop converts the error between the head's direction and the game camera's direction into
  right-stick input, so the game turns, culls and redraws for the new view by itself. Calibrate the stick (degrees per
  second per unit, linear range), add a dead band, clamps, and make the output go stale after a few hundred ms so a
  stalled game never keeps the stick deflected. The renderer only corrects the residual error.
- **Pros:** almost no knowledge of the engine; culling is right by construction.
- **Cons, all met:** lag and overshoot; it fights the player's own stick (fold the player's input into the reference);
  it breaks when the game steers its own camera (falls, scripted moments): add a divergence guard that releases the stick
  when the error is large and not shrinking, and recentres when the game camera settles; in unusual camera modes
  (flight, hovering, after gravity changes) the stick's response changes sign and cross-couples axes, and the loop
  becomes erratic and disorienting. Movement direction follows the head.
- **Verdict:** a good first step and a fallback, not the end state.

### Correct the image in every vertex shader **[ours]**
- **Mechanism:** with a shader recompiler you can append `clip' = P * A * P^-1 * clip` to every vertex shader, where `P`
  is the game's projection and `A` the head motion in view space. Gate it to the main scene: depth-tested draws into
  the main render target, `w != 1`; leave full-screen passes and shadow maps alone (shadow cameras may use the same
  constant layout: filter by target size).
- **Pros:** needs only the projection; works on day one.
- **Cons:** CPU culling still uses the game's frustum (empty band at the edge); lighting, post, reflections and TAA use
  the original camera, so some textures stay put while the view moves and ghosts appear; shadows follow the head.
- **Verdict:** a quick proof of head tracking. Replaced by the producer hook.

### Leave the game camera alone: render wide, let the compositor turn **[source]**
- **Mechanism:** the game renders once with a doubled horizontal FOV onto a 180-degree cylinder layer fixed in the
  world; head rotation is done by the compositor. Translation and stereo can still be added to the view. On by default
  in one emulator ("immersive mode").
- **Pros:** never fights the game camera; tracking as smooth as the compositor. **Cons:** whatever the game culled is
  missing at the sides; not a real head camera.
- **Verdict:** a low-risk "theatre" mode worth offering next to a full head camera.
- Source: `hrydgard/ppsspp@b00192d54b Common/VR/PPSSPPVR.cpp:564`, `Common/VR/VRRenderer.cpp:527`.

### Compose at the GPU when it receives a separate view matrix **[source]**
- **Mechanism:** an emulated GPU that gets world, view and projection separately can pre-multiply the inverse head pose
  onto the view per eye. Lighting computed on that GPU then follows for free. A per-game "mirroring variant" (which of
  yaw, pitch, roll to negate, guessed from the signs of the projection diagonal, overridable per game) handles games of
  different handedness; passes with an identity view are left untracked.
- **Pitfall:** CPU culling in the game still uses its own camera.
- Source: `hrydgard/ppsspp@b00192d54b Common/VR/PPSSPPVR.cpp:681`, `assets/compatvr.ini:86`.

### Find the camera in shader constants statistically **[source]**
- **Mechanism:** score every constant register over thousands of draws: a register is the view matrix when its 3x3 stays
  within [-1, 1] and is rotation-like, its translation exceeds 1, and its last row reads 0,0,0,1. A second score finds a
  game's own per-eye flag (a small scalar that flips sign about every other draw). Then inject the head rotation there.
  Stop collecting after a fixed number of draws to save CPU.
- **Applies to:** any layer that sees constant uploads (a proxy DLL watching constant buffers, a GPU emulation core).
- **Pitfalls:** can lock onto the wrong register: keep a manual override and a test mode that steps through candidates
  live (one button press per candidate, in the headset). Culling is not widened.
- Source: `amwatson/CitraVR@f71bf657d5 src/video_core/rasterizer_accelerated.cpp:306`, test mode `src/android/app/src/main/jni/vr/vr_main.cpp:1310`.
- Our `harness/analysis/matfind.py` applies the same shape tests offline to buffer dumps.

### Second game, same technique: start from the port's free camera **[ours]**
- **Mechanism:** community native ports often ship a free camera or photo mode. Its hook usually sits exactly at the
  write of the view's final transform, just before the call that derives the view matrices: the producer above. Compose
  the head there (rotation in the camera's own axes, head translation in its basis, both relative to a yaw-only
  reference) and call the game's refresh as before.
- **Pairing frames with poses:** if the renderer already decodes the world camera from a known constant block (a port's
  temporal upscaler or motion-vector code does), match that against the poses you wrote. Pick the camera most G-buffer
  draws of the frame use: first-person weapons often draw with a camera of their own. Expect the GPU camera to be the
  pose written one frame earlier when the game copies the finished frame to the display at the start of the next one.
  With the head still, consecutive poses are nearly equal: break ties by sequence order after the last match.
- **Pitfalls:** check that the game does not read the transform back next frame (hold a 30 degree head turn for
  seconds: the view must stay put, not spin). The first-person weapon may be placed from the aim, not from the view: it
  stays where the body aims (good) while the screen crosshair no longer marks the aim.
- **Verify:** free camera on, pitch 45 degrees: geometry at the edges of the new view is drawn (culling follows);
  then the same with the head pose; the match log shows every 3D frame matched.

### Head aim through the game's look input **[ours]**
- **Mechanism:** with the head composed at the camera producer, the view and the player's aim differ: shots go where the
  body aims. Keep a base heading (the stick / mouse turns it at the game's own rate), build the view as base + head,
  and steer the player's look toward the view's forward by replacing the game's look input each frame (half the heading
  and pitch error per frame at an adaptively estimated rate per unit of input; signs measured once, then fixed). Raise
  the player's turn-speed limits and accelerations while steering so the head never outruns the body.
- **Pitfalls:** the game's "turn speed" limits are not the input gain: measure it (body turn per frame / input). An
  adaptive sign flip on noisy frames made the loop push the wrong way: fix the signs. Let go and re-anchor when the
  error stays large (the game steering its own camera). The input routine also feeds radial menus and turrets.
- **Verify:** turn the simulated head 30 degrees and pitch 20: the loop's mean error falls to ~0; fire at a wall: the
  impacts sit at the reticle (the HUD centre of the head view).

### Independent hand aim **[ours]**

- **Symptom.** In a first-person game a hand-driven crosshair moves, but bullets still hit the centre of the view.
  Find the look update that sets the firing direction and the later camera update used for rendering.
- **Mechanism.** Locate the headset and the chosen controller's aim pose in the same reference space at the same
  predicted display time. In a yaw/pitch engine, compute `d = hand - head` per axis, wrapping yaw at 180 degrees.
  Limit the offset so a resting controller pointing backwards cannot spin the player.
- Accumulate head turns as `h`. Feed the **change** in `h + d` since the last consumed sample to the game's look
  code, leaving ordinary stick turns intact. A late prediction may read the pending change without consuming it.
  Remove the sampled `d` from the render camera only. With a stationary hand, a head turn cancels out of the shot
  direction and stays in the view. Using a newer hand sample for just one half of this operation causes drift.
- Project the game's resulting aim direction through the corrected camera to draw a
  [pointer](hud-ui.md#keep-the-hud-and-weapon-pointer-separate-ours).
  Set `d` to zero for head aim, a lost pose or an unsupported vehicle camera. Re-anchor on resume or recentre.
- **Limits and test.** This needs two hooks and gives rotational pointing. The game owns the muzzle position,
  animations and pitch limits. [Test head and hand separately](01-testing-without-a-headset.md#testing-independent-aim-ours)
  and check that the marker follows actual impacts even near the edge.

## Dead ends **[ours]**
- Rewriting view and projection in the main scene constant buffer: lighting and post changed, geometry did not. The
  geometry used per-draw matrices built elsewhere on the CPU.
- Overwriting persistent camera fields (projection, tan of half-FOV) from a side thread: they are derived values,
  rebuilt every frame from an upstream source.

## Verify
- Sweep head yaw and pitch in the simulator and capture each step: the character stays centred (third person), newly
  revealed edges are fully drawn, no ghost, lighting fixed to the world.
- Log the head pose against the pose of each rendered frame; report mean and worst error and unmatched frames.
