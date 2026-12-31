# Packaging and release

> A mod that installs cleanly, undoes itself, survives a moved drive and never damages the player's files.

## Installing **[ours]**
- **Point at the player's own install** instead of copying it. Check the base version first: a binary built for one
  version of the game or port needs that version's other files.
- **Swap files, keep the originals** (`file.original`) and write a marker file with what was installed: installed and
  original hashes, version, mods that were there before.
- **Restore exactly what you changed:** individual settings keys, not whole files; your own mods, not the player's.
- **Unique backup names per tool:** an old backup with a generic name, written by an earlier script, got restored over
  newer settings.
- **Removable drives change letters.** Store paths, but retry them on other drive letters (the launcher's own drive
  first) when they do not exist.
- **Saves:** let the player choose the save folder; a second copy of the game has its own, usually empty, saves.

### Beside the player's install, without touching it **[ours]**
- **Mechanism:** if the port's launcher honours a variable naming the game executable, ship the VR executable and its DLLs
  in a folder of their own and a starter that sets that variable (and the VR switches) before starting the player's own
  launcher. Removing VR = deleting the folder and the starter. Check that the launcher's frozen scripts and your exe agree
  (diff the launcher's run script between the versions involved).
- **Force what breaks VR in the exe:** the launcher passes the player's saved settings. Temporal upscalers, frame
  generation and reduced-resolution modes accumulate frames that now come from other head poses (or eyes): switch them off
  first thing in the executable, before anything reads them; a native-resolution patch can stay.
- **Shader cache:** VR shaders differ: a cache folder of their own keeps the player's flat cache valid.

## Configuration files **[ours]**
- Write JSON as UTF-8 **without** a byte-order mark if the consumer cannot read one (a launcher refused to start).
- Read with an explicit encoding: a read in the system code page followed by a UTF-8 write grew a settings file at every
  launch until it reached gigabytes.

## Launcher UI **[ours]**
- Everything needed to launch on one screen without scrolling; rare settings in an "Advanced" dialog; tooltips;
  "Defaults" and "Restore original" buttons; a logging level switch.
- .NET Framework 4.8 is part of Windows 10 and 11: a 4.8 WinForms launcher needs no runtime install and is tens of KB
  (a self-contained modern .NET single-file build was over 200 MB).
- Test layouts at small screen sizes and high DPI; render the window off-screen to an image to check it without a GUI.

### One settings app for several ports **[ours]**

- Keep the launch profile (simulator or active runtime) separate from the aim source (head or hand). Set
  the simulator runtime only in the child process. A command launcher can have different defaults from the
  GUI. Test the arguments the GUI passes to the actual launch script.
- Store settings per installation. Gate controls by what the installed script supports. When a stereo mode
  changes, update the FPS cap only if it still matches the old preset. Keep a custom cap. When splitting a
  rendering option into two, migrate old settings by their rendering behaviour, even if the label changed.
- **Pitfall and test.** An older launcher can erase new keys on save. Preserve unknown keys or use the newer
  launcher. Round-trip old profiles, switch games and hands, reopen and verify the resulting command in a
  temporary profile. Smoke-test the extracted package away from the build tree.

### Package a port that builds the game locally **[ours]**

- Pin and verify the upstream tool archive. Select the build tools, SDK, notices and mod files from an explicit
  list. Recursively archiving a working installation can include generated game code, shader caches and saves.
  Keep generated files outside the release inputs. Hard-linked imports share the original file's contents,
  so treat them as read-only.
- **Verify.** Check the archive listing, try first launch with a separate profile, then compare an upgrade
  against the previous manifest. Flag unexpected changes before overwriting local files. The first build can
  be long. Give it a separate progress log so a build failure is distinguishable from XR startup failure.

## Coexisting with other mods
- Proxy DLLs collide (two mods both named `dxgi.dll`): load the other one under another name and forward calls.

## Release hygiene **[ours]**
- Dev hooks behind an environment variable; tracers using debug registers or exception handlers removed.
- Scrub before every push: IP addresses, user names, local paths, work e-mail addresses, logs, captures.
- Commit with a no-reply identity; respect the base project's licence (a GPL port means a GPL mod).
- A release is the code and a zip: check the asset's digest against the local file after upload.

## From other projects **[source]**
- **Per-game settings keyed by the game's ID**, shipped as a defaults file, with a user file loaded after it that
  overrides it; deleting the user file restores the defaults. VR settings in their own files, loaded only in VR.
  `hrydgard/ppsspp@b00192d54b Core/Compatibility.cpp:65`, `amwatson/CitraVR@f71bf657d5 src/android/app/src/main/jni/config.cpp:177`.
- A saturation boost by default for headset displays (1.5x). `hrydgard/ppsspp@b00192d54b Core/Config.cpp:1939`.
- **Profiles keyed by the executable's name,** in a per-user folder; or next to the game after a write test (create
  and delete a file), falling back to the per-user folder. `praydog/UEVR@4ee5c6b616 src/Framework.cpp:974`, `praydog/REFramework@22c713cef9 src/REFramework.cpp:1454`.
- **Stop the game's own VR support from grabbing the runtime:** patch the loader names it looks for, pass its "no HMD"
  switch, or remove its VR plugins (keeping backups). `praydog/UEVR@4ee5c6b616 vr-plugin-nullifier/Main.cpp:1`, `Raicuparta/uuvr@de8e9218f8 Uuvr.Patcher/UuvrPatcher.cs:173`.
- **Version gate every patch** on the executable's hash, and clean up files left by older releases of the mod.
  `Crementif/BotW-BetterVR@07abe22303 src/cemu/host_module.cpp:115`.
- **An extension surface:** callbacks before and after the engine tick, UI draw and view computation for plugins or
  per-game scripts, so per-game fixes do not need a new build. `praydog/UEVR@4ee5c6b616 include/uevr/API.h:241`.
- **Hashes that survive patches and resolutions:** hash only a shader's code and signature sections (not debug names
  or compiler metadata), and replace texture dimensions equal to the screen size (or simple multiples) by constants,
  so lists keyed by hash keep working after a game patch or at another resolution. `bo3b/3Dmigoto@b52b130412 DirectX11/HackerDevice.cpp:2470`,
  `DirectX11/ResourceHash.cpp:404`.
- **Coexisting with other wrappers:** chain-load another wrapper under another name; redirect library loads back to the
  game folder ("games and nvidia both break the loading chain by going directly to System32"); offer a hook mode for
  games that reject wrapped objects; a loader that targets one executable leaves launchers alone; keep the user's own
  settings in a separate file from the shipped defaults; ship an uninstall script. `bo3b/3Dmigoto@b52b130412 DirectX11/D3D11Wrapper.cpp:446`.
