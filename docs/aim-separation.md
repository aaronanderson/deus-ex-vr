# Aim/view separation

The current control model lets the mouse turn the body and weapon while the head looks around relative to the body. Looking sideways does not redirect the weapon or interaction ray. Mouse turning still carries the body and its relative head view with it.

## Changes

- Gameplay aim is taken from the pawn's view rotation and eye-height origin. It is independent of the rendered camera and camera effects.
- The equipped weapon is identified at the engine's actor-render boundary. Its vertices are reprojected from their source camera into the eye camera even when they are emitted during world rendering. Previously this case incorrectly left the pistol centred on the view.
- A trace-centred reticle follows the gameplay target in each eye. Targets behind the head, too close to project, or outside the eye's view do not generate a front-facing marker. The native crosshair preference is read without changing it, keeping its settings control usable.
- Desktop simulation supplies independent synthetic head poses without initializing a VR session. Its input bindings and configuration are separate from the real headset profile.

## Measured desktop result

The run in `logs/desktop-aim-rendering` completed 885 rendered stereo desktop frames with a clean engine exit and zero headset submissions. All eight poses passed: neutral, left/right yaw, up/down pitch, roll, right lean, and forward lean.

Across these poses, the real pawn's aim rotation, aim direction, trace origin, and hit point remained unchanged within the test tolerance. The game's own interaction target stayed on the same spawned crate. The pistol remained in hand, its mesh draw path was exercised, and the reticle moved opposite the simulated head turn. The camera calculation and the engine's scene-node transform agreed within approximately 0.066 game units at a 256-unit probe distance.

The test's crate and pistol are temporary fixtures created only in the explicit diagnostic scenario. Interactive VR and ordinary desktop simulation do not create them.

## Limits

This verifies passive aiming and rendering. It does not prove the placement of every fired bullet: weapon spread, auto-aim, recoil, scoped weapons, and other weapon types need their own gameplay tests. Headset comfort, perceived depth, scale, and readability still need a headset check.

A legacy selection HUD marker is still headlocked in the captured build. The disabled-by-default `ReprojectTargetHUD` experiment installs its native HUD callback hook, but runtime instrumentation measured zero intercepted tile draws across 1,392 frames. It therefore does not yet correct those markers. The optional regression now rejects this unexercised path rather than treating the general aim checks as evidence that the HUD correction works.

After the user confirmed Firefox testing was paused, the current aim implementation passed another eight-pose desktop run: 1,590 frames, zero headset submissions, no aim mutations, and a clean exit (`logs/desktop-aim-current`). This covers the lookup optimization and read-only crosshair preference cleanup.

The connected PSVR2 reported a valid pose and SteamVR selected the RTX 4060. A 25-second native Training run accepted all 1,573 stereo submissions, retained valid tracking, and exited cleanly (`logs/aim-current-headset`). This confirms runtime compatibility; worn-headset comfort and actual shooting accuracy still require hands-on checks.

The December 6 revision fixes import-stub input matching, replaces the actual `CrossSquare` native reticle, and renders UI on a shared two-metre plane. Head-relative translation passed an actual-pawn test while keeping aim fixed. See [input-hud-validation.md](input-hud-validation.md) for current results and remaining physical-controller/headset checks; the earlier limits above describe the preceding captured build.
