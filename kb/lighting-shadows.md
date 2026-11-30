# Lighting and shadows

> If the camera is changed after the game built its lighting, the lighting still belongs to the old camera: the sun,
> shadows and reflections move with the head.

## Prefer changing the camera upstream **[ours]**
Changing the camera at its producer ([camera](camera.md)) lets the game build its lighting from the head-moved camera:
nothing to fix. Everything below is only needed when the camera is changed downstream (for example in clip space).

## Fixing lighting constants after the fact **[ours]**
- **Find them:** dump all constant buffers at two camera poses and look for (a) view-space unit vectors that map to the
  same world direction at both poses (the sun, sky up), and (b) 4x4 matrices with `R_old^T * M = constant` (view space to
  camera-relative world, used by light and shadow passes to rebuild positions).
- **Fix:** with `Q = R_new * R_old^T` and the camera move expressed in the old view axes: directions `d' = Q d`,
  matrices `M' = Q M`, translations shifted by the move. The same correction appears in a community VR layer as
  per-eye scene constants for shadows.
- **Pitfalls:** several buffers carry these values at different offsets; patching only some leaves inconsistent light.
  Shadow-map passes use cameras with the same constant layout as the main one: exclude them by render-target size.
  Patching memory the GPU reads (write-combined) is slow: patch a copy.

## Audit every camera-dependent constant **[source]**
- **Procedure:** hook the engine's single constant-upload function; an upload is camera-dependent if its caller is on a
  list of known sites, or if its content matches the camera's projection or inverse matrices within about 1 %. A
  discovery build logs each match once per caller, kind and row. Then rebuild each such constant per eye.
  `Crementif/BotW-BetterVR@07abe22303 resources/BreathOfTheWild_BetterVR/src/updateRegisterUniforms.cpp:3`.
- **What one mod had to rebuild per eye:** sky and cloud projection (the eyes' average), particles, shadow view-to-UV
  matrices, environment inverse-view rows, the water reflection plane, point, capsule and spot lights, volumes. Every
  one missed shows as an effect misplaced in one eye. `Crementif/BotW-BetterVR@07abe22303 resources/BreathOfTheWild_BetterVR/src/updateLightUniforms.cpp:49`.
- **Draw shadow cascades and environment cube faces once** (mono, from the centre camera). `Crementif/BotW-BetterVR@07abe22303 resources/BreathOfTheWild_BetterVR/patch_RND_StereoReplay.asm:242`.
- Force dynamic shadows on in VR (an engine injector does). `praydog/REFramework@22c713cef9 src/mods/VR.cpp:1807`. In Unity, the stereo view
  matrix API "messes up the shadows" in some games. `Raicuparta/uuvr@de8e9218f8 Uuvr/VrCamera/VrCamera.cs:46`.

## Positions rebuilt from depth in screen space **[source]**
- Deferred lights, shadow lookups, screen-space reflections, ambient occlusion, volumetrics and decals rebuild a
  world position from depth and screen position with an inverse view-projection. If that inverse is the centre (mono)
  camera's while the pixel was drawn for one eye, every one of them lands offset in each eye. The fix in a clip-space
  stereo layer: unproject, re-project to clip space, remove the eye shift, unproject again; finding every reconstructing
  shader is the real work (often dozens). `bo3b/3Dmigoto@b52b130412 TestShaders/GameExamples/MirrorsEdge/cdc7497832359d0d-cs_replace.txt:265`.
- The rule behind it, and behind our own lighting fix: **every consumer of camera data must see the per-eye camera**:
  vertex positions, extra clip-space interpolants, pixel and compute reconstruction, reflections, CPU culling,
  scissor rectangles, readbacks.

## Per-eye lighting
With native stereo, view-dependent terms (specular, reflections) computed once for the centre camera are slightly wrong
for each eye. Usually invisible; not addressed by us.
