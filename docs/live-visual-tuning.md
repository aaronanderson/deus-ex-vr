# Live visual tuning and Sense diagnostics

December 9 update: the game visual-tuning F-key bindings below are retired. The normal VR profile restores original goals/augmentation keys and retains the approved 2400�2400, 126% HUD, point filtering, 200 cm, 135% item text and 100% UI brightness settings. The commands remain available for explicit calibration. This document records the earlier tuning workflow.

The December 6 headset feedback confirmed improved HUD/reticle binocular alignment and depth, but reported unreadable HUD text, increasingly blurry distant scenery, and distant wobble during head motion. The previous eye targets were only 960×960; the headset runtime recommended approximately 2844×2900. Low output resolution is one plausible contributor to blur, not a proven explanation for the reported wobble.

## Controls

Native VR now starts at 1440×1440 per eye unless the active profile specifies `EyeResolution`. The engine's 960×960 desktop layout is independent of eye-target resolution. All controls below apply at the next frame boundary without restarting:

| Key | Effect |
| --- | --- |
| F3 | Raise eye-target resolution by 480 pixels per side, maximum 2400 |
| F2 | Lower eye-target resolution by 480 pixels per side, minimum 960 |
| F4 | Enlarge the HUD panel by 15%, preserving its viewing distance |
| F9 | Reduce HUD panel size |
| F11 | Toggle point versus linear filtering for UI draws |

A brief game message and the `Visual settings` log entry report the applied values. Settings persist in the active INI, and profile preparation preserves the selected resolution, HUD width, UI filtering and HUD distance. Higher resolution can cost GPU performance, so visual clarity and motion stability should be compared separately. These controls do not alter SteamVR's global settings or OMEN mode.

Eye target resizing allocates a complete new color/depth pair before replacing the old pair, unbinds the previous resources, and retains the existing pair if allocation fails. The mirror keeps its own original viewport size.

## Verification

`logs/live-visual-resize` passed the eight-pose aim/interaction regression in 1,913 stereo desktop frames, with zero headset submissions and clean shutdown. During that run the eye targets changed from 960 to 1440, then 1920, then back to 960. HUD size and UI filtering also changed live. The regression requires all three resize steps in the log. The final subsequent native session is interactive, not a timed test.

## Controller diagnostics

The previous headset session's counters showed no connected-controller samples reaching movement. The new `Sense raw` log records modern action update/read errors, active state and raw axes, origin validity, direct left-Sense joystick values, and SteamVR input/scene availability. Polling occurs before the movement guards, allowing a distinction between missing raw input and intentionally blocked locomotion.

When a connected left-hand device reports Sony's `playstation_vr2_sense` type and a joystick axis, its direct state can provide movement if the modern move action is neutral/unavailable. Normal tracking, menu/conversation, and VR-focus gates still apply. No OS keyboard events are generated. Physical joystick delivery remains unverified until recorded nonzero samples are observed.

The distant-world wobble remains open. The connected headset's X/Y projection still agrees with SteamVR's matrices at sampled near/middle/far depths; that check does not rule out motion timing, geometry, texture aliasing, or angle quantization problems.

## Subsequent headset feedback and input diagnosis

At 2400 pixels per eye, the user reported a crisper world and no longer seeing the distant wobble. Point-filtered UI was preferred to linear, which showed unwanted colors. Preserved settings are 2400 pixels per eye, HUD width 105%, point UI filtering, and panel distance 200 cm. UI text/placement still needs improvement; changing panel width is not the same as changing viewing distance or independently centering each HUD group.

The repeated thumbstick test produced nonzero modern action samples, while origin lookup returned `VRInputError_InvalidParam` (4) and the connected-origin guard rejected movement. The engine bridge's `/Zp4` setting leaked into OpenVR input declarations that are outside the SDK's internal packing blocks. Analog axes/origin offsets and the origin-info size therefore disagreed with SteamVR's default 8-byte ABI. The new `src/openvr_abi.h` makes the boundary explicit and restores caller packing afterward. Compile-time checks and tests under both `/Zp4` and `/Zp8` verify analog size 48, origin offset 8, X-axis offset 16, origin-info size 144, and action-set size 32. Physical movement after this fix still requires a live check.
