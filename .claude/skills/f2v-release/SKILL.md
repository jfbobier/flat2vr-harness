---
name: f2v-release
description: Prepare and publish a release of a VR mod or of this repository: scrub private data, check licences and versions, build the package, push and publish only after the user's go. Use before any git push, GitHub release or shared zip.
---

# Release

1. **Scrub check** (on what will be pushed or zipped, not the whole disk):
   ```
   git grep -n -I -E '([0-9]{1,3}\.){3}[0-9]{1,3}|[A-Za-z]:\\Users\\|/home/[a-z]|@[a-z0-9-]+\.(com|org|net)' -- . ':!LICENSE'
   ```
   Then look for the user's own names, machine names, drive letters of their machines and work e-mail. Every hit is
   either removed or explained to the user (example IPs from the documentation range 192.0.2.x are fine).
2. **Never shipped:** host profiles, logs, captures, screenshots, game files, dumps, memory captures, the player's
   saves, credentials.
3. **Identity:** commit with the user's chosen public identity (a no-reply address), never a work address.
4. **Licences:** the mod follows its base project's licence; credit the projects whose ideas were used.
5. **The package** (`kb/packaging.md`): versioned, with a README, restore path, the base version it needs; dev hooks off
   by default.
6. **Ask before** pushing, tagging, creating the release or posting anywhere; then verify: the tag points at the commit,
   the asset's digest matches the local file.
