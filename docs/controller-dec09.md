# Sense controller revision — December 9, 2026

The user confirmed sharp menus, improved world clarity, comfortable head-relative walking, Escape/inventory, the old two-stick recenter, and right-grip menu pointing. Live input recorded Circle followed by X, then successful crowbar/combat-knife selections. The user identified the remaining cycling problem: the old weapon-only implementation excluded the keyring.

## Current controls

| Control | Action |
| --- | --- |
| Left stick | Head-relative walking |
| Left stick click, held | Crouch |
| Right stick click | Jump |
| Left Create or right Options | Recenter independently |
| Left Triangle / Square | Escape / inventory |
| Right X / Circle | Native next / previous belt item, including keyring and tools |
| L2 / R2 | Use / fire |
| Either grip, held | Point with that controller in menus or gameplay |

The most recently pressed grip chooses the pointing hand. Releasing it falls back to the other held grip. Menu pointing updates the native root-window cursor; R2 clicks, and L2 also clicks when using the left pointer. Gameplay pointing directs the native pawn aim toward the tracked hand ray's world intersection, keeping the view orientation captured at grip activation. Head tracking continues. Releasing the grip now keeps the last native aim and leaves the view steady. The separate view base persists; subsequent native mouse/body turns change both aim and view by the same delta. Another grip changes aim without re-capturing the native aim direction as the camera base. The separate view state resets when the viewport pawn changes. Weapon and interaction behavior still uses the game's native systems; there is no independently tracked hand model yet.

Walking converts headset heading through the fixed view base into the pawn's current movement axes. Thus controller-directed pawn aim does not redirect walking. Invalid tracking or lost VR input focus ends pointing and releases injected controls. No operating-system mouse or keyboard events are generated.

Belt cycling calls the verified no-argument `NextBeltItem` / `PrevBeltItem` functions. This preserves the stock belt ordering, keyring, tools, input restrictions and pending equip behavior. Internal SteamVR action names retain `next_weapon` / `previous_weapon` for continuity; their displayed labels say belt item. Native equip animations can delay the visible selection.

## Verification

- `logs/two-hand-world-pointer/result.json`: fourteen synthetic stages passed through the actual game. Fire hold/release, inventory/Escape, pistol/crowbar/keyring selection, independent recenter actions, crouch hold/release, jump, redirected aim with a fixed view, and restoration on grip release passed. Jump produced positive vertical velocity; active pointer aim yaw differed while camera heading remained unchanged.
- `logs/controller-aim-walking/result.json`: actual pawn forward movement at neutral head yaw moved +6.981 X, and at 90 degrees moved +6.736 Y. With the controller aiming aside and the headset neutral, movement stayed +7.093 X with zero Y. Normal walking did not change aim.
- `logs/controller-update-aim-regression/result.json`: all eight head-pose cases passed over 1,541 stereo desktop frames, with clean shutdown, no headset submissions, and stable native aim/interaction checks.
- Build-time OpenVR packing/ABI, tracking math, and aim/HUD math tests passed. Binding component names, types and handedness were checked against the installed Sony PSVR2 driver profile, rather than SteamVR's separate VRLink emulation profile.

New physical Create/Options delivery, left-grip pointing, gameplay pointing accuracy, trigger use while pointing, and comfort remain to be checked in the headset. Synthetic tests cannot establish those results. Both interactive profiles were restored with synthetic scenarios disabled and no time limit. The game was left closed; the original Steam executable hash is unchanged.

The last live session started at the known sharp 2400×2400 preset but ended at 960×960 after resolution hotkey changes. The native VR profile was restored to 2400×2400, retaining HUD 126%, point filtering, 200 cm distance and 100% UI brightness.

## Settled visual settings

At the user's request, the normal game no longer binds F2�F11 to visual tuning. Preparation restores those injected bindings from the original User.ini: F2 opens goals and F3�F11 activate augmentations, with F12 unchanged. The approved comfort baseline above is retained. The desktop diagnostic profile keeps its explicit simulated-head keys; the independent calibration chart also keeps its controls. Both are separate from the normal headset profile.

## Grip-release follow-up

The prior grip release restored the pre-grip ViewRotation, which caused the reported snap-back. The new implementation preserves native aim and a separate view base after release. Mouse/body turns apply their angular delta to that base; another grip reuses it. View state is associated with the current viewport pawn and resets when that pawn changes.

`logs/retained-controller-aim/result.json` passed eighteen actual-game stages: aim yaw stayed 4564 before/after release with the view facing forward; a simulated ten-degree body/mouse turn moved the view ten degrees while preserving the aim offset; a second grip changed aim to -750 and release kept it there without moving the view. The synthetic button timeline now uses real elapsed time so native equip animations have enough time at high render rates. `logs/retained-aim-walking` and `logs/retained-aim-stereo-regression` passed the actual-pawn movement and eight-pose stereo regressions. Physical comfort of the changed release behavior remains to be checked.

Original normal-game saves were found in Documents/Deus Ex/Save (193 slots, approximately 2 GB). They were inspected without modification and have not been imported. VR uses the isolated build/game-test/Save path. The existing Launch Deus Ex VR.cmd starts this prototype; normal Steam launch uses the original game.

## Save import

The user subsequently requested save import. All 193 original slots (1,023 files, 2,120,843,957 bytes) were copied into build/game-test/Save. SHA-256 hashes of every source and destination file matched. No original saves were modified and no conflicting destination saves were overwritten. The local verification manifest is logs/save-import-dec09/result.json. In-game loading of the imported saves has not yet been tested.

## Release controls and load-transition fix

The latest requested mapping is X for forward belt cycling, Circle for toggle crouch, left stick click for jump, right stick click for a paginated control selector, and grip presses to select an active controller without holding. The selector provides augmentation slots and other native commands, plus Use mouse aiming / VRPOINTEROFF. Controller bindings can be edited in SteamVR; native keys use the game's controls menu; selector commands and lean thresholds use DeusExVR-controls.ini.

An actual save-loading crash was reproduced with the early Liberty Island Save0002 while pointing. The captured exception returned through the controller input hook while native LoadMap was garbage-collecting the old level. GIsSlowTask alone did not guard that path. The fix matches the live engine's LoadMap vtable function to its supported exported identity, suspends mod input before entering it, clears stale level/camera/UI state, and resumes only when a valid new-world frame arrives. The engine slot was 43 on this supported build. Two monitored loads each of Save0002, Save0003 and Save0193 then passed without exceptions, with source save hashes unchanged.

A possible pointer alignment offset was reported. Whether recentering removes it remains unverified; no unmeasured aiming correction was added.
