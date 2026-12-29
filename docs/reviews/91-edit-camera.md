# NARAE camera cost in TestPlace2

The owner reported lag when moving the Studio Edit camera after the second
round of construction. We measured four fixed directions in the same scene.
The figures below are medians across 12 RenderStepped samples per direction.
The camera was aimed each frame and its direction checked. Coordinates use
the hall study U, V and height in metres. Frame time is the observed interval
between frames. CPU and GPU timings overlap.

## Round two · 655e0ab3c

| Camera | Eye | Aim | Scene triangles | Draw calls | CPU ms | GPU ms | Frame ms |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Cross hall | 31,−38.55,6.95 | 0,0,1.55 | 248,679,774 | 248 | 108.65 | 116.19 | 110.08 |
| Lounge looking in | −30,−39,6.55 | 0,0,4 | 234,567,832 | 250 | 100.98 | 107.84 | 102.27 |
| Lounge looking out | −30,−39,6.55 | −30,−46,6.55 | 16,220 | 43 | 7.87 | 5.62 | 8.31 |
| Aisle | 31,−38.55,1.55 | 37,−38.55,1.55 | 2,871,356 | 113 | 7.84 | 5.52 | 8.34 |

The same lounge eye point changed from about 10 fps facing the interior
to about 120 fps facing out. Cross-hall views merit the first optimization.
These samples do not isolate individual objects or predict Play on other
devices. The scene already uses cloned union templates. Reducing instance
count alone could leave the triangle cost high. Compare the same views
after simplifying repeated geometry and check close-up detail separately.
