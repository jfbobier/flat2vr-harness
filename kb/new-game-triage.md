# New game triage

> Answer these before writing VR code. Each answer points to a page; together they give the plan and its risks.

## 1. Entry point ([approach](00-approach.md))
- [ ] Engine and graphics API (D3D11, D3D12, Vulkan, OpenGL; console game in an emulator or a native port)?
- [ ] Is there an engine-wide injector for it already? A VR mod for a sibling game or port to reuse?
- [ ] Does the engine keep a dormant stereo path (a debug stereo mode, a console VR release, built-in XR)? Try it first.
- [ ] Can you patch game code (no anti-tamper, a stable executable version), load a proxy DLL, recompile shaders?
- [ ] Community patches: frame-rate unlock, resolution, FOV, disabling effects, skipping intros?

## 2. The test loop ([testing](01-testing-without-a-headset.md))
- [ ] Runs windowed or borderless; starts from a script; a save that reaches gameplay quickly.
- [ ] An OpenXR simulator selected per process; `f2v doctor` passes.
- [ ] Scripted input that works without focus (a pad file in your input layer, or the game's own input files).
- [ ] Dev hooks planned: pass log, skip list, buffer dumps, behind one environment variable.

## 3. Camera ([camera](camera.md), [fov-culling](fov-culling.md))
- [ ] First or third person? Camera modes (walk, aim, vehicle, flight, cut-scenes)? Does the game ever roll the camera?
- [ ] Where is the camera: engine object, constant buffer, game memory? Where is it copied into the render camera?
- [ ] Game FOV per mode, and does CPU culling follow a projection you can change?
- [ ] Other culling: GPU occlusion (hierarchical Z), gameplay visibility queries, LOD by distance to the camera.

## 4. Stereo ([stereo](stereo.md))
- [ ] Can the renderer draw both eyes in one pass (multiview), render twice without advancing the world, or only
      alternate frames? Frame rate available? What keeps per-frame history (TAA, motion vectors, eye adaptation)?
- [ ] For TV stereo, where are the active eye rectangles before desktop scaling? Do they include padding?
- [ ] Can you match a displayed image to the simulation step, eye and pose that produced it?
- [ ] World scale: game units per metre (needed for stereo and head translation).

## 5. Screen-space and camera-tied effects ([post](post.md), [lighting-shadows](lighting-shadows.md))
- [ ] Motion blur, depth of field, TAA, vignette, grain, chromatic aberration, lens flares, god rays, rain on the
      lens: settings or console variables (re-apply them every frame)? Which pass?
- [ ] Lighting or shadows built from the camera on the CPU? Where is the single constant-upload function to audit?

## 6. HUD and states ([hud-ui](hud-ui.md), [cutscenes-menus](cutscenes-menus.md))
- [ ] HUD drawn into its own canvas or target (capture it as a layer)? Which shaders? World markers and a reticle?
      A world-to-screen function? An engine world-space UI mode?
- [ ] How to tell gameplay from menus, cut-scenes and movies (a counter, the camera, a game flag)?

## 7. Performance ([performance](performance.md))
- [ ] Frame rate and render resolution in flat; headroom for two eyes and a wider FOV?

## 8. Input and comfort ([input](input.md), [comfort](comfort.md))
- [ ] Gamepad only, or motion controls wanted? A free button chord for recentre?
- [ ] Does the port actually expose tracked poses? Can you steer the weapon and correct the render camera
      independently? [Test it with the hand held still](01-testing-without-a-headset.md#testing-independent-aim-ours).
- [ ] Camera behaviours that will hurt in VR: forced camera moves, shakes, zooms, scripted turns.

## 9. Shipping ([packaging](packaging.md), [stability](stability.md))
- [ ] Which game version(s)? Other mods players use with it (proxy DLL clashes)? Does the game ship its own VR
      plugin that will grab the runtime?
- [ ] Basic log content: versions, settings, runtime, headset FOV, state changes, freezes, exit summary.
