# Street Crossing performance experiment

Measured on 2026-12-15 with Godot 4.7.2, Compatibility renderer, NVIDIA GTX 650 Ti.

| Workload | Original | Optimized | Speedup |
| --- | --- | --- | --- |
| Rendered frame, median of three trials | 14.268 ms | 9.009 ms | 1.58× |
| Traffic CPU, 96 vehicles, six registered runners | 7.031 ms | 2.712 ms | 2.59× |
| Traffic CPU p95 | 7.831 ms | 2.999 ms | 2.61× |

The 100× target was not reached. These measurements describe these workloads and hardware. The rendered benchmark includes active bots and rendering at 1280 × 720, with VSync disabled and fixed simulation delta. It runs 60 warmup frames followed by 180 measured frames per trial. It measures elapsed frame time rather than GPU time alone. The CPU benchmark directly advances traffic for 600 ticks with seed 1701 and excludes rendering, character physics and bot execution.

## Changes

- Reject impossible runner contacts with conservative swept Z bounds before full segment checks. Interpolate each runner once per slice.
- Reject distant following candidates before lateral prediction and property queries, retaining sequential speed updates.
- Reject separated lane-change trajectories in X before the sampled sweep. Recycling paths retain the original detailed checks.
- Bound route predictions conservatively before sampling, retaining boundary recycling checks.
- Store wheel state in typed objects and reuse the steering basis within each vehicle update.
- Draw repeated lane dashes and finish paint with MultiMesh instances using the original geometry and materials.

## Reproduction

Run Godot from the project directory.

```powershell
& $env:GODOT_BIN --path . --fixed-fps 60 --disable-vsync --resolution 1280x720 --script res://tools/benchmark_street_frames.gd
& $env:GODOT_BIN --headless --path . --script res://tools/profile_street.gd
./tools/run_tests.ps1 -Tests street_route_prediction,street_traffic,street_wheels,street_route,street_route_visual,street_vehicle_render,street_dressing,street_crash,street_crash_visual,street_bot_schedule,street_packs,street,street_visual,street_grab,street_push
```

Original rendered trials were 14.522, 14.268 and 14.173 ms. Final trials were 9.376, 9.009 and 8.638 ms. Thermal state and background activity can affect timings.

The sampled traffic fingerprint matched before and after optimization, including vehicle positions, speeds, lanes, maneuver progress, headings and wheel angles at 30-tick intervals. Its SHA-256 was `d87b9d6af4ff9d9c8ebc1de40e5640ccc0f5a1407a8f754b62b5a1435dd47d27`.

All 15 suites passed. The new route test compares the exhaustive algorithm with optimized queries for 105 cases, including pending merges, recycling, short crossings and zero distance, with 50 clear and 55 blocked decisions. The first attempt of that test used the wrong controller for a single-section scene. After correcting the fixture, its separate rerun passed. These checks support equivalence for the exercised scenarios.
