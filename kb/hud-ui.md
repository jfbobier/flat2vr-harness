# HUD and UI

> The HUD is laid out for a flat screen and the game's own camera. In a headset its edges fall outside the visible
> area, world markers land where the game camera (not the head) would see their targets, and an aiming reticle at the
> screen centre is not where the game aims.

## Identify the UI draws **[ours]**
- UI is usually drawn into its own canvas without depth, after the 3D scene. Do **not** hard-code its size: it followed
  the output resolution (1920x1080 by default, 3840x2160 with a resolution patch). Match "16:9, at least 1280 wide, no
  depth" instead.
- List the vertex shaders of draws into that canvas (a draw-stats mode), then skip them one at a time to see which
  element each one draws. The list is per game: expose it as a setting.
- Traps met: a shader drawing a full-canvas composite looks like UI (exclude vertices at the clip-space corners,
  `|x| >= 0.999` and `|y| >= 0.999`); UI glow is a redraw of the UI into a small blur target (transform it too, or a ghost
  stays behind); text and its background box may use different shaders (both must be in the list).

### Tell 2D from 3D by the projection's shape **[source]**
- A draw is 2D when its projection is orthographic or affine (`m[15] == 1`), identity, has a translation column of all
  ±1, or a huge x/y scale. 2D draws keep the game's projection and stay head-locked; 3D draws get the VR treatment. No
  per-game list, but odd projections get misclassified (hence per-game flags).
- Rewrite the VR constants on every draw, not only when the game's matrices change: the result depends on the draw's
  class and the pose.
- Source: `hrydgard/ppsspp@b00192d54b Common/VR/PPSSPPVR.cpp:662`, `GPU/Common/ShaderUniforms.cpp:234`.

### Pick HUD draws by render state **[source]**
- Among 2D draws, HUD = alpha-blended, textured with alpha, not a clear, not a framebuffer-sized texture (and, in one
  variant, not untextured, so fades stay full-screen). Shrink those toward the centre in clip space (default 0.3).
  A state-based filter like this is a good way to pre-select candidates for a shader-hash list.
- Source: `hrydgard/ppsspp@b00192d54b GPU/Common/ShaderUniforms.cpp:189`.

### Capture the UI on its own and show it as a compositor layer **[source]**
- **At the UI draw call:** while the engine's UI renderer draws, swap its render target for a private texture, so only UI
  lands there; clear it each frame and submit it as a quad or cylinder layer (sharper than UI in the eye buffer and not
  affected by reprojection). HDR UI composition gave a black overlay and was turned off. `praydog/UEVR@4ee5c6b616 src/mods/vr/FFakeStereoRenderingHook.cpp:6060`.
- **At the command where the 3D image is finished:** copy colour and depth for the eyes, clear the buffer to transparent,
  let the HUD draw onto it, and use its alpha as the layer's mask. One hook, no shader list; UI blends that overwrite
  destination alpha leave holes and need their alpha factors rewritten. `Crementif/BotW-BetterVR@07abe22303 resources/BreathOfTheWild_BetterVR/patch_RND_Find3DFrameBuffer.asm`.
- **Through the window:** turn off the desktop mirror of the VR view, so the window shows only the UI drawn after stereo,
  and blit it to a texture at the end of the frame; or move UI canvases to a capture camera on an unused layer.
  `Raicuparta/uuvr@de8e9218f8 Uuvr/VrUi/PatchModes/ScreenMirrorPatchMode.cs:46`.

### Put markers on their targets **[source]**
- **The engine's own world-space UI:** switch each screen-space UI element to world space at draw time (on top, without
  tone mapping), place it at the UI distance, and move elements attached to world positions to those positions, scaled
  by distance. `praydog/REFramework@22c713cef9 src/mods/VR.cpp:2349`.
- **Patch the world-to-screen function at HUD call sites** (chosen by return address): the marker goes where the ray
  from the eye to the world point crosses the HUD quad. Exact, but every call site must be found.
  `Crementif/BotW-BetterVR@07abe22303 src/game/botw/interface/interface_hooks.cpp:39`.

### Classify draws by viewport **[source]**
- Compare each viewport with the final image: square or power-of-two viewports at an edge are render-to-texture (shadow
  maps), full-screen with depth near 1 a skybox, halves and quarters split-screen, anything smaller a HUD element; an
  orthographic projection is 2D. Free and generic, useless when the HUD shares the world's viewport.
  `CarlKenner/dolphin@b457afd609 Source/Core/VideoCommon/VertexShaderManager.cpp:167`.
- The same emulator turned an orthographic HUD into a "thick pane" at a set distance, using the HUD's own depth values
  for parallax inside it. `CarlKenner/dolphin@b457afd609 Source/Core/VideoCommon/VertexShaderManager.cpp:1773`.

### The UI phase of a frame, from the engine's generic UI shader **[ours]**
- **Mechanism:** many engines draw HUD, menus and movies with one generic UI vertex shader into the finished scene colour
  after post-processing, before the display copy. Start a "UI phase" at that shader's first draw, end it at the display
  pass, and transform every depth-test-off draw in the phase with `w == 1` vertices. Log the shader pairs seen in the phase
  once (a dev variable): there are few.
- **The corner rule, per draw:** keeping vertices at the canvas corners in place protects full-screen passes, but it
  stretches HUD lines that end in a corner. Apply it only to unknown shaders in the phase, never to the UI shader itself
  (movies drawn by it only happen in frames without a 3D camera, where the transform is off anyway).
- **Depth:** with multiview, give the panel `W = distance` (scale X and Y by it too): the per-view clip offset then places
  the HUD at that distance in both eyes instead of at infinity.

### Hiding the first-person view model and everything attached to it **[ours]**
- **Mechanism:** view models are drawn with their own projection (a near plane ~20x closer than the world's). Draws whose
  view constants show that near plane are skipped. Attachments (emissive lights, ammo indicators) may carry no view
  block: their vertex constants hold a matrix premultiplied by the same projection, recognisable without knowing the
  object: its z row = -m22 times its w row (xyz) and z.w = -m22 w.w + m23, with the view model's m22 / m23.
- **Cost:** scanning every constant buffer of every draw for that signature cost 60 % of the frame rate on the GPU
  command thread. Learn the buffer sizes the matrices were found in, check those always and others on one call in 16:
  13 % left, a new weapon learned within a fraction of a second.
- **Finding the draws:** a one-frame pass log (shaders, targets, depth) and a live skip list by shader hash. Skipping
  draw-index ranges misleads (the order changes with the view) and skipping large sets blows out auto exposure: bisect by
  shader and judge by eye, not by a pixel metric.

## Screen-fixed HUD **[ours]**
- Scale the UI vertices towards the centre so the whole HUD fits the visible part of the view. Automatic scale =
  fraction of the picture the headset shows (use the narrowest eye side, see [fov-culling](fov-culling.md)) times a
  margin. A uniform scale keeps the aspect ratio, so on near-square headsets it gets small.

### Keep the HUD and weapon pointer separate **[ours]**

- In packed stereo, find flat blended sprites drawn with one viewport per eye. Compute a common scale from the
  smallest ratio of absolute lens to source FOV tangents across both eyes and all four edges, capped at one.
  Scale around **each eye's centre**. Transform its scissor around the same centre, rounding outwards. Scaling
  around the packed surface centre pulls the two HUDs towards the seam. Leaving the old scissor clips text.
- Keep full-screen effects and the world at their original scale. Project the weapon forward direction into
  the corrected view basis, divide right and up by forward depth and their respective half-FOV tangents, and
  draw the pointer in the uncropped eye images. Hide it behind the camera, off-screen or on stale tracking.
  Shrinking that pointer with the HUD makes it miss off-centre targets.
- **Verify.** With [asymmetric lenses](fov-culling.md) simulated, a common scale of 0.588 kept the score,
  map and ammo in both eyes. Fire off-centre with fitting on and off. Check small text and world labels separately.
  Text gets smaller and a flat sprite classifier can also catch a marker meant to stay over an object.

## World-locked HUD **[ours]**
- **Mechanism:** a per-vertex 3x3 projective transform in the UI vertex-shader epilogue: game-screen position ->
  direction in the *game* camera (using the game's own, unwidened projection) at a panel depth D -> into the head-turned
  render camera -> onto the rendered frustum. Output `w` = panel depth so native stereo gives the HUD a depth. Markers then
  sit on their world targets and the reticle points where the game aims.
- **Depth choice:** with an orbiting third-person camera only markers at depth D are exact; far targets (reticle,
  objectives) matter most, so D = a multiple of the orbit pivot distance (6x, clamped) worked; character-attached
  prompts drift slightly.
- **Pitfall:** narrow-FOV camera modes make the panel (the game's view) small in a wide render: give it a size setting.

## Menus, title screens, movies
Show them on a flat quad layer ([cutscenes-menus](cutscenes-menus.md)).

## Telling elements apart inside one shared UI shader **[source]**
- Feed facts about the draw into the shader and branch on them: is a depth target bound (a world marker drawn into the
  scene versus a screen HUD element), which texture is bound (the crosshair), which partner shader, the vertex, index
  and instance counts, or a fuzzy match on a resource's format and size. One UI shader can then treat crosshair,
  nameplates and menus differently. `bo3b/3Dmigoto@b52b130412 Dependencies/d3dx.ini:856`, `DirectX11/IniHandler.cpp:2634`.
- **Crosshair depth:** sample the scene depth under the aim point and give the crosshair that parallax.
  **Mouse menus:** draw a software cursor at present time, at a chosen depth (the hardware cursor "cannot be moved to
  depth"). `bo3b/3Dmigoto@b52b130412 Dependencies/ShaderFixes/mouse.hlsl:75`.

## HUD placement **[source]**
- Follow the head's yaw smoothly, or only once the head is more than about 20 degrees away (lazy follow); recentre at
  cut-scene starts and ends. `praydog/REFramework@22c713cef9 src/mods/VR.cpp:2873`, `Crementif/BotW-BetterVR@07abe22303 src/rendering/renderer.cpp:919`.
- Lock full-screen UI (menus, map, scope) in front of the player; wait a few frames before unlocking, because some menus
  blank for a moment between tabs. `Crementif/BotW-BetterVR@07abe22303 src/game/botw/interface/interface_hooks.cpp:18`.
