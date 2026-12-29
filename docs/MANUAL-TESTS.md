# Manual tests

Automated checks cover the logic: `xcodebuild … test` (159 unit tests),
`EngineSmokeTest`, `Circularity --drag-test` (the real wheel panel driven by a
simulated drag) and `Circularity --render-previews <dir>` (PNG renders of every
layout and state). What only a person can check — a real drag from another app,
what macOS shows on screen, and permission prompts — is listed here.

Build and launch first:

```sh
cd ~/Desktop/circularity
./scripts/bootstrap.sh
xcodebuild -project Circularity.xcodeproj -scheme Circularity -configuration Release -derivedDataPath build/DerivedData build
APP="$PWD/build/DerivedData/Build/Products/Release/Circularity.app"
open "$APP"
```

Optional live log in a second Terminal window (use the full path: zsh has its own `log`):

```sh
/usr/bin/log stream --level info --predicate 'subsystem == "com.kunal.circularity"'
```

## Milestones (b) + (c): gesture and wheel

| # | Do this | Expect |
|---|---|---|
| 1 | Drag any image from Finder. Partway through the drag, tap **Shift** (press and release). Keep the mouse button down. | The wheel blooms at the pointer. No dialog appears, in any folder. |
| 2 | Still dragging, move over the segments. | The hovered segment takes your accent colour (pink by default) and bulges, the others dim, the centre says e.g. "CONVERT TO / JPG". You feel a light tick on each change (Force Touch trackpads). |
| 3 | Rest on **More** (bottom). | Six (or five) round chips fan out below the ring. Near the bottom of the screen they appear above it instead. |
| 4 | Release over **JPG**. | The thumbnail flies into the segment, the wheel fades and the JPG appears next to the original, with a result card by the pointer. The original is untouched. |
| 5 | Start a new drag, tap Shift, release over the **centre**. | Nothing happens; the file slides back. |
| 6 | Start a drag, tap Shift, then drag far away from the wheel. | The wheel disappears and the drag carries on normally (you can still drop into a Finder folder). Tapping Shift again in the same drag brings the wheel back. |
| 7 | Hold **Shift first**, then start dragging a file. | No wheel (Finder's own Shift-drag is left alone). Release Shift and tap it again mid-drag: the wheel appears. |
| 8 | Start a drag and give the pointer a **quick left-right shake** (three fast swings). | The wheel opens without the keyboard. |
| 9 | Do 20 ordinary drags: between Finder windows, onto the Dock, into Mail, slowly over a folder. | The wheel never opens by itself. If it does, note how you were moving and turn the sensitivity down, or turn **Shake to open** off (Settings → Gesture). |
| 10 | Drag a photo from **Photos** (file promise), tap Shift, drop on PNG. | Same as 4; the log says "Received 1 promised file(s)". |
| 11 | Drag a **PDF**, a **.md** file, and a **video**. | PDF: PNG, JPG, TXT, More, Compress, Resize. Markdown: PDF, HTML and TXT among its buttons. Video: MP4 or MOV (whichever it isn't), MP3, GIF, More, Compress, Trim. |
| 12 | Drag two images at once. | Centre shows "2 images" and a count badge; PDF in the fan becomes "Combine into one PDF". |
| 13 | Settings → Wheel → **Layout → Orbit**, repeat 1–4. Then **Halo**. | Orbit: separate round buttons, light orb, a dark pill near the pointer naming the action. Halo: solid dark disc, monospace labels with captions, your accent on the hovered button. |
| 14 | Turn on **Pause** in the menu bar panel, drag a file, tap Shift. | No wheel. Turn Pause off afterwards. |
| 15 | Put an app in full screen (e.g. Safari, ⌃⌘F), drag a file from it, tap Shift. | No wheel (full-screen apps are left alone). |
| 16 | Settings → Gesture → Convert → **Option**, then drag and tap Option. | The wheel opens on Option instead of Shift. |
| 17 | System Settings → Accessibility → Display: turn on **Reduce motion**, open the wheel. | A plain 120 ms fade, no bloom or springs. Turn on **Reduce transparency**: the Ring becomes the solid Halo disc (in your accent colour). |
| 18 | System Settings → Privacy & Security → **Accessibility** and **Input Monitoring**. | Circularity is not listed in either. |

### ⌃⌥C for selected Finder files (no drag)

| # | Do this | Expect |
|---|---|---|
| 19 | Settings → General → **⌃⌥C converts the Finder selection** on | A dialog says "⌃⌥C is ready" and offers **Relaunch Finder** (Finder only reads new shortcuts when it starts; its windows reopen by themselves). If macOS refused the change, Keyboard Shortcuts settings open instead: go to **Services → Files and Folders → Convert with Circularity** and set ⌃⌥C yourself. |
| 20 | Select an image in Finder and press **⌃⌥C**. | The wheel opens at the pointer in click mode, with no prompt. Hover and click a segment, or use the arrow keys and Return; Esc or a click outside cancels. |
| 21 | Right-click an image in Finder → **Quick Actions** (or **Services**) → **Convert with Circularity**. | Same click-mode wheel. If the entry is missing, run `/System/Library/CoreServices/pbs -update` once and try again. |
| 22 | `open -a "$APP" ~/Desktop/<file>` | Same click-mode wheel. |

**Please report back:** which of 1, 8, 10, 19 and 20 worked, and the line
`Gesture self-check: …` from the log (or the "Last file drag" line in Settings → Advanced → Developer HUD).
These are the parts no automated test on this Mac can exercise.

## Milestones (d) + (f): conversion

Make a test folder with a few files first (copies — though originals are never changed):
an iPhone photo (HEIC), a PNG screenshot, a multi-page PDF, a `.md`, a `.docx` and a `.txt`.

| # | Do this | Expect |
|---|---|---|
| 23 | Shift-drag the HEIC photo and hover each format. | The centre's third line shows a live estimate, e.g. "about 2.9 MB", a moment after the wheel appears. |
| 24 | Drop it on **JPG**. | Within a second or two `IMG_xxxx.jpg` appears next to the original, upright. The result card shows "−34%" and the new size; its **Show** selects the file in Finder. The panel says "Last result: IMG_xxxx.jpg · 2.1 MB (−34%)". |
| 25 | Do 24 again. | The second file is `IMG_xxxx (1).jpg`; nothing is overwritten. |
| 26 | Drag the PNG, More → **PDF**; then **Compress**. | A one-page PDF; then `name (compressed).jpg` (or `.heic` if the PNG has transparency) — or "Kept the original: it is already as small as it gets". |
| 27 | Drag the PDF → **PNG**. | A folder `name (pages)` with `name page 01.png`, `page 02` … |
| 28 | Drag the PDF → **TXT**; then → **Compress**. | The text file; then either `name (compressed).pdf` or "Kept the original: the PDF is already compact" (text-only PDFs rarely shrink). |
| 29 | Select two images and a PDF, drag them together, More → **PDF** (Combine). | `firstname (combined).pdf` with every page, in the order you dragged. |
| 30 | Drag the `.md` → **PDF**, **HTML** and **TXT**; the `.docx` → **PDF** and **TXT**; the `.txt` → **PDF**. | Each result opens correctly. PDFs are A4 (Letter in the US/Canada) with margins and real, selectable text. No network activity. |
| 31 | Drag a file from a folder you can't write to (e.g. a mounted disk image or a read-only share). | The result goes to **Documents › Converted**; the app says so. |
| 32 | The first time you convert something on the **Desktop**, in **Documents** or in **Downloads**. | No prompt: a drop is permission enough. macOS asks about a folder only after you choose to see its photos and files in the wheel, or watch it (see "Folder prompts" below). |

## Milestone (g): dialogs and saved buttons

| # | Do this | Expect |
|---|---|---|
| 33 | Drag a photo, tap Shift, drop on **SQZ / Compress**. | A dark Halo-style dialog opens. Move the quality slider: "about 1.2 MB (−58%)" updates. **Compress** writes `name (compressed).jpg` (or .heic). |
| 34 | Compress again, switch to **TARGET SIZE**, pick **500 KB**. | The result is at most 500 KB. |
| 35 | Drop a photo on **SIZE / Resize**, click **1920w**. | Height follows the aspect; the line shows "1920 × 1440 px · about …". Click the link icon to unlock and type both numbers to stretch. **Resize** writes `name (resized).<same format>`. |
| 36 | More → **Crop**. Drag the box, its corners and edges; try **1:1** and **16:9**. | The box stays inside the image and keeps the ratio; the subtitle shows the pixel size. **Crop** writes `name (cropped).…`. |
| 37 | In Compress or Resize, turn on **Also add this as a button on the wheel** and run it. Then open the wheel on another image and rest on More. | Your button (e.g. "Q70", "1920w", "<2 MB") is the first chip; dropping on it runs it with no dialog. PDF buttons only appear for PDFs. Remove buttons in Settings → Presets → **Saved buttons**. |
| 38 | Drop a **PDF** on Compress, Resize (Scale / Paper) and Crop. | PDF versions of each dialog; results are `name (compressed).pdf` (or "Kept the original …"), `name (resized).pdf`, `name (cropped).pdf`. |
| 39 | Settings → General → **⌃⌥C converts the Finder selection** off, then on. | It turns off and offers to relaunch Finder; on again offers the same. |
| 40 | Settings → Appearance → pick another accent swatch. | The wheel, panel and dialogs use that colour. |

## Milestones (h) + (h2): menu bar panel and extras

| # | Do this | Expect |
|---|---|---|
| 41 | Click the menu bar icon. | The panel springs open under it (board I, in your accent). Click elsewhere or press Esc: it fades away. |
| 42 | Right-click (or Control-click) the icon. | The same panel as a left click — no separate menu. Settings, Tutorial, Pause and Quit are in the panel. |
| 43 | Convert something, watch the icon. | A progress ring while converting; a short pulse and a tick when done; back to the ring glyph after 3 s. A failed job shows a red badge until you open the panel. |
| 44 | Drag a file over the icon and hold. | The panel opens with the drop zone ready. Drag down onto the drop zone: it turns into a mini wheel. Drop on a segment: that conversion runs. Drop on the icon itself: the full wheel opens. |
| 45 | Drop a file on a preset tile (→ JPG, < 2 MB, 1920w, No GPS). | It runs on that file. Click a tile: it runs on the last files you used, or asks you to choose. |
| 46 | Press ⌃⌥Space, type `webp`, `< 1mb`, `1280w` or `no gps`, press ↩. | It runs on the last files. Typing part of a recent file's name lists it; ↩ opens it, ⌘↩ reveals it. |
| 47 | Copy an image (e.g. ⌘⇧⌃4 screenshot to clipboard), press ⌃⌥V. | The clipboard now holds a PNG; paste it anywhere. The panel shows a note. |
| 48 | Recent: hover a row. | Reveal, Quick Look, Convert again, Undo (moves the result to the Trash). Drag a row into Finder or Mail: the real file goes. Right-click for more. |
| 49 | Click **Show all**, **TODAY** and **WATCHING**. | History (searchable), Stats (30-day chart, by format, reset), Watch Folders. |
| 50 | Watch Folders → **Screenshots → JPG**, take a screenshot. | A JPG of it appears next to it a couple of seconds later. Desktop is protected: macOS asks once (the app explains first). |
| 51 | Click **Edit** in Presets. | Drag tiles to reorder, ✕ to remove, the palette to recolour; Restore brings the built-ins back. |
| 52 | Click the **pin** in the footer. | The panel becomes a floating window in a corner. Drag it near another corner: it snaps there and remembers it for that display. Unpin from its footer. Size and click-through are in Settings → Menu Bar → Pinned panel. |
| 53 | Settings → Menu Bar → **Layout → Tabs**, then **Mini**. | Tabs: light, Now / Recent / Presets (⌘1 ⌘2 ⌘3). Mini: dark Halo panel with a big Halo drop wheel and a recent strip. Same behaviour in all three. |
| 54 | Drag two photos, tap Shift. | "Combine" (PDF) is on the ring. Rest on **More**: the fan opens. |
| 55 | With the panel open, press on a file in Finder and drag it into the panel. | The panel stays open; drop on a tile or the drop zone. (A plain click outside still closes it.) |
| 56 | ⌃⌥Space, type `10kb`, ↩ (with a recent photo). | Typing never closes the panel. The note under the header says the new size and pixel size, e.g. "… · 9.6 KB (−99 %) · 2417 × 1812 — Shrunk to … to fit". |
| 57 | Drag two JPGs, tap Shift, rest on More. | Two PDF chips: **1 PDF** (one combined file) and **2 PDFs** (one per image). |

## Milestone (i): Settings, appearance, welcome, tutorial

Quit the app first and relaunch the new build (`open build/DerivedData/Build/Products/Debug/Circularity.app`).

| # | Do this | Expect |
|---|---|---|
| 58 | First launch of this build. | The welcome window: three steps (how it works, what it doesn't touch, choices). "Show me how" opens the tutorial. |
| 59 | Tutorial: drag the picture, tap Shift, drop on JPG; then Next: More, drag again, rest on More, drop on TIFF. | Each step moves on by itself when you do it. "Show the file" opens the practice folder. |
| 60 | Click the icon → the gear (**Settings**) in the panel footer, or ⌘, while the panel is open. | The Settings window with 11 pages in the sidebar. Opening the app again from Finder also opens it. |
| 61 | Wheel page: switch Halo / Ring / Orbit, hover the preview chips; drag formats in the list (e.g. HEIC to the top). | The preview follows at once; the next real drag shows the new layout and HEIC on the wheel. |
| 62 | Wheel page: Sounds → Click, press Play; Opening animation → Pop, speed 2×. Drag a file and tap Shift. | Quiet ticks on hover and a click on drop; the wheel pops in faster. Set Sounds back to Off. |
| 63 | Appearance: try each theme, then Wheel colours → Light with Ring. Move Ring thickness, Gap, Centre size, Label size. | The preview and the next wheel follow. Text on the accent stays readable (dark on light accents, white on dark ones). Reset appearance brings the defaults back. |
| 64 | Appearance → Export theme…, change the accent, Import… the file. | The exported accent comes back. |
| 65 | Output → In a folder → choose one; template `{name} {format}`; convert a photo. | The result lands in that folder as `photo JPG.jpg`. Convert again with "If the name is taken" = timestamp: `photo JPG 2026-… at ….jpg`. |
| 66 | Output → Show it in Finder on; convert something. | Finder opens with the result selected. (Turn it off after.) |
| 67 | General → Open the panel → click the shortcut, press ⌃⌥P. | The panel now opens with ⌃⌥P; ⌃⌥Space does nothing. "Default" puts it back. A shortcut another app owns shows a red note. |
| 68 | General → Show in the menu bar off. | The icon disappears; dragging + Shift still works. Open the app from Finder: the icon and Settings come back. |
| 69 | Gesture → Excluded apps → Add… Finder. Drag a file in Finder and tap Shift. | No wheel. Remove Finder: it works again. |
| 70 | Menu Bar → Sections: hide Stats, move Recent to the top; Density → Compact. | The panel follows at once. |
| 71 | Menu Bar → Open on hover on. Rest the pointer on the icon. | The panel opens after about half a second. |
| 72 | Notifications → on (allow when macOS asks) → Send a test; convert a file. | A banner; for a conversion it has Open and Show in Finder. |
| 73 | Advanced → Developer HUD on. | A small readout top-right (memory, jobs, wheel, last drag). Off removes it. Save report… writes a text file and shows it. |
| 74 | General → Launch at login on. | System Settings → General → Login Items lists Circularity (macOS may ask you to approve). |

## Automatic checks and real-event testing

- `scripts/clean-rebuild.sh --test` runs everything: 159 unit tests, the engine smoke test (156 checks; 158 with `--large`) and `--drag-test`.
- `--drag-test` drives the real wheel, panel, Settings and jobs, but it hands the wheel its drop and clicks directly (level 1, no permission needed). It cannot press keys in other apps or make a real system drag.
- **Level 2 (real events)** needs the test runner to have Accessibility permission, which the app itself never asks for. Do it by hand with rows 1–10 and 55–57 above, or script it with a tool that posts mouse events (for example `cliclick` from Homebrew, run from a Terminal that has Accessibility permission): press on a file in Finder, drag 40 pt, tap Shift, move onto a segment, release — then check the result file and the log line "Wheel choice: …".
- `--perf-report docs/PERF-REPORT.md` measures memory, CPU and timings (see docs/PERF-REPORT.md and docs/INSTRUMENTS.md).

## 0.2 features

| # | Do this | Expect |
|---|---|---|
| 75 | Drag a photo of a person, pet or object, tap Shift, rest on More → **CUT** (Cut out). | `name (cut out).png` with a transparent background. macOS 13 shows no Cut out. |
| 76 | Convert anything with the wheel. | A result card appears by the pointer. Drag the file from it into Mail or Finder: the card goes away. **Copy** puts the file on the clipboard, **Show** opens Finder, **Undo** takes the result back, **Esc** closes the card, and a ring shows when it leaves by itself. Off: Settings → Output → "Show a result card by the pointer". |
| 77 | Drag a photo, tap Shift, hover **JPG**, then **Compress**. | A close-up appears beside the segment: left half as it is, right half re-encoded (JPG at your quality; Compress at 60). Off: Settings → Wheel → Before/after close-up. |
| 78 | Settings → Wheel → Wheel buttons: put Cut out at Top, Crop at Bottom right. | The next wheel has them there; Compress/Resize move under More. Picking a button already used swaps the two. "Back to the built-in buttons" restores. |
| 79 | Convert your 10th file (or 100 MB saved in all). | The panel says "✦ 10 files converted!", the icon pulses; Stats → Milestones shows it lit. |
| 80 | Settings → General → Updates. | Off by default. **Check now** says you have the newest version, or offers **Install and relaunch** (docs/UPDATES.md). After installing, the new version is running and your settings are the same. |
| 81 | On the website: Theme builder → choose a look → **Copy theme**. In the app: Settings → Appearance → **Paste theme**. | The wheel takes the accent, layout, sizes and fonts; nothing else changes. |
| 82 | Settings → Menu Bar → Layout Tabs, then Colours Automatic / Dark / Light / Match macOS (with the neon accent). | Every combination is readable: the frosted window, cards and text change together, live while the panel is open. Links and "Space saved" stay readable on light. |
| 83 | Build the website: `./scripts/build-website.sh`, open `website/public/index.html`. | A complete page with an icon; the Download button uses DOWNLOAD_URL (or the GitHub remote). |

## Folder prompts (0.5.1)

Run `scripts/folder-prompt-test.sh start` first (it needs a Debug build), and `finish` afterwards.

| # | Do this | Expect |
|---|---|---|
| F1 | Drag `one.jpg` from the test folder on the Desktop, tap Shift, hover JPG. | No prompt. The centre shows the file type's icon and the name; no "about … MB", no before/after close-up. |
| F2 | Drop it on PNG. | It converts, still with no prompt. The result card asks "Show your photos and files in the wheel?" and stays until you answer or close it. |
| F3 | Click **Show them**, then **Allow** in macOS's prompt (it says why). | The card says "Done". The next Desktop drag shows the picture, sizes and close-up. |
| F4 | In Downloads: convert a file, then click **No thanks**. | No prompt, and no question after the next conversion there. Settings → Wheel has the switch. |
| F5 | Settings → Wheel → Show your photos and files in the wheel: turn Documents on, then choose **Don't Allow**. | The switch goes back off, with a button to System Settings. |

## Gesture hint

Same setup: `scripts/folder-prompt-test.sh build`, then `start`, and `finish` afterwards.

| # | Do this | Expect |
|---|---|---|
| H1 | Drag a photo and rest for about half a second. | "Tap ⇧ to convert" appears beside the pointer, with no prompt from macOS. |
| H2 | Keep holding still for 2 seconds, then rest again in the same drag. | It goes, and doesn't come back in this drag. |
| H3 | Drag again, rest, then tap Shift. | The label goes as the wheel opens. |
| H4 | Drag a photo onto a Finder folder while the label shows, and drop. | The file moves as usual: the label is never in the way. |
| H5 | Drag a folder and rest. | No label. |
| H6 | Convert twice from the wheel, then drag and rest. | No label, ever again, until Settings → Gesture → Reset. |
