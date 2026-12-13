# Post effects: motion blur, depth of field, TAA and friends

> Effects designed for a screen often hurt in a headset. Motion blur fires at every head turn once the head drives the
> camera; depth of field blurs what the player looks at; TAA and its history ghost when cameras change per eye; vignette,
> grain and chromatic aberration are uncomfortable.

## Find the pass **[ours]**
1. **Get the frame structure** from a pass log: shadow maps, G-buffer, lighting, post chain, UI canvas, composite.
   Post passes are typically full-resolution full-screen draws or dispatches after lighting, and chains at
   quarter/eighth resolution.
2. **Skip one candidate at a time under a controlled stimulus** and compare captures:
   - motion blur: the picture changes **only while the camera turns** (edges sharp while turning when skipped), still
     frames unchanged;
   - bloom / exposure / sky: still frames change (a skipped bloom chain halved the mean luminance);
   - TAA: sharper still frames and shimmering edges when skipped (in our case no single pass was "the TAA": the
     resolve was spread over several).
3. **Check what you capture.** A washed-out VR image was the game's own post chain, not the port's upscaler: check whether
   the eye image is taken before or after any scaling of your own.

## Disable it safely
- **Skip the pass, in 3D frames only** **[ours]**: a skip list by shader hash applied when the 3D-frame counter says
  gameplay; menus and cut-scenes keep their effects. Offer a setting to bring it back.
- **Never zero an effect's strength parameter** **[ours]**: setting depth of field to 0 made the engine take its
  no-DoF path and free the DoF render targets, and a later pass read the freed resource handle: a crash at every
  cut-scene start. Keep a tiny non-zero value instead (the pass and its targets stay alive, the blur is invisible).
- **Force a shader input** (for example a mask sample fixed to 0) instead of skipping, when the pass also does work you
  need: a community VR layer did this for depth of field with a "shader hash : image slot : value" rule.

## Engine settings as the switch, re-applied every frame **[source]**
- Where the engine has settings or console variables, use them instead of skipping passes, and **set them again every
  frame**: games reset them. The two engine injectors turn off motion blur, TAA, lens distortion, lens flares,
  chromatic aberration, volumetrics, engine overlay layers ("double vision") and HDR, uncap the frame rate, and force
  dynamic shadows **on**. Neither forces depth of field off (one offers only its quality setting), consistent with the
  freed-resource crash above. `praydog/UEVR@4ee5c6b616 src/mods/vr/CVarManager.cpp:83`, `praydog/REFramework@22c713cef9 src/mods/VR.cpp:1807`.
- **Screen-space effects worth checking in every game:** sun lens flares and rain splatter (stubbed by shader hash in
  one mod), god rays, screen-space reflections. `Crementif/BotW-BetterVR@07abe22303 resources/BreathOfTheWild_Graphics/patch_DisableGraphicalFeatures.asm:12`.
- **Skip by geometry when effects share a shader:** a fingerprint of the draw's first vertex bytes identifies one
  object (a letterbox bar, a full-screen overlay quad, a water reflection). `CarlKenner/dolphin@b457afd609 Source/Core/Core/HideObjectEngine.cpp`.

## Screen-space effects in stereo **[source]**
- **Reflections** take the eye shift without the convergence term; **planar reflection passes** (identified by their
  render-target size) were shifted the wrong way; a vertex shader that also outputs its clip position as a texture
  coordinate must shift that copy too ("position is right, texture is misaligned"). Our vertex epilogue only edited the
  position: any extra clip-space interpolant goes stale. `bo3b/3Dmigoto@b52b130412 TestShaders/GameExamples/JC3/0ab15e610fa5f5b1-ps_replace.txt:114`,
  `TestShaders/GameExamples/SR3/eca3e308dd737cb6-vs_replace.txt:47`.
- **Suppress at the draw rather than through a game setting when the setting changes resource lifetimes:** skipping the
  draw leaves the game's resources alive (our depth-of-field crash came from a setting). Where settings are safe, they
  are simpler (above). `bo3b/3Dmigoto@b52b130412 Dependencies/d3dx.ini:1129` (the skip command).
- Effects sharing a shader with the UI (a sun flare) cannot be removed by shader hash alone: tell them apart by bound
  texture or draw parameters ([hud-ui](hud-ui.md)). `bo3b/3Dmigoto@b52b130412 TestShaders/GameExamples/Ghosts/GameNotes.txt:8`.

## TAA
- Preferred off in VR (smearing, jitter visible as tiny per-frame projection changes).
- With native stereo the game's TAA runs per eye and stays correct; with alternate-eye rendering its history mixes the
  two eyes and ghosts.

- To keep TAA with sequential stereo, give each eye its own history ([stereo](stereo.md)). **[source]**

## Verify
- Turn the camera at a fixed rate with the effect on and off; compare edge sharpness of the same frame position.
- Run through a cut-scene start and a menu after any change to effect parameters: that is where freed-resource crashes
  show.

## Finding an unwanted screen overlay by hiding draws **[ours]**
- **Symptom:** a flat, semi-transparent shape (lens-flare ghosts, dirt on the lens) that does not sit in the world.
  These are usually small screen-aligned quads (6 indices) drawn late, each with its own pixel shader.
- **Method:** log every pixel shader used by a 6-index draw (once each, and again at 200 and 2000 sightings so
  continuous ones stand out), hide a candidate list through a config file the mod re-reads about three times a second,
  and bisect it live with the user saying "still there / gone". No restart per try.
- **Pitfalls:** the HUD is made of the same quads, so a list that clears the glare may also remove HUD pieces; and a
  shader list found on one level does not cover another level's effects. A known list from the mod's author may not match
  your build.
- **Dead end:** looking for a vignette or colour fringing: the screenshot showed none. The "lens" look was the
  flare/dirt quads.

## From other projects **[source]**
- **Remove a draw by its pipeline state in a recorded command list:** for flagged games, a render step that writes only
  its own target gets a fog-coloured clear and its depth-less indexed draws are removed, which deletes a screen-aligned
  sky that would not follow the head. An alternative to hash lists in a layer that records command buffers.
  `hrydgard/ppsspp@b00192d54b Common/VR/PPSSPPVR.cpp:470`.
