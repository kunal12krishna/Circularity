# Performance report

Measured with `Circularity --perf-report` on 29 Dec 2026 at 12:24 am, macOS Version 27.0 (Build 26A428), 8 cores, 8 GB, Release build.

| Measure | Result | Note |
|---|---|---|
| Launch to ready | 327 ms | process start → menu bar icon and gesture ready |
| Idle memory after launch | 22.3 MB | within the 25 MB budget |
| Idle CPU (10 s sample) | 0.79 % | taken just after launch; see the 40 s sample below |
| At rest (separate run: 15 s to settle, then a 40 s sample, no window open) | 0.025 % CPU, 15 MB | what the README quotes |
| Wheel (Halo): show | 28 ms, 35.1 MB while shown, 33.5 MB after hiding | first show includes building the layer tree |
| Wheel (Ring): show | 42 ms, 32.2 MB while shown, 31.2 MB after hiding |  |
| Wheel (Orbit): show | 28 ms, 35.9 MB while shown, 35.4 MB after hiding |  |
| Menu bar panel | opens in 119 ms; 35.4 MB before, 44.5 MB open, 43.2 MB after closing | SwiftUI stays loaded once used |
| Panel after 5 more open/close rounds | 43.2 MB | no growth means no leak |
| Settings window | 103.1 MB open (Appearance page), 80.3 MB after closing | SwiftUI/AppKit caches for a long page of controls stay loaded |
| Settings after 3 more open/close rounds | 80.8 MB | no growth means no leak |
| 100 MP PNG → JPG | 0.9 s, peak 844.2 MB (763.3 MB above idle) |  |
| 200-page PDF compress (balanced) | 0.3 s, peak 844.2 MB so far | Kept the original: the PDF is already compact. |
| Idle again after everything | 84.6 MB |  |
| App bundle | 9.7 MB (x86_64 arm64) | 0.6.1; the speed and memory rows above are from 0.6.0 |
| DMG Circularity-0.6.1.dmg | 4.6 MB | 0.6.1 |

Regenerate the table with `scripts/build.sh && dist/Circularity.app/Contents/MacOS/Circularity --perf-report docs/PERF-REPORT.md` (it rewrites this file; keep the notes below).

## Against the budget (PLAN.md §5)

| Budget | Result |
|---|---|
| Idle < 25 MB, ≈ 0 % CPU | **Met:** 15 MB and 0.025 % CPU at rest. No timers, polling or file watching run at rest. |
| Gesture-time objects only during a drag | Met: the 60 Hz sampler exists only between mouse down and up; the wheel's layer tree is built once and re-configured. |
| No continuous redraw | Met: Core Animation only animates during hover/show/hide. |
| Lazy windows, released on close | Met: panel and Settings return to the same footprint after repeated open/close (no growth = no leak). |
| Large jobs | 100 MP PNG → JPG peaks at 0.83 GB (the image itself is 0.4 GB decoded). The report's 200-page PDF turned out already compact (kept in 0.3 s); `EngineSmokeTest --large` compresses a compressible 200-page PDF in 6.2 s. |
| Small binary and DMG | 9.7 MB universal app, 4.6 MB DMG (0.6.1). The MP3 encoder is about 0.4 MB of the app. |

## Missed, and why

- **After the wheel has been used once: ~31–36 MB** (budget 25). AppKit's window server connection, Core Animation and the symbol images stay loaded after the first wheel. Ring is the lightest; all three are 6–11 MB over.
- **After the panel or Settings has been used: ~43 MB / ~80 MB.** SwiftUI and the AppKit controls it uses load once and are kept by the system frameworks; closing the window frees our objects (repeated open/close does not grow), but not the framework caches. Ways to get under the budget later: an AppKit-drawn panel (no SwiftUI), or running Settings in a separate helper process. Neither is worth it for v1; the numbers are reported instead.

## Fixed while measuring 0.1.0

- **Wheel size hints cost ~35 MB** that stayed for the life of the app: the wheel encoded a sample into every format, and loading the HEIC and AVIF encoders (AVIF alone ~21 MB) kept their buffers. Now only JPEG and PNG are encoded; HEIC, AVIF and WebP are derived from the JPEG size with ratios measured on photos (HEIC ≈ 0.6×, AVIF ≈ 0.45×, WebP ≈ 0.75×), TIFF and BMP are computed, and GIF is 2× JPEG capped at the PNG size. The wheel now shows at ~25 MB instead of ~65 MB. The Compress and Resize dialogs still encode for real.
- **100 MP image peaked at 1.2 GB.** Full-size decodes went through ImageIO's thumbnail API, which made extra copies. Full-size, upright images now decode directly: 0.83 GB peak in the app (0.40 GB in an isolated test), and ~20 % faster.
