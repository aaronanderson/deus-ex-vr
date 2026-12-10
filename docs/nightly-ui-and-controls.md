# UI, resolution and controls revision — December 6, 2026

The user confirmed Sense head-relative walking works well. They also reported a crisper world and no distant wobble after raising eye-target resolution to 2400×2400. Their last saved visual preferences are 2400×2400, 126% HUD size, point UI filtering, and a 200 cm panel distance. Those preferences are preserved. No further worn-headset testing was requested for this work.

## What changed

- F2/F3 now select 960×960, 1440×1440, 1920×1920, 2400×2400, 2844×2900, or 3200×3200. Rectangular eye targets preserve the measured PSVR2 recommendation. The current 2400 setting remains the default for this user's profile.
- Head-relative HUD tiles are projected directly through the runtime eye-to-head transform. They no longer pass through the engine's angle-quantized world camera. Analytical tests verify that HUD eye coordinates remain invariant as head yaw/pitch/roll/translation change. Perceived motion stability still needs a later headset check.
- The precise `FrobDisplayWindow` script-drawing callback is scoped through its verified `UObject::ProcessEvent` instance-table entry. Its brackets and information tiles are unprojected from the native body camera at the selected actor's depth and reprojected per eye. They bypass HUD panel zoom. Instance hooks are restored before unlock/map travel and teardown.
- Item information panels are enlarged to 135% by default. The first sixteen native Solid tiles are bracket arms/shadows; the subsequent label panel, glyphs, and information bars scale together. Native-profile F7/F8 adjust this scale between 100% and 200%. Inventory fonts, inventory layout, and Escape menu fonts are untouched. Native collision-based brackets and their animation remain.
- Unarmed reticle tracing uses BaseEyeHeight to match the game's `HighlightCenterObject` pickup-ray origin. Armed weapon aim retains EyeHeight. The game still chooses targets on its own 0.1-second schedule and with its own collision/priority rules.

## Sense mapping

This section records the earlier revision. See [the December 9 controller revision](controller-dec09.md) for current belt cycling, dedicated recenter, stick-click crouch/jump, and either-grip gameplay pointing.

| Control | Action |
| --- | --- |
| Left stick | Head-relative movement |
| L2 | Native right-click/use event |
| R2 | Native left-click/fire event, plus stock held-fire state while gameplay accepts input |
| Left Triangle | Escape |
| Left Square | Inventory |
| Right X / Circle | Next / previous weapon in owned weapon inventory |
| Both stick clicks together | Recenter |
| Hold right grip (R1), menu open | Experimental menu cursor pointing |

Digital actions require an active binding and a connected controller origin. Focus loss/disconnection releases injected mouse-button states and clears injected held fire. Menus continue receiving buttons while gameplay input is paused. Weapon cycling is gated during menus/conversations/carried decorations. No OS input events are generated.

The menu pointer intersects the right controller's tracked ray with the same head-relative plane used to render the UI. It updates the root window's native cursor, with no change to body/weapon aim. Backward, parallel, out-of-panel or invalid tracking rays are rejected. Physical controller orientation and pointing accuracy have not yet been verified.

## Verification

`logs/world-target-labels`: eight simulated head poses passed, with 1,429 desktop stereo frames and clean shutdown. The selected crate, real pawn aim, interaction target and equipped pistol stayed stable. The new item callback processed 91,368 eye-tile draws. Neutral/right-looking captures show brackets and labels moving with the target instead of remaining on the head-relative panel.

`logs/controller-buttons-and-menu-pointer`: synthetic controller states passed through native game events. Held fire asserted bFire, release cleared it, inventory opened, Escape closed inventory while paused, next selected the crowbar, previous restored the pistol, and the two-stick recenter was applied. The native menu cursor positioning call was exercised. These checks do not prove delivery from physical buttons or controller pointing comfort.

`logs/higher-presets-and-world-labels`: all eight aim/interaction cases passed over 2,732 stereo desktop frames. The live target sequence covered 960 → 1440 → 1920 → 960 → 2844×2900 → 3200×3200 → 2400×2400, including HUD/filter changes. The renderer exited cleanly with zero headset submissions and no render errors. At the final periodic sample, item labels/brackets had processed 183,312 eye tiles, including 50,920 label tiles. The callback is therefore exercised, rather than merely installed as in the earlier unsuccessful general-HUD experiment.

OpenVR ABI tests under both /Zp4 and /Zp8, 135 head-pose checks, head-relative locomotion math, direct HUD-plane invariance, resolution stepping, and menu-ray intersection checks passed during the final build.

The final actual-pawn walking regression (`logs/nightly-head-relative-regression`) also passed: neutral forward input moved +6.867310 units on X with zero Y, and 90-degree-head forward input moved +7.209839 units on Y with zero X. Neither changed aim rotation. Both interactive profiles were restored to untimed sessions with all synthetic scenarios disabled, and the game was left closed. The original Steam executable hash was unchanged.

## Interpretation and remaining work

World and UI share the same final eye-target resolution. UI still uses small original font atlases, different filtering, and a head-relative placement path, so it can look worse even when world detail looks clear. Matching their filtering is not automatically beneficial: the user explicitly preferred point-filtered UI. Larger scoped labels and eliminating rounded-camera motion are separate improvements from more eye pixels.

Physical trigger/menu/weapon buttons, menu pointing, near-target stereo label depth, HUD stability, and inventory/menu appearance need a later hands-on check. Longer weapon firing, all weapon types, actual pickup accuracy, moving targets, and movers/doors require further validation. The reprojection places the native screen box on a plane at the selected actor's depth; it preserves native collision bounds rather than tracing a tight visible-mesh silhouette. No hand/controller-driven weapon model or controller-driven world aim has been implemented yet.
