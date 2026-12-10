# Comfort work and mod assessment — December 7, 2026

## Completed without a worn headset

An independent stationary calibration program uses the same D3D11 backend and stereo/HUD math as the game. It supports a normal desktop preview and an explicit VR mode for a later session. Automated self-tests explicitly choose desktop mode, hide the window, do not initialize OpenVR, and submit no headset frames.

The chart contains grayscale anti-aliased system-font samples at several sizes, a common alignment circle and line references, and the current settings. It has no walking or game interactions. Face-relative versus world-fixed anchoring, 1.5/2/2.5/3-metre viewing distance, point/linear sampling, eye resolution, and UI intensity can be changed independently. The system fonts are a reference; they do not demonstrate that the game's smaller bitmap-font atlases have been replaced.

`test-calibration.ps1` passes. It renders 300 frames and captures five stereo pairs. Face-relative captures are byte-identical when only simulated head yaw changes. World-fixed captures respond to yaw. The chart's centre-region brightness ratio measured 0.7561 for an 80%-to-60% intensity change (expected approximately 0.75). Capture files are under `logs/calibration-selftest`.

The game gained UI-only intensity control and a HUD-distance cycle. The default intensity remains unchanged at 100%, and the saved panel distance remains two metres. Native-profile F5/F6 adjust intensity between 50% and 100%; F10 cycles distance. Changing distance preserves angular panel size. These do not change world brightness, inventory font size, headset IPD, or system settings. The new game key controls have compilation and shared GPU/chart coverage; an interactive game check remains deferred because the user is working.

## Frame timing

The backend now supports asynchronous D3D11 timestamp/disjoint queries in a six-slot ring. It polls with DONOTFLUSH and does not wait for results. CPU timing measures the render section from after tracking/input setup through submission/preview, not the whole game simulation or headset motion-to-photon latency. GPU timing brackets eye rendering and excludes the mirror/compositor. It is enabled only in the benchmark profile.

The six-run `benchmark-desktop.ps1` suite was already in its final bounded session when the user's work-status steering arrived. That session exited on its timer, and no more game launches occurred afterward. Each run loaded the intended map, recorded fresh samples after the initial 300 frames, exited cleanly, and submitted zero headset frames. Samples are in `logs/comfort-benchmark`.

| Map | Eye target | CPU render p95, ms | GPU eye-render p95, ms |
| --- | --- | ---: | ---: |
| Training | 2400×2400 | 6.43 | 3.33 |
| Training | 2844×2900 | 6.40 | 3.43 |
| Training | 3200×3200 | 6.64 | 3.29 |
| Liberty Island | 2400×2400 | 11.09 | 5.24 |
| Liberty Island | 2844×2900 | 14.48 | 5.87 |
| Liberty Island | 3200×3200 | 13.43 | 5.22 |

These are desktop proxy measurements with static synthetic head poses and an uncontrolled desktop workload. The user reported working during the session, so concurrent activity may affect the results. They are not a sustained VR benchmark or evidence that 3200 is faster than 2844. The consistent finding is that the outdoor view costs substantially more render/CPU time. Keeping the user's known-good 2400 setting is reasonable pending controlled headset timing; no automatic quality increase was applied. For reference, a 90 Hz frame budget is 11.11 ms and a 120 Hz budget is 8.33 ms, but this test did not measure or select headset refresh.

## Existing mods: what could help?

| Candidate | Relevant benefit | Assessment for this renderer |
| --- | --- | --- |
| New Vision | Higher-resolution world textures | May improve surface detail, not HUD placement or tracking. Its author documents S3TC/DXT1 textures. Our uploader currently handles P8/RGBA7/RGBA8 explicitly and advertises SupportsTC=0; compressed-texture fallback/support needs validation before installation. |
| Deus Ex Enhanced | Higher-resolution anti-aliased fonts and UI fixes | Its 2.0 project page ties the font feature to Kentie's DX10 renderer and lists Shifter dependencies. The custom VR renderer replaces that path, so this is a port/integration lead, not a verified drop-in solution. |
| Transcended / UI-scaling frameworks | Bug fixes and UI scaling | The project's v1.1 release documents Launch and RF scaling support. Global scaling is not the same as stable stereo placement and could change inventory/menu layouts or script hooks. Compatibility is untested here. |
| Kentie's existing launcher | Existing GUI-scale controls | Already present in the user's installation. Global scaling would affect more than the small HUD/item text; the VR mod deliberately keeps output resolution separate from the original desktop UI layout. |

Primary sources consulted:

- [New Vision author's description](https://daveface.artstation.com/projects/Q5nO4): confirms world retexturing and the compressed texture path.
- [Deus Ex Enhanced project page](https://www.moddb.com/mods/deus-ex-enhanced): font features and renderer/dependency requirements.
- [Transcended v1.1 release](https://www.moddb.com/mods/deus-ex-transcended/downloads/deus-ex-transcended-v11): bundled UI-scaling components.
- [Kentie's DeusExe repository](https://github.com/mkentie/DeusExe): the replacement launcher project already used by this installation.

The compatibility conclusions are engineering inferences from those projects' documentation and this code's current rendering/upload paths. No third-party mod, asset pack, or alternate renderer was installed. High-resolution font/UI assets are a promising future integration target, but adding world detail or a desktop UI scaler alone would not address binocular placement, head-relative motion, or frame pacing. No mod can be represented as a verified treatment for eye strain.

## Next later-session checks

After the user is comfortable trying again, the chart allows one short stationary comparison at a time. Check a comfortable text size, one fused circle, and stable head-relative placement before returning to gameplay. Compare native bitmap text with the chart's system-font reference. Perceived comfort and headset fit cannot be established by the desktop self-test. No further worn-headset test is requested now.
