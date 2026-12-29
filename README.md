<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/media/header-dark.svg">
    <img src="docs/media/header.svg" height="80" alt="Circularity">
  </picture>
</p>

<h3 align="center">Drag a file. Tap a key. Done.</h3>

<p align="center">
  A free, open-source file converter for the Mac that lives under your pointer.<br>
  HEIC → JPG, video → MP3 or GIF, shrink a PDF for email, pull text out of a screenshot,<br>
  without opening an app, uploading anything, or leaving the window you're in.
</p>

<p align="center">
  <a href="https://github.com/kunal12krishna/Circularity/releases/latest/download/Circularity.dmg"><b>⬇︎ Download for macOS</b></a> ·
  <a href="https://circularity.pages.dev/"><b>Website</b></a> ·
  <a href="https://circularity.pages.dev/studio.html"><b>Wheel Studio</b></a> ·
  <a href="#-everything-it-does"><b>Features</b></a>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-green.svg" alt="MIT License"></a>
  <a href="https://circularity.pages.dev/"><img src="https://img.shields.io/badge/macOS-13%2B-black?logo=apple" alt="macOS 13+"></a>
  <a href="https://github.com/kunal12krishna/Circularity/releases"><img src="https://badgen.net/github/release/kunal12krishna/Circularity?label=Latest&color=FF4FA0" alt="Latest release"></a>
  <a href="https://github.com/kunal12krishna/Circularity/releases"><img src="https://img.shields.io/github/downloads/kunal12krishna/Circularity/total?label=Downloads&color=FF4FA0" alt="Downloads"></a>
  <img src="https://img.shields.io/badge/uploads-zero-2F5BFF" alt="Zero uploads">
</p>

https://github.com/user-attachments/assets/4f4269fa-3344-4971-a43e-e9da8716bad0

<p align="center">
  23 seconds, with sound. <a href="https://circularity.pages.dev">Or try the real wheel in your browser.</a>
</p>

---

## The idea

You're dragging a photo into an email and it's a 9 MB HEIC. Normally that's: open an app, export,
pick a format, find the file, drag again. Or worse: a converter website full of ads that wants your
file first.

With Circularity you just **tap a key while you're still dragging**. A wheel opens around your
pointer. Let go on what you want, and the new file appears next to the original, ready to drop
wherever you were going.

There are **three wheels**, one per key, and keycaps above the wheel always show which is which:

<p align="center">
  <img src="docs/media/three-wheels.png" width="900" alt="The three wheels side by side: Convert (PNG, JPG, AVIF, Resize, Compress, More), Tools (Compress, Fit, Text, Pages, Lock, More) and Actions (AirDrop, Copy, Zip, Path, Stash, More)">
</p>

| Key | Wheel | For |
| :-: | --- | --- |
| **⇧ Shift** | **Convert** | Formats: JPG, PNG, HEIC, AVIF, PDF, MP4, MOV, GIF, MP3, M4A, WAV, FLAC… |
| **⌘ Command** | **Tools** | Compress, **Make it fit**, **Text from anything**, **Crop for social**, Resize, Trim, Speed, Pages, Lock… |
| **⌃ Control** | **Actions** | AirDrop, Copy, Zip, Copy path, **Stash**, **Rename**, Mail, Terminal, Move to… *(works on folders too)* |

Tap another key while the wheel is open and it switches in place. Every key can be changed or
turned off in Settings. New to it? Rest for a moment while you drag and a small label says which key to tap.

<p align="center">
  <img src="docs/media/hero.gif" width="460" alt="The Circularity wheel: Convert opens on Shift, Tools on Command, Actions on Control; the keycaps above the wheel light up as it switches">
</p>

## Why not just use a website?

| | Online converters | Opening an app | **Circularity** |
| --- | :-: | :-: | :-: |
| Your file stays on your Mac | ✗ | ✓ | **✓** |
| No account, no ads, no file-size limit | ✗ | ✓ | **✓** |
| Works mid-drag, in any app | ✗ | ✗ | **✓** |
| Images, PDFs, Office, video *and* audio | some | rarely all | **✓** |
| "Make this fit in an email" in one step | ✗ | ✗ | **✓** |
| Free and open source | sometimes | sometimes | **✓** |

## ✦ Everything it does

### 🎯 Make it fit
Tell it where the file is going (**Email 25 MB, WhatsApp 16 MB, Discord 10 MB, a web form 5 MB,
or any size**) and it finds the *smallest change* that gets under the limit. Photos get a lower
quality first and shrink only if they must; videos get a lower bit rate and size; PDFs and Office
files get smaller pictures inside. Several files can share one limit, like one email with five
attachments. Photos come out as JPG (PNG if they're see-through), so they open on anyone's computer.

<p align="center"><img src="docs/media/dialog-fit.png" width="420" alt="Make it fit: Email 25 MB, WhatsApp 16 MB, Discord 10 MB, Web form 5 MB, Strict 2 MB"></p>

### 🔤 Text from anything
**Tools → Text** reads the words in a screenshot, a photo of a sign or a scanned PDF and puts them on
your clipboard. **OCR** makes a scanned PDF searchable and selectable. It all runs on Apple's
on-device text recognition, in the languages your Mac uses.

### 📐 Crop for social
One tap gives you **1:1, 4:5, 16:9 and 9:16**, each as big as the picture allows and framed around
the subject. Apple's on-device saliency finds what draws the eye, so the person or the product stays
in the shot. Pick one shape or all four; you see each crop before you make it.

### 🎬 Video and audio
MOV ↔ MP4 ↔ M4V in seconds (no re-encoding when the codecs allow it), **video → MP3**, **video → GIF**,
the sound as M4A / WAV / AIFF / FLAC, **Trim** with the same handles as QuickTime, **Compress** to HEVC
(HDR stays HDR), **Speed** from 0.25× to 4× with voices keeping their pitch, **Mute**, and **Join**
several clips into one. Hover a button and the wheel tells you roughly how big the result will be;
hover GIF and a preview plays in the middle.

### 📄 PDFs
Pages to images, the text as a TXT file, compress (every page checked against the original), resize to A4/Letter, crop,
combine, **split** into one PDF per page, **lock with a password or unlock**, and **Pages**:
drag to reorder, turn or remove pages, then save a copy.

<p align="center"><img src="docs/media/dialog-pages.png" width="420" alt="The Pages editor: page thumbnails to reorder, turn or remove"></p>

### 🖼 Images
PNG, JPG, HEIC, AVIF, TIFF, GIF, BMP and WebP (where macOS can write it). Compress by quality or to
a target size, resize, crop with ratio locks, combine into a PDF, **remove the background**
(macOS 14+), and **strip location data** before you share. Hover JPG or HEIC to see a before/after
close-up of your own photo.

### 📑 Word, Excel, PowerPoint and text
DOCX, DOC, RTF, ODT, XLSX, XLS, ODS, CSV, PPTX, PPT and ODP → PDF with nothing extra installed. Word files
keep their pictures, headings, lists, tables, page breaks and paper size.
**Compress** resamples the pictures inside, like Office's own *Compress Pictures*.

**Markdown, HTML and plain text** become PDFs too, and turn into each other: Markdown to HTML, HTML to Word,
plain text to Word or HTML.

### ⚡ Actions, for any file or folder
AirDrop, Copy (pastes as a file in Finder and as a picture in chats), **Zip** (clean archives,
no `__MACOSX` clutter), Copy path, **Stash** (collect files from different folders, then drag them all
out at once), **Rename** (a pattern like `Trip {n}` or `{date} {name}`, or find and replace, with a live
preview, and nothing touched if a name would clash), Mail, open in Terminal, Move to…, Copy to…,
Quick Look, Show in Finder.

<p align="center">
  <img src="docs/media/card-result.png" width="300" alt="The result card: the new file, how much smaller it got, Copy, Show and Undo">
  &nbsp;
  <img src="docs/media/card-stash.png" width="300" alt="The Stash: files collected from several places, ready to drag out together">
</p>

### ↩︎ The result card, and Undo for everything
After each job a small card floats by your pointer: drag the result straight into Mail or Slack, see
how much smaller it got, or **Undo** it. **Esc** closes it, and a ring shows when it'll leave on its own.
Undo also works later from the menu bar panel. It brings back an original that went to the Trash
and moves files back where they came from.

### 🎨 Make it yours
Three layouts (**Halo**, **Ring**, **Orbit**), built-in themes, and the
[**Wheel Studio**](https://circularity.pages.dev/studio.html): design a wheel in your browser,
click *Copy for the app*, paste it into Settings → Appearance.

<p align="center">
  <img src="docs/media/layout-ring.png" width="300" alt="The Ring layout">
  &nbsp;
  <img src="docs/media/layout-orbit.png" width="300" alt="The Orbit layout">
</p>

<details>
<summary><b>And a few more things</b></summary>

- **Shake to open**: shake the pointer mid-drag instead of tapping a key.
- **⌃⌥C** or Finder's **Quick Actions → Convert with Circularity** opens the wheel on selected files.
- **⌃⌥V** converts the image or PDF on your clipboard and puts the result back.
- **Watch folders**: every new screenshot becomes a JPG, automatically.
- **Your own buttons**: tick "Also add this as a button" in Resize or Compress.
- **⌘K** in the menu bar panel: type `webp`, `< 2mb`, `1920w`, `mp4` or `no gps`.
- Milestones, sounds and haptics, and a full Settings window with live preview.

</details>

## 🔒 Privacy is the point

**Your files never leave your Mac.** No uploads, no account, no analytics.

- Needs **no Accessibility, Input Monitoring or Screen Recording permission**. Dropping a
  file on the wheel is all it takes to convert it. If you choose to see your photos and files in the wheel
  while you drag, macOS asks first, once for each folder like Desktop, Documents or Downloads.
- Converts with Apple's own frameworks (ImageIO, PDFKit, AVFoundation, Vision, WebKit,
  `textutil`, Quick Look's Office engine), plus the LAME encoder for MP3, built in. No FFmpeg,
  nothing downloaded.
- Goes online for one thing only, **updates**, which are **off unless you turn them on**. Then it
  checks once a day and installs in one click, and only an update signed with Circularity's release
  key will install ([how](docs/UPDATES.md)).
- At rest it uses about 0.03 % CPU and 15 MB of memory ([measured on 0.6.0](docs/PERF-REPORT.md)), and
  it sleeps until you drag a file.

## ⬇︎ Install

Get **[Circularity.dmg](https://github.com/kunal12krishna/Circularity/releases/latest/download/Circularity.dmg)**,
open it and drag Circularity to Applications. macOS 13 Ventura or later, Apple silicon and Intel.
It's a **4.6 MB** download and takes up **9.7 MB** once installed. (GitHub's release page says 4.41 MB for the
same file, because it counts in units of 1,048,576 bytes.)

Or with [Homebrew](https://brew.sh):

```bash
brew install --cask kunal12krishna/tap/circularity
```

Homebrew installs the same app, so you'll see the same macOS warning either way.

### Opening it the first time

macOS will show a warning, because Circularity isn't notarized by Apple yet. Notarizing means Apple scans
the app first, and that needs a paid developer account. All of the code is here if you want to check it yourself.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/media/open-steps-dark.svg">
    <img src="docs/media/open-steps.svg" width="760" alt="1: the macOS warning, with Done clicked. 2: Privacy & Security in System Settings, scrolled down. 3: the line saying Circularity was blocked, with Open Anyway clicked.">
  </picture>
</p>

1. Open Circularity. When macOS warns you, click **Done**, not **Move to Trash**.
2. Open **System Settings → Privacy & Security** and scroll down.
3. Click **Open Anyway**. macOS asks you to confirm, then Circularity opens.

**On macOS 13 or 14:** right-click Circularity in Applications, choose **Open**, then **Open** again.

Don't see **Open Anyway**? Open Circularity once more, then look again: macOS shows that button for about an hour.

**Stuck?** [Tell me where](https://github.com/kunal12krishna/Circularity/issues/new?template=install-help.yml): three quick questions, no personal details.

The warning comes back after `brew upgrade` or a new download, because macOS treats each version as a new app.
Updating from inside Circularity (**Settings → General → Updates**) doesn't bring it back.

Once it's open, it lives in the menu bar. A short welcome and a hands-on tutorial teach the three wheels with a
practice picture, and from 0.5 on it can keep itself up to date.

## FAQ

<details>
<summary><b>Does it replace my original?</b></summary>
Never, unless you switch on "Move the original to the Trash". Results are saved next to the
original as <code>photo.jpg</code>, <code>photo (compressed).jpg</code>, <code>clip (trimmed).mp4</code>…
and a half-finished file is never left behind.
</details>

<details>
<summary><b>Why does macOS warn me?</b></summary>
macOS will show a warning, because Circularity isn't notarized by Apple yet. Click <b>Done</b>, not
<b>Move to Trash</b>, then follow <a href="#opening-it-the-first-time">these three steps</a>. It's the same with Homebrew.
</details>

<details>
<summary><b>Will ⌘ or ⇧ interfere with normal Finder drags?</b></summary>
No. A key you're already holding when the drag starts (Finder's ⌘-drag to move, say) is ignored until
you let go and tap it again. You can change every key, add a delay, or exclude apps.
</details>

<details>
<summary><b>Why does the wheel show a plain icon instead of my photo?</b></summary>
macOS protects folders like Desktop, Documents and Downloads, so Circularity doesn't open a file there until
you drop it. After your first conversion the result card asks <b>"Show your photos and files in the wheel?"</b>
Click <b>Show them</b> and macOS asks once for that folder. You can change your mind in Settings → Wheel.
Converting works either way.
</details>

<details>
<summary><b>How do I get new versions?</b></summary>
Turn on <b>Settings → General → Updates</b> (or "Keep it up to date" in the welcome). Circularity checks
once a day, and <b>Install and relaunch</b> updates it in place. Every update is checked against a
signature before anything is replaced. Or download the newest DMG here any time.
</details>

<details>
<summary><b>Which video formats?</b></summary>
It reads whatever macOS can play (MOV, MP4, M4V, 3GP, MP3, M4A, WAV, AIFF, FLAC…) and writes MP4,
MOV, M4V, GIF, MP3, M4A, WAV, AIFF and FLAC. It doesn't bundle FFmpeg, so it can't write WebM, MKV or OGG.
</details>

<details>
<summary><b>Is it really free?</b></summary>
Yes, MIT-licensed, no trial, no account. If it saves you a trip to a converter website,
<b>a ⭐ helps other people find it</b>.
</details>

## Known limits

- **Not notarized yet**: macOS warns you the first time, until there's a Developer ID release
  ([how to open it](#opening-it-the-first-time)).
- **Excel and PowerPoint → PDF** use macOS's built-in Office engine: a PDF looks like the file's
  Quick Look preview, so on busy slides a shape can be missing. Password-protected Office files can't
  be opened.
- **WebP** is offered only where macOS can write it; **Cut out** needs macOS 14.

## Contributing

Bug reports and ideas are very welcome: [open an issue](https://github.com/kunal12krishna/Circularity/issues).
"It would be nice if…" counts. To build it yourself, see
**[docs/DEVELOPMENT.md](docs/DEVELOPMENT.md)**:

```sh
brew install xcodegen create-dmg
scripts/bootstrap.sh && open Circularity.xcodeproj
```

## Where the idea came from

Circularity for Mac wouldn't exist without
[Circularity for Windows](https://github.com/AtharvGogia/Circularity-for-Windows) by Atharv Gogia
(MIT), which pops a wheel of formats up mid-drag on Windows, and without
[Tangerine](https://tangerineformac.com/) by LEAP STUDIO, where the idea of converting a file right
at your cursor started. Circularity is written from scratch in Swift, with no code or assets copied,
but the idea is theirs and the credit belongs to them. The Tangerine theme follows the Tangerine
design by LEAP STUDIO.

## Star history

<a href="https://star-history.com/#kunal12krishna/Circularity&Date">
  <img src="https://api.star-history.com/svg?repos=kunal12krishna/Circularity&type=Date" width="600" alt="Star history">
</a>

---

<p align="center">
  Made by <a href="https://github.com/kunal12krishna"><b>Kunal Krishna</b></a> · <a href="LICENSE">MIT</a> ·
  MP3 by <a href="https://lame.sourceforge.io/">LAME</a> (<a href="THIRD-PARTY-NOTICES.md">notices</a>)<br>
  <sub>If Circularity saved you a few minutes, star the repo. It's the best way to help.</sub>
</p>
