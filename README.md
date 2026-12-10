# Deus Ex VR - seated prototype

A native stereo VR renderer for the original Deus Ex Steam GOTY edition. This alpha provides head tracking, physical leaning, PSVR2 Sense controls, separate controller aiming, a readable head-relative HUD and a right-stick control selector.

This is a playable experimental conversion, not a completed campaign validation. The tested headset is PSVR2 with its PC adapter and SteamVR on Windows 11. Other headsets/controllers, game editions, engine patches and large gameplay mods have not been validated.

This is entirerly vibe coded, so feel free to warn em about any weirdness or change it as nessecary for your own setup.

## Install the precompiled player package

Players do not need Visual Studio, Git or a compiler.

1. Install and run your own original Deus Ex Steam GOTY game at least once. This alpha checks the core game files against the tested build.
2. Extract the entire **DeusExVR-0.1.0-alpha-player.zip** into a normal writable folder, such as Documents. Do not extract it into the original game installation or a protected Program Files folder.
3. Double-click **Install.cmd**. It looks for the game in Steam libraries and asks for its folder if needed. The default destination is a new `DeusExVR` folder beside the installer. For another destination, use:

   ```powershell
   .\Install-DeusExVR.ps1 -GamePath 'D:\SteamLibrary\steamapps\common\Deus Ex' -Destination 'D:\Games\DeusExVR'
   ```

4. Start SteamVR and confirm the headset and controllers are tracking. On laptops that require a discrete-GPU/MUX mode for VR, select it yourself before starting; this mod does not change GPU or power settings.
5. Sit facing forward, then double-click **Launch Deus Ex VR.cmd** in the installed `DeusExVR` folder. Recenter with either Create/Options button or Home. Start a new game or use Load Game from the normal menu.

The installer copies your own game files into a separate VR folder. It does not modify the original game or import personal saves automatically. Running the original game through Steam still starts the normal game. Keep enough disk space for another game copy.

## Sense controls

| Control | Action |
| --- | --- |
| Left stick | Head-relative walking |
| Left stick click | Jump |
| Right X | Cycle forward through belt items, including keys/tools |
| Right Circle | Toggle crouch |
| Right stick click | Open control selector / confirm highlighted action |
| Right stick, selector open | Up/down browse; left/right page |
| R2, selector open | Confirm |
| Left Triangle / Square | Escape or cancel selector / inventory |
| L2 / R2 | Use / fire |
| Press either grip | Select that controller as the active pointer |
| Either Create/Options | Recenter |
| Physical sideways lean or tilt | Native lean when the game permits it |

A grip press selects a pointer without requiring a hold. Choose **Use mouse aiming** in the selector to leave controller pointing without snapping the view. The selector includes augmentation slots and other actions; it does not pause the game. The desktop window mirrors the left eye.

The full command list, customization files and SteamVR binding instructions are in **COMMANDS.md** in the player package, or [docs/commands.md](docs/commands.md) in the source.

## Saves, updates and removal

With the game closed, copy the **contents** of your existing save folder into the installed `DeusExVR/Save` folder. Normal saves are commonly in `%USERPROFILE%\Documents\Deus Ex\Save` or the original game's `Save` folder. Keep original saves and avoid overwriting different VR save slots with the same names. Imported saves then appear in the VR Load Game menu; not every campaign save or mod combination has been tested.

To update, extract the new package separately and run its installer with the same original game and VR destination. It preserves VR saves, `DeusExVR.ini`, `VRUser.ini` and `DeusExVR-controls.ini`. Shipped SteamVR default bindings are updated; keep custom physical bindings in SteamVR's binding editor. Keep your old package if you want to return to it.

To uninstall, back up the VR `Save` folder and remove only the separate VR installation and extracted package. The original installation is independent.

## Comfort and limitations

Defaults retain the tested 2400x2400 eye targets, 126% HUD, two-metre panel distance, point UI filtering and original inventory layout. F2 and F3-F12 retain the native goals/augmentation functions. Visual tuning is available through explicit console commands and INI editing, with no tuning F-key bindings.

Paletted texture colors now retain the original red/green/blue order, including character skin. Very distant surfaces can still shimmer. A possible controller-pointer offset has been reported; whether recentering removes it still needs a headset check. Physical leaning follows the game's movement/collision rules; tilting or leaning too far can exceed the useful seated tracking area. Recenter from a comfortable neutral position. Stop if the image is uncomfortable. Performance and comfort still need confirmation on other systems.

The rendered weapon is the original game model rather than fully tracked hands. Controller interactions, all weapon types, campaign transitions, unusual save states and other mods need broader testing. The save-load transition crash found during testing has been fixed and covered by repeated monitored loads. The new selector, tap-to-select pointer and lean behavior have desktop coverage and have been tried on the tested PSVR2 setup; broader headset comfort and alignment still need validation. If controls appear stale after an update, check for an older SteamVR custom binding.

## Source, build and release preparation

The original project code is licensed under [MIT](LICENSE). Dependency licenses are included in `THIRD-PARTY-NOTICES.txt`; they do not grant rights to Deus Ex game assets. No game content or saves are distributed.

Developers: see [docs/building.md](docs/building.md). Fetch pinned dependencies with `setup.ps1` and `setup-game.ps1`, then build using `build-game.ps1`. `package-release.ps1` creates separate player and source ZIPs. `test-clean-install.ps1` verifies a fresh installation. Uploads to GitHub and ModDB are performed manually by the project owner.
