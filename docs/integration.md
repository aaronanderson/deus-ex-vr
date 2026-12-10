# Native game integration

## Current path

The original game loads `DeusExVR.VRRenderDevice` as its render device. `src/game/renderer.cpp` bridges the engine's rendering callbacks to `src/game/gpu.cpp`, a Direct3D 11 backend. No gameplay scripts, original engine DLLs, or game assets are patched.

`setup-game.ps1` obtains the pinned SDK-bearing Echelon dependency. `build-game.ps1` compiles the engine bridge with the legacy ABI settings, the GPU backend with modern Windows headers in a separate translation unit, and tracking/projection math tests. `prepare-game.ps1` deploys into `build/game-test`, which is a copy of the user's installation excluding their saves.

## Camera and frame lifetime

At initialization, the module matches exported `URender::CreateMasterFrame`, `DrawWorld`, and `DrawActor` functions against the live renderer instance's virtual table. It copies that table for the instance and replaces those entries. On this installation, their slots are 25, 28, and 29. A mismatch fails initialization instead of applying guessed offsets.

The master-camera hook records the game camera's location and mouse/body rotation. At each render lock, `WaitGetPoses` obtains one predicted pose for the stereo frame. The world hook builds separate eye views from the body camera, headset transform, local seated anchor, and runtime eye offsets. It calls the original world traversal once per eye; gameplay ticking remains at the original frequency.

The eye views clone the original root scene node. They have separate full-size visibility spans and reset draw/child lists. Their temporary allocations remain owned by the engine's original master frame and its normal `FinishMasterFrame`. Creating extra master frames was rejected during testing because it overwrites the renderer's temporary-memory marks.

The engine receives a symmetric conservative field of view for visibility/culling, including nested sky views. The GPU uses the runtime's actual asymmetric per-eye tangents for projection. The conservative FOV remains active through each eye's traversal and is then restored.

Kentie's launcher can overwrite viewport dimensions after render-device initialization. The first render lock normalizes the game viewport to the GPU target size. Span allocation also uses actual scene-node dimensions, avoiding partial-eye visibility when sizes differ.

## Coordinates and aim

OpenVR uses right-handed coordinates: right +X, up +Y, forward -Z. The bridge maps these to Unreal's forward +X, right +Y, up +Z, and composes the resulting basis with the game camera rotation. Recenter removes the current physical position and yaw; it does not cancel pitch or roll.

Head translation and eye separation use an initial scale of 48 game units per metre. This is provisional. No positional camera collision is implemented yet.

Weapon/body aim remains mouse-controlled. The trace now uses the pawn's `ViewRotation` and `Location + EyeHeight`, independently of `PlayerCalcView` and camera effects. The resulting hit point is projected into each eye. The renderer draws a basic trace-centred reticle while reading the player's crosshair preference without changing it. Legacy selection markers remain a separate HUD-alignment issue. Weapon spread and firing behavior still require separate verification.

The dedicated pistol test established that its mesh is drawn inside the world pass using a body-camera scene node. Treating all meshes in that pass as eye-relative left the gun fixed on the headset view. The actor-render hook now identifies the equipped `inHand` weapon and reprojects its transformed vertices through the source camera into the actual eye camera. This moves the gun naturally out of view as the head looks away, without changing gameplay aim. Post-world meshes retain the corresponding reprojection path.

`src/view_math.h` shares camera composition and target projection between the engine bridge and independent tests. Tests compare a separate analytical camera with the engine's scene-node transform; the desktop eight-pose run's largest difference was approximately 0.066 game units at a 256-unit probe distance, within the engine's angle-table quantization tolerance.

## Desktop diagnostics

Desktop simulation is explicit in a separate INI; it never silently replaces a failed VR connection. It does not initialize OpenVR, wait for runtime poses, or submit headset images. It uses generic eye offsets/projection and Windows' high-performance adapter preference. Real VR still uses SteamVR's adapter, projection, and eye transforms.

The automated scenario waits for the requested map, creates a temporary crate in front of the pawn, and equips a single pistol through the game's own `GiveTo` and `PutInHand` functions. Reflection validates object parameter types and offsets before those calls. None of this fixture setup runs in interactive VR or ordinary desktop simulation.

For eight head poses, the CSV records actual pawn aim and hit point, camera direction, reticle location, the game's reflected `FrobTarget`, equipped `inHand` item, and rendering-path counters. The regression requires stable aim/hit/interaction values, an equipped weapon, changing view/reticle, zero gameplay-rotation mutations during rendering, real weapon draw calls, clean shutdown, and zero claimed headset submissions.

An optional per-frame `DeusExHUD` draw-context experiment is behind `ReprojectTargetHUD=0` by default. It matches native `XWindow::Draw/PostDraw` exports and restores the instance table before unlock. It is intended to move legacy targeting labels/brackets into the eye view while leaving child HUD panels headlocked; it has not yet passed a runtime visual test and is not enabled in the normal build configuration.

## Rendering

The GPU device uses the adapter supplied by SteamVR. Each eye has its own color and depth target. Game textures are converted from indexed palettes or supported packed formats; diffuse mapping and lightmap mapping use the engine's supplied view-space planes. Compatible consecutive primitives are batched without changing draw order.

The desktop preview mirrors the left eye. Two-dimensional tiles at the normal UI depth are placed onto a common head-relative plane, two metres away by default, and projected independently through each eye camera. World tiles retain their existing rendering path. The native `CrossSquare` tile requests a replacement trace reticle at unlock, rather than drawing a second crosshair on the HUD plane. The test harness can read both eye targets into BMPs independently of the game's original screenshot path.

At unlock, both textures are submitted with the tested texture format/color-space combination. Submission failures and accepted stereo-frame counts are logged. Tracking loss clears headset output. Bounded tests request normal engine shutdown and verify successful object-system teardown.

## Boundaries

This is a native stereo integration, not a duplicated desktop image. It is also an early renderer: some effects, UI cases, weapon/cinematic behavior, camera collision, performance, and campaign compatibility remain unfinished. See the README and test report for the practical limits.

On December 6 the user also confirmed native-game head tracking, leaning/tilting, movement, and generally correct world focus/alignment. Distant-floor alignment, tracking drift outside the intended area, and the revised HUD/reticle require further headset checks.

## Input integration

The runtime input object is `InputExt`, inherited from `UInput`. Its virtual table points through DLL import stubs. Initialization follows bounded executable JMP stubs, including x86 indirect import jumps, to match the exported `UInput::ReadInput` implementation. It then hooks the verified instance slot and retains the original entry. No fixed slot or executable offset is selected, and the instance table is restored during teardown.

After normal input evaluation, movement axes are rotated by the recentered headset's horizontal yaw. Head pitch and roll do not tilt locomotion. Aim and body rotations are left to the game. Stock held movement bindings use Speed=300, normalized by this engine's 20/DeltaSeconds factor; full stick input therefore uses magnitude 6000 at the post-normalization hook. The supported engine's native code was inspected to verify that scaling.

SteamVR actions define a vector2 move action and a default binding to the installed Sony driver's `/user/hand/left/input/left_stick` component for `playstation_vr2_sense`. A radial 0.2 deadzone and unit-length clamp avoid creep and diagonal boosts. The actual root window stack, conversation state, third-person state, tracking validity, and SteamVR scene/input focus gate application. Desktop foreground focus is checked for ordinary desktop simulation. No OS key events are generated.

`SimMovementScenario` is restricted to explicit desktop diagnostics, separate from the stationary aim fixtures. It drives short neutral and 90-degree-head-yaw movement cases, records actual pawn displacement and aim rotation, and exits without saving. It can run without desktop foreground focus because its input source is explicit synthetic data. Interactive and real-headset profiles cannot enable this scenario.
