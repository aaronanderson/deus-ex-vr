# Verification record — December 4, 2026

Hardware: HP OMEN 16-ae0xxx, Core i7-14650HX, RTX 4060 Laptop GPU, approximately 32 GB RAM, Windows 11 Home. PSVR2 uses its PC adapter and SteamVR. OMEN Discrete mode was user-confirmed. The headset remained connected during automated game tests.

## Checks completed

- 32-bit OpenVR probe: connected headset, valid pose, and RTX 4060 selected by SteamVR.
- Standalone test room: stereo submission and valid tracking passed. The user subsequently confirmed stable imagery and working head tracking while wearing the headset.
- Native game module: loaded through renderer configuration, validated engine exports against the live virtual table, traversed the world per eye, and submitted independent textures.
- Camera math: seated origin, physical translation, yaw recenter, pitch preservation, eye separation, vertical-gaze handling, OpenVR-to-Unreal direction mapping, and asymmetric projection boundaries passed.
- Visibility and texture QA: inspected training corridor and Liberty Island captures. Corrected view-space texture mapping, viewport/span size mismatch, and field of view for sky views.
- Map travel and shutdown: native tests loaded the intended maps and exited through normal engine teardown without renderer errors.
- Desktop UI: opened the game menu with Escape and inspected its visible labels and cursor. Mouse selection and all submenus have not been exhaustively tested.
- Recenter input: assigned Home to the game's `VRRECENTER` command and verified that a real keypress produced both `Recenter command received` and a subsequent `Seated origin recentered` log entry.

## Final regression runs

| Run | Duration | Rendered stereo world frames | Accepted stereo submissions | Result |
| --- | ---: | ---: | ---: | --- |
| Training | 30 seconds | 2,008 | 2,008 | Exit code 0; map loaded; clean engine exit |
| Liberty Island, including menu inspection | 45 seconds | 2,638 | 2,638 | Exit code 0; map loaded; clean engine exit |
| Training, queued Home-key recenter | 30 seconds | 2,009 | 2,009 | Recenter input applied; exit code 0; clean engine exit |

The durations are test limits, not exact active gameplay measurement windows. They include startup/map travel. Frame totals must not be interpreted as sustained headset refresh rates.

Logs, result JSONs, and separate eye captures are stored under `logs/final-training`, `logs/final-liberty`, and `logs/final-recenter-input`. The last run validates the final input-routing change; the preceding map runs cover the same rendering backend. Development runs are also retained under `logs` for comparison. Captures preserve the physical pitch/roll of the resting headset.

SteamVR's application timing summaries for the final runs were approximately:

| Map | CPU time | GPU time |
| --- | ---: | ---: |
| Training | 6.7 ms | 3.6 ms |
| Liberty Island | 13.1 ms | 6.0 ms |

Liberty Island's CPU time exceeds the approximately 11.1 ms budget for steady 90 Hz. A sustained performance pass remains necessary. No driver, system power, or GPU routing settings were changed to obtain these results.

## Still requires validation

The user has not yet worn the headset for the native game integration. Headset comfort, stereo scale, camera response, HUD readability, leaning near walls, firing accuracy, other weapons, movement, conversations, cutscenes, inventory, and a complete campaign remain unverified. The desktop-only aim checks below do not replace those checks.

## Aim/view separation — desktop checks

The headset-free regression (`logs/desktop-aim-rendering`) passed all eight simulated poses: neutral, right/left yaw, up/down pitch, roll, right lean, and forward lean. It rendered 885 stereo desktop frames in its bounded session, submitted **zero** frames to a headset, and exited cleanly. These results do not establish headset performance or comfort.

The actual pawn aim rotation and direction stayed fixed, and the traced hit remained on the same crate. The game's own `FrobTarget` stayed on that crate in all eight cases. A pistol remained equipped, the actor-render path processed its mesh, and the reticle moved opposite head yaw as expected. No renderer-induced change to the pawn's view or body rotation was detected.

Saved neutral and right-looking captures show the pistol and trace-centred reticle moving left in the picture as the simulated head looks right. The legacy selection HUD still has an alignment issue; its separate experimental reprojection is disabled pending a visual test.

Independent math tests also passed 135 yaw/pitch/roll combinations, stereo convergence at near/far depths, behind-head and zero-depth rejection, body turns, recenter, and asymmetric projection. The maximum measured analytical-versus-engine camera difference in the game run was approximately 0.066 units at a 256-unit probe distance.

The user subsequently confirmed Firefox testing was paused, allowing game tests to resume. The latest cleanup passed all eight desktop poses again in `logs/desktop-aim-current`: 1,590 frames, no headset submissions, no aim mutations, and clean shutdown. The PSVR2 runtime probe reported a valid pose and RTX 4060 adapter. Native Training then accepted 1,573 of 1,573 stereo submissions, with valid tracking, no renderer errors, and clean shutdown (`logs/aim-current-headset`). These automated results do not establish comfort or shooting accuracy.

The optional selection-HUD experiment was instrumented separately (`logs/desktop-target-hud-instrumented`). Its hook installed for 1,392 frames but intercepted zero tile draws. General aim assertions passed, but the HUD correction itself was not exercised and remains disabled. The harness now explicitly rejects this condition when the experiment is requested.

A final native Liberty Island run with the instrumented build accepted 1,245 of 1,245 stereo submissions, loaded the intended map, saved both eye captures, and exited cleanly with no renderer errors (`logs/aim-current-liberty`). Both launch profiles were then restored to untimed Training sessions with diagnostic fixtures and the HUD experiment disabled. The original game executable hash remained unchanged.
