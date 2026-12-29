#!/usr/bin/env python3
"""Builds website/public from the sources in website/. Run it through scripts/build-website.sh.

  index.html        the home page; also the one copy of the CSS, nav, footer and shared scripts
  pages/NAME.html   a page's sections, with its title and description in the first comment
  pages/NAME.css|js that page's own styles and script (optional)
  partials/*.html   pieces used in several places: <!-- include NAME --> or <!-- include NAME else OTHER -->

Everything about macOS's warning is in partials/unsigned-*.html: the three steps, the note, the panel
a Download click shows, the Homebrew line and the FAQ answer. Once the app is notarized, delete those
files: it all disappears, and the FAQ shows faq-updates.html instead (its wheel has six segments, so
it keeps six questions).

partials/checksum.html gets the SHA-256 from the signed update feed, which must match the disk image.
"""
import hashlib, json, os, pathlib, re, sys

# The donation page. While this is empty, "Notarizing costs $99 a year. Help remove this warning"
# (partials/unsigned-donate.html) isn't on the site at all.
DONATE_URL = os.environ.get("DONATE_URL", "")

SITE = "https://circularity.pages.dev"
url, size = sys.argv[1], sys.argv[2]  # size: the disk image's bytes
app_size = sys.argv[3] if len(sys.argv) > 3 else ""  # the installed app's bytes
web = pathlib.Path("website"); out = web / "public"
read = lambda p: p.read_text(encoding="utf-8")

def include(text):
    def piece(m):
        for name in (m[1], m[2]):
            f = web / "partials" / f"{name}.html"
            if name == "unsigned-donate" and not DONATE_URL:
                return ""
            if name and f.exists():
                return include(read(f)).rstrip()
        return ""
    return re.sub(r"<!-- include ([\w-]+)(?: else ([\w-]+))? -->", piece, text)

src = include(read(web / "index.html"))
cut = src.index("</style>") + len("</style>")
head, body = src[:cut], src[cut:]
head = head.replace('<meta name="claude:viewport-fit-sides" content="cover">\n', "")
head = re.sub(r"<title>.*?</title>\n", "", head)

def between(text, a, b):
    i = text.index(a); return text[i:text.index(b, i + len(a))]
def block(name):  # one "// ---------- name" block of the home page's script
    return between(body, f"// ---------- {name}", "\n// ---------- ")

feed, dmg = out / "appcast.json", pathlib.Path("dist/Circularity.dmg")
sha = json.loads(read(feed)).get("sha256", "") if feed.exists() else ""
if sha and dmg.exists() and hashlib.sha256(dmg.read_bytes()).hexdigest() != sha:
    sys.exit("build_site.py: dist/Circularity.dmg isn't the disk image in the update feed, so its checksum would be wrong.")

def finish(b):
    b = b.replace("DONATE_URL\"", f'{DONATE_URL}"')
    b = b.replace("<code>SHA256</code>", f"<code>{sha}</code>") if sha and url else re.sub(r'<div class="sum">.*?</div>\n?', "", b)
    b = b.replace('const DOWNLOAD_URL = "";', f'const DOWNLOAD_URL = "{url}";')
    if url:  # the buttons download even without JavaScript
        b = re.sub(r'(<a class="btn primary dl"[^>]*?href=")[^"]*"', lambda m: f'{m[1]}{url}"', b)
    if size:  # as Finder shows it (decimal megabytes), from the real disk image
        b = re.sub(r'(<span id="dmgSize">)[^<]*(</span>)', lambda m: f"{m[1]} · {int(size) / 1e6:.1f} MB download{m[2]}", b)
    if size and app_size:
        b = re.sub(r'(<span id="appSize">)[^<]*(</span>)', lambda m: f"{m[1]} It's {int(size) / 1e6:.1f} MB to download and takes up {int(app_size) / 1e6:.1f} MB once installed.{m[2]}", b)
    return b

def write(name, title, description, head, body):
    path = "/" if name == "index" else f"/{name}"
    (out / f"{name}.html").write_text(f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>{title}</title>
<meta name="description" content="{description}">
<link rel="canonical" href="{SITE}{path}">
<meta property="og:title" content="{title}">
<meta property="og:description" content="{description}">
<meta property="og:type" content="website">
<meta property="og:url" content="{SITE}{path}">
<meta property="og:image" content="{SITE}/assets/social-preview.jpg">
<meta name="twitter:card" content="summary_large_image">
<meta name="theme-color" content="#0B0D11">
<link rel="icon" href="favicon.png" sizes="96x96" type="image/png">
<link rel="icon" href="favicon.svg" type="image/svg+xml">
<style>:root{{padding-top:env(safe-area-inset-top,0px);padding-bottom:env(safe-area-inset-bottom,0px)}}body{{margin:0}}img{{max-width:100%}}[hidden]{{display:none!important}}</style>
{head}
</head>
<body>
{finish(body).strip()}
</body>
</html>
""", encoding="utf-8")

write("index", "Circularity: convert files mid-drag on your Mac",
      "Free Mac file converter. Drag a file, tap Shift, drop it on a format. The new file lands next to the original. Try it in your browser.", head, body)

# The other pages: same head, nav, footer and shared script, their own sections.
skin = between(body, "<script>try", "</script>") + "</script>"
nav = between(body, '<header class="nav"', "</header>") + "</header>"
nav = nav.replace('href="#', 'href="/#')
nav = re.sub(r'<div class="status".*?</div>\s*', "", nav, count=1, flags=re.S)
nav = re.sub(r'<button class="icon-btn" id="soundBtn".*?</button>', "", nav, count=1, flags=re.S)
footer = between(body, '<footer class="wrap">', "</footer>") + "</footer>"
helpers = between(body, 'const DOWNLOAD_URL = "";', "// ---------- Sound")
shared = "\n".join(block(n) for n in ("Install bits", "Kinetic grid", "Nav:", "Polish:"))
fonts = re.search(r'https://fonts\.googleapis\.com/css2[^"]+', body)[0]
core = read(web / "pages/core.js").replace("/* style-fonts */", fonts)

names = ["index"]
for page in sorted((web / "pages").glob("*.html")):
    name, text = page.stem, include(read(page))
    title, description = re.search(r"<!-- title: (.*?)\ndescription: (.*?) -->", text, re.S).groups()
    part = lambda ext: read(page.with_suffix(ext)) if page.with_suffix(ext).exists() else ""
    page_nav = nav.replace(f'href="/{name}"', f'href="/{name}" aria-current="page"')
    if name == "customize":
        page_nav = page_nav.replace('<div class="right">', '<div class="right">\n' + read(web / "partials/style-menu.html"), 1)
    page_head = head.replace("/* @page-css:", part(".css") + "\n/* @page-css:")
    write(name, title, description, page_head, f"""{skin}
<a class="skip" href="#top">Skip to the content</a>
<canvas id="kgrid" aria-hidden="true"></canvas>
<div class="blobs" aria-hidden="true"><i></i><i></i><i></i></div>
{page_nav}
<main id="top">
{text[text.index("-->") + 3:].strip()}
{footer}
</main>
{include("<!-- include unsigned-panel -->")}
<div class="toast" id="toast" role="status"></div>
<div class="sr-only" id="sr" aria-live="polite"></div>
<script>
(() => {{
"use strict";
{helpers}
{core}
{part(".js")}
{shared}
}})();
</script>""")
    names.append(name)

pages = ["/"] + [f"/{n}" for n in names[1:]] + ["/studio"]
(out / "sitemap.xml").write_text('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
    + "".join(f"  <url><loc>{SITE}{p}</loc></url>\n" for p in pages) + "</urlset>\n", encoding="utf-8")
(out / "robots.txt").write_text(f"User-agent: *\nAllow: /\n\nSitemap: {SITE}/sitemap.xml\n", encoding="utf-8")
for icon in ("favicon.svg", "favicon.png"):  # the app icon's small version; the PNG is for browsers without SVG icons
    (out / icon).write_bytes((web / icon).read_bytes())
print("website/public:", ", ".join(n + ".html" for n in names), "(download:", url or "coming soon", ")")
