# Third-party notices

## Code shipped in the app

**LAME 4.1**, the MP3 encoder: <https://lame.sourceforge.io/>. Copyright © the LAME
project. GNU Library General Public License, version 2 or later: the text is in
`ThirdParty/lame/COPYING` and inside the app (`Contents/Resources/LAME-LICENSE.txt`).
The encoder is unmodified and its source is in `ThirdParty/lame`:
<https://github.com/kunal12krishna/Circularity/tree/main/ThirdParty/lame>. It's built as its own
library, so you can swap in another version and build the app again.

Everything else is written from scratch in Swift and uses only frameworks
that come with macOS (AppKit, SwiftUI, Core Animation, ImageIO, PDFKit,
Quartz, WebKit, UniformTypeIdentifiers, ServiceManagement,
UserNotifications, Charts, WidgetKit) and the `textutil`,
`qlmanage` (Quick Look's Office engine) and `ditto` tools that ship with macOS. The sounds are macOS system sounds, played by name.

## Inspiration (no code or assets copied)

- **Circularity for Windows** by Atharv Gogia — MIT licence. The idea of a
  radial file-conversion menu during a drag.
- **Tangerine** by LEAP STUDIO — the visual direction of the Tangerine theme.

## Build tools (not distributed with the app)

- **XcodeGen** — MIT licence, generates the Xcode project.
- **create-dmg** — MIT licence, builds the disk image.
