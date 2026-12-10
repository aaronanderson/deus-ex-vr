# Building and testing

Players should use the precompiled player ZIP and installer. Building is for developers.

Requirements: Windows, Git, Visual Studio C++ desktop build tools with x86/x64 tools and Windows SDK, a supported Deus Ex Steam GOTY installation, and SteamVR for headset runs.

```powershell
.\setup.ps1
.\setup-game.ps1
.\build-game.ps1
.\prepare-game.ps1 -GamePath 'D:\SteamLibrary\steamapps\common\Deus Ex'
```

The build also tests palette conversion (primary colors, a warm skin-like color and masked index-zero transparency) and asserts the native SDK FColor layout. Dependencies are fetched at pinned revisions. `external/`, `research/`, `build/`, `logs/`, `dist/`, saved games and local machine records are excluded from Git. Upstream SDK headers, import libraries, proprietary game assets and personal saves are not included in the public source archive. The engine bridge uses the SDK-bearing Echelon renderer checkout; source and runtime dependency notices are in `THIRD-PARTY-NOTICES.txt`.

Desktop tests do not initialize SteamVR or submit headset frames:

```powershell
.\test-desktop-buttons.ps1
.\test-desktop-lean.ps1
.\test-desktop-movement.ps1
.\test-desktop-aim.ps1 -Seconds 25
.\build-diagnostics.ps1
.\test-save-loading.ps1 -Slots 2,3,193
```

The save-loading test requires those locally owned save slots to have been imported first; pass different slot numbers for your saves. It runs a diagnostic monitor to catch faults without leaving a Windows memory-error dialog, and verifies that save files remain unchanged. Crash dumps stay local and are excluded from releases.

They create explicit synthetic fixtures in the isolated game session, without saving them. They can open a desktop game window. After testing, run `prepare-game.ps1 -DesktopSimulation` and `prepare-game.ps1` to restore untimed interactive profiles. Never package `build/game-test`.

```powershell
.\package-release.ps1 -Version '0.1.0-alpha'
.\test-clean-install.ps1 -Version '0.1.0-alpha'
```

The packager uses a file allowlist, produces separate player and source ZIPs, includes licenses, generates a payload hash manifest and external ZIP checksums, and rejects game/save formats from the player archive. The clean-install test extracts the player ZIP into a new folder, runs the shipped installer with Windows PowerShell, tests rejection paths, starts the installed binary in bounded desktop mode, checks the new controls, tests update preservation, and verifies original-game hashes. It does not establish compatibility with another PC or headset.

Source upload: extract the source ZIP into a clean directory, create a repository with GitHub Desktop or Git, review files and commit, then publish it yourself. Create a GitHub pre-release with the player ZIP as a release asset. ModDB should receive that same player ZIP and version. This project does not upload automatically.
