# Input and HUD revision — December 6, 2026

The user confirmed native-game head tracking, leaning/tilting, movement, and generally correct world focus/alignment. They reported drift when leaving the intended area, a subtle distant-floor stereo mismatch, separated reticles, and a HUD that felt too close. The following changes address input startup, duplicate reticles, HUD depth, and head-relative translation. Their perceived comfort still needs another headset pass.

## Changes

- Input initialization resolves x86 direct and import JMP stubs before matching `UInput::ReadInput`. The actual `InputExt` instance inherits this method through an import stub. The verified slot is selected by function identity and its original entry is preserved/restored.
- Normal near-depth UI tiles occupy one shared head-relative plane, at two metres by default. Each eye projects the same plane points with its own pose and asymmetric projection. `HudDistanceCm` accepts 100–400 cm while preserving angular panel size.
- The game's actual normal crosshair texture is `CrossSquare`. Its tile requests a single replacement stereo reticle instead of drawing another crosshair on the HUD plane. The replacement follows the game's crosshair preference and actual drawing visibility, including unarmed play. Distinct scope/binocular textures are preserved.
- The left Sense stick uses SteamVR's action system and the Sony driver's installed `playstation_vr2_sense` profile/component names. The action must resolve to a connected tracked controller before its values are applied.
- Stick and keyboard translation follow recentered horizontal headset heading. Aim/body rotation is unchanged by translation. Full stick matches the stock normalized movement-axis magnitude, with a radial 0.2 deadzone and a diagonal magnitude clamp.
- Root window stack, conversation/third-person state, valid tracking, and SteamVR input/scene focus gate VR movement. Synthetic movement exists only in an explicit desktop diagnostic mode and sends no OS key events.
- Eye transforms and projection tangents are refreshed from SteamVR each frame, including changes made after application initialization.

## Evidence

| Check | Result |
| --- | --- |
| Independent camera/input math | Passed 135 head poses plus shared HUD-plane convergence, head-relative movement, vertical-gaze fallback, stick deadzone and diagonal clamp |
| Eight-pose game audit, `logs/aligned-reticle-ui` | Passed; 1,073 stereo desktop frames, zero headset submissions, stable aim/trace/interaction target, equipped pistol rendering, clean shutdown |
| HUD/input path counters in that audit | 236,324 HUD-plane tile draws, 779 suppressed native crosshairs and 1,798 input-hook calls at the last periodic sample |
| Actual pawn locomotion, `logs/head-relative-stock-speed` | Neutral-head forward input moved +7.074829 units on X, zero Y; 90-degree-head forward input moved +7.028076 units on Y, zero X; zero aim changes; clean exit |
| Native Training, `logs/sense-hud-native` | 1,108 of 1,108 accepted stereo submissions; action manifest initialized; verified input hook; no renderer errors; clean exit |
| Final connected-source guard, `logs/sense-source-guard` | 1,127 of 1,127 accepted stereo submissions; zero applied movement with no connected controller source; no renderer errors; clean exit |
| Connected-headset projection probe | Our X/Y projection agreed with SteamVR's matrix across near, middle, and distant samples; maximum reported NDC error 0.000000 |

The locomotion diagnostic supplies synthetic stick/head values to the real input and physics path. It does not prove that physical Sense input has been received. SteamVR reported a connected PSVR2 and valid pose, but no connected controllers in the hardware probes. SteamVR reporting an active analog action alone was therefore not treated as controller hardware evidence; the connected-source check enforces that distinction.

Both interactive profiles were restored to untimed Training with synthetic scenarios disabled. The original Steam game executable hash remained unchanged.

## Remaining checks

The revised reticle must be checked for binocular fusion while aiming at near and distant objects, and the panel must be checked for readable depth in the headset. Physical left-stick direction, speed, release-to-stop, menus, and disconnect behavior need hands-on controller checks.

Selection labels/brackets now share the HUD plane but are still not anchored accurately to world targets. Their old per-HUD callback experiment remains disabled. Weapon firing/spread, additional weapons and scopes, leaning through walls, sustained performance, and full campaign behavior remain unverified.

The distant-floor mismatch and drift report remain open. Agreement with SteamVR's projection matrices rules out the tested projection-formula discrepancy; it does not rule out renderer geometry, angle quantization, aliasing, runtime tracking, or perceptual causes. No stereo-scale or texture-filtering adjustment was made based solely on that report.
