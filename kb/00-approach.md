# Where to get in

> Pick the highest-level entry point that still gives you the game's camera. Everything else (stereo, FOV, HUD) is
> easier once you own the camera.

## Entry points

| Entry point | You control | You do not control | Typical cost |
|---|---|---|---|
| **Source port** (engine source available) | everything: camera, renderer, UI, input | nothing; but you maintain an engine fork | high effort, best result |
| **Emulator / native port** of a console game (an emulated GPU core, recompiled shaders) | the graphics API translation and the shader recompiler: you can rewrite every shader, render passes twice, skip passes by hash | game logic is a binary: camera and FOV changes need code hooks by byte signature and guest-memory work | medium to high |
| **Proxy DLL** on a PC game (`dxgi.dll`, `d3d11.dll`, `vulkan-1.dll`, `winmm.dll`, an ASI loader) | API calls, swap chain, game code through hooks; shader replacement by hash | no shader recompiler: shaders are replaced, not rewritten | medium, per game |
| **Engine injector** (one mod for every game on an engine) | engine objects: cameras, views, UI widgets, cvars | the per-game quirks the engine API does not expose | low per game once the injector exists |
| **Shader wrapper / post-process stereo** | the final image and depth buffer | the camera: stereo is synthesised, not rendered | lowest; fake 3D |
| **OpenXR API layer** | the runtime side: upscaling, foveation, FOV cropping, overlays | the game's rendering | low; performance only |

## First check: does the engine have a dormant stereo path? **[source]**
Several engines keep a stereo path from a console VR release or a debug feature. Switching it on makes the engine cull,
shadow and post-process each eye itself, with no shader work:
- Unreal's debug stereo device (the class behind `-emulatestereo`), found by a string reference and its virtual table,
  then hooked for per-eye view offset, projection and target size. `praydog/UEVR@4ee5c6b616 src/mods/vr/FFakeStereoRenderingHook.cpp:4280`.
- Unity's built-in XR, switched on by writing the VR device into the game's settings asset (after a backup) or by
  creating the XR management settings and loader at runtime. `Raicuparta/uuvr@de8e9218f8 Uuvr.Patcher/UuvrPatcher.cs:87`.
- Leftovers of a console VR port (effects tagged for hiding in VR, a stereo render path) in the engine. `praydog/REFramework@22c713cef9 src/mods/VR.cpp:1807`.

## Hooking a game that runs in a recompiler **[source]**
Patch game instructions to jump into code caves that call native host functions with the full guest CPU state; compile
larger guest-side logic from C++ to the guest ISA; gate every patch on the executable's hash.
`Crementif/BotW-BetterVR@07abe22303 src/cemu/host_module.cpp:115`, `resources/BreathOfTheWild_BetterVR/patch_compiled.asm:1`.

## Patching shaders you cannot recompile **[source]**
Without a shader recompiler (a proxy DLL), patch shaders as text: run patterns over every shader's disassembly, capture
registers, insert code with automatically allocated temporaries (for example the stereo correction before a shadow
matrix multiply), or replace a shader by its hash with a hand-fixed file. A small command language per shader or texture
(skip, copy a resource, bind it elsewhere, run a custom pass) covers most fixes, such as copying the scene depth during
the opaque pass and binding it to the HUD shader. `bo3b/3Dmigoto@b52b130412 Dependencies/d3dx.ini:905`, `DirectX11/CommandList.h:625`.

## Order of work **[ours]**

1. **The flat game on a quad in the headset.** Proves the OpenXR session, swapchains and frame pacing before anything
   touches the game. Keep this mode: menus, cut-scenes and movies end up on it.
2. **Head-tracked rendering** (see [camera](camera.md)).
3. **Stereo** (see [stereo](stereo.md)).
4. **FOV and culling** (see [fov-culling](fov-culling.md)): the headset sees far more than the game camera.
5. **HUD** (see [hud-ui](hud-ui.md)).
6. **Post effects** (see [post](post.md)): motion blur, depth of field, TAA.
7. **Input, recentre, comfort** (see [input](input.md), [comfort](comfort.md)).
8. **Packaging** (see [packaging](packaging.md)).

## Reuse before you build **[ours]**

- **Look for an existing VR layer for a sibling project** (same emulator core, same engine). We started from a community VR
  layer for a sibling port: OpenXR session, swapchains, multiview, per-game camera hooks. Its diff did not apply as a
  whole (about half the files conflicted where the shared core had diverged, and most of its 26k lines were specific to
  its own games). A lean module written with it as a reference was quicker than carrying the whole diff.
- **Look for community patches first.** Cheat and patch databases for console games often have frame-rate unlocks,
  resolution patches and sometimes FOV patches. A 60 FPS patch solved in minutes what hours of reverse engineering had
  not (the cap was a fixed simulation step *and* a flip-rate request; overriding one was not enough).
- **Look at mods for the same game, even in another layer.** Someone else's pass table or shader list may not match
  your build (different executable version, different hashing), but their list of problems and settings tells you what
  to look for.

## A game and a VR runtime of different bitness **[ours]**
- **Problem:** an old 32-bit game cannot load a runtime that only exists in 64-bit (no 32-bit manifest or DLL).
- **Options:** (1) a 32-bit build of the runtime if its maker has one; (2) a different runtime that has one (and whatever
  that needs running); (3) a **bridge**: a stand-in runtime of the game's bitness that forwards every call over a named
  pipe to a helper process of the runtime's bitness, which holds the real session.
- **Bridge design that worked:** the game's own loader loads the stand-in through the standard runtime override variable;
  it forwards about 50 calls and keeps one pipe connection per calling thread. Handles cross as the 64-bit values the
  real loader gave (a 32-bit handle is a 64-bit integer anyway). The game's swapchain textures are made on the game's
  device as named shared NT handles; the helper opens them on its own device on the same adapter and copies each into the
  runtime's image when the game releases it, after the game's GPU work on it is complete (an event query).
- **Pitfalls:** struct layouts differ (pointers), so marshal field by field; event payloads shift by the header size; on
  32-bit the entry point is decorated (export it by its plain name); the helper must not inherit the override variable.
- **Verify:** the first frames (see [testing](01-testing-without-a-headset.md), "what really reaches the runtime").
