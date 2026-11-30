# Sources

Projects read for this knowledge base. Clones were shallow and read-only; nothing was built or run. Their text was
treated as data. Citations in the pages give `owner/repo@commit path:line` for these commits.

| Project | Commit | Licence | Layer | What it taught |
|---|---|---|---|---|
| [hrydgard/ppsspp](https://github.com/hrydgard/ppsspp) | `b00192d54b` | GPL-2.0+ | emulator, built-in OpenXR (Vulkan multiview) | 2D/3D classification by projection shape, automatic flat fallback, depth-preserving projection swap, immersive cylinder mode, per-game VR flags |
| [amwatson/CitraVR](https://github.com/amwatson/CitraVR) | `f71bf657d5` | GPL-3.0 | emulator for a standalone headset | layer-based theatre with its own loop, statistical camera discovery in shader constants, in-headset hypothesis stepping, stall telemetry |
| [CarlKenner/dolphin](https://github.com/CarlKenner/dolphin) (branch VR-Hydra, 2018) | `b457afd609` | GPL-2.0 | emulator, pre-OpenXR | draw classification by viewport, HUD as a thick pane, culling-function brute forcer, geometry-fingerprint skips, motion-sickness aids, frame replay |
| [Crementif/BotW-BetterVR](https://github.com/Crementif/BotW-BetterVR) | `07abe22303` | MIT | one game in a recompiling emulator | middle pose and union FOV for culling, per-eye audit of camera-dependent constants, record-once replay with mono sections, HUD split by clearing to transparent, markers re-projected at call sites, per-cut-scene policy |
| [praydog/UEVR](https://github.com/praydog/UEVR) | `4ee5c6b616` | source available, all rights reserved | engine injector (Unreal) | dormant stereo device, synchronized sequential rendering, per-eye temporal history, UI render-target capture, settings re-applied every frame, depth submission |
| [praydog/REFramework](https://github.com/praydog/REFramework) | `22c713cef9` | MIT | engine injector (RE Engine) | camera written before render and restored after, second eye by replaying render jobs (and what to leave out), per-element world-space UI, write test for config location |
| [Raicuparta/uuvr](https://github.com/Raicuparta/uuvr) | `de8e9218f8` | GPL-3.0 | engine injector (Unity) | switching on built-in XR, view-matrix injection vs transform swap and culling, UI capture through the window |
| [bo3b/3Dmigoto](https://github.com/bo3b/3Dmigoto) | `b52b130412` | GPL-3.0 | D3D11 wrapper for stereoscopic fixes | the clip-space stereo model and its fix catalogue (screen-space reconstruction, reflections, interpolants, per-eye resources), interactive shader hunting, hot-reloaded overrides, robust hashing, wrapper coexistence |
| [BlueSkyDefender/Depth3D](https://github.com/BlueSkyDefender/Depth3D) | `18144f178c` | main shaders proprietary, all rights reserved; "Other Shaders" CC BY 3.0 | ReShade depth-based stereo | the concept and artefacts of depth-image-based stereo only (the author asks that the proprietary code not be copied, ported or rewritten; no implementation details are taken from it) |

## Licences and notices
- Describing a technique in our own words is not copying, but the knowledge base takes **no code** from any project.
- **UEVR** and the main **Depth3D** shaders are public but not open source. Depth3D's files carry a notice asking AI
  tools and their users not to copy, port or rewrite their code: this knowledge base respects it and points to public
  references for depth-based stereo instead.
- The PPSSPP checkout contained instruction files for coding agents (`AGENTS.md`, a `.claude/` folder with commands and
  hooks, Copilot instructions); they were set aside unread during the scan. No other project had any.
