# Brief 91 item 43 · NARAE in MOONLIGHT Play

1 January 2027. The playtester compared the client controller at `476e5f928` with no automatic entry. I extracted the table from the raw Play records. The same 3,388 fitting unions were resident in every trial. Rain was off at 19.25, viewport 1020 × 591, vertical field of view 70°. Positions are in metres in the data centre frame.

| View | Eye (U, V, height) | Aim |
|---|---|---|
| cross | 31, −38.55, 6.95 | 0, 0, 1.55 |
| aisle | 31, −38.55, 1.55 | 37, −38.55, 1.55 |
| lounge | −30, −39, 6.55 | 0, 0, 4 |
| move | cross | Translate the camera 10 studs right in 20 equal steps |

The tester ran each view off, on and off again, then repeated the lounge and moving tests in the order below. Each run used 20 RenderStepped intervals after settling and checked the camera, viewport, rack membership and cleanup. The controller ran during the on samples, including visibility updates. These times include the controller's work in normal frames but exclude initial discovery. The test did not isolate callback cost. All modifiers returned to their original values. The initial audit found 162 near fittings at cross, 183 in the aisle and 158 at the lounge, all visible. The audit covered the starting position of the moving path.

Times in ms. Frame and GPU columns show median / p95. The other counters are medians. Hidden counts are before and after sampling.

| View | Detail reduction | Hidden | Frame | Render CPU | Render GPU | Triangles (M) | Draw calls |
|---|---|---:|---:|---:|---:|---:|---:|
| cross | Off | 0→0 | 67.54 / 70.93 | 65.50 | 73.71 / 116.91 | 95.79 | 2110 |
| cross | On | 3226→3226 | 59.59 / 62.84 | 56.44 | 62.46 / 66.88 | 85.85 | 2122 |
| cross | Off | 0→0 | 61.94 / 63.81 | 59.24 | 64.82 / 88.17 | 95.79 | 2111 |
| aisle | Off | 0→0 | 13.73 / 21.73 | 13.27 | 6.45 / 12.83 | 1.71 | 218 |
| aisle | On | 3205→3205 | 12.02 / 12.78 | 10.72 | 5.01 / 9.97 | 1.68 | 218 |
| aisle | Off | 0→0 | 12.63 / 14.77 | 11.00 | 6.23 / 7.20 | 1.71 | 218 |
| lounge | Off | 0→0 | 62.85 / 67.25 | 60.75 | 65.90 / 107.48 | 104.26 | 1777 |
| lounge | On | 3230→3230 | 55.63 / 63.68 | 53.38 | 76.16 / 96.61 | 99.61 | 1780 |
| lounge | Off | 0→0 | 59.73 / 64.23 | 57.33 | 63.16 / 100.82 | 104.34 | 1778.5 |
| move | Off | 0→0 | 56.33 / 59.35 | 54.07 | 65.42 / 95.11 | 101.30 | 2138.5 |
| move | On | 3226→3180 | 43.00 / 46.20 | 40.77 | 45.25 / 50.27 | 90.57 | 2129.5 |
| move | Off | 0→0 | 56.69 / 61.03 | 52.95 | 60.24 / 63.70 | 99.05 | 2122.5 |
| lounge | Off | 0→0 | 56.23 / 57.96 | 55.61 | 59.56 / 61.21 | 113.09 | 1793 |
| lounge | On | 3230→3230 | 58.67 / 60.19 | 57.32 | 87.00 / 103.37 | 99.72 | 1785 |
| lounge | Off | 0→0 | 61.23 / 65.67 | 60.62 | 61.97 / 65.81 | 112.96 | 1792 |
| lounge | On | 3230→3230 | 52.37 / 53.87 | 51.18 | 56.14 / 87.93 | 99.61 | 1784 |
| move | On | 3226→3180 | 51.51 / 54.35 | 48.78 | 53.97 / 87.51 | 90.34 | 2117 |
| move | Off | 0→0 | 56.34 / 63.84 | 53.93 | 65.35 / 97.25 | 100.09 | 2118 |
| lounge | On | 3230→3230 | 53.35 / 54.54 | 52.67 | 58.19 / 93.68 | 99.67 | 1786 |
| lounge | Off | 0→0 | 61.35 / 66.07 | 60.73 | 95.91 / 108.73 | 113.01 | 1794 |

The moving trials saved 13.32 ms against the faster adjacent baseline in the first set and 4.84 ms in the reversed pair. Both improved p95. The aisle saved 0.61 ms against its faster baseline. Draw calls increased slightly at cross. Lounge GPU time rose twice and fell twice. One lounge run was slower than the preceding baseline. Baseline triangles also varied between lounge sets. Compare adjacent runs and avoid extrapolating the short samples to other devices or sustained GPU performance. The client controller has no effect on Studio Edit rendering.

## Decision and visual checks

Enable the existing client entry from `6a6bc77ed`. The moving route improved in both orders, the first fixed comparisons each beat both baselines and the lounge GPU increase did not consistently recur. Limit the change to FibreIDs and StrainRelief. Keep the [geometry study](91-rack-rendering.md) separate.

The playtester followed one pair along a row. Approaching from 21.60 m, the fibre IDs remained hidden at 17.61 m and returned by 13.62 m. Leaving, they stayed visible at 17.61 m and disappeared by 21.60 m. Strain relief followed the same transitions. I checked the matching far captures for signs, rack outlines and overhead routing and measured whole-image SSIM on the near, middle and far pairs (0.996, 0.988 and 0.993). The tester checked the near cable numbers and labels. The comparisons use stills. They cannot rule out a single-frame pop or establish visibility in all lighting.
