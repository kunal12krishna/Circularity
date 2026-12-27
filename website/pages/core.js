// Shared by the pages beside the home page. The rest of each page's script (nav, background grid,
// download buttons, tilt) is taken from index.html by scripts/build_site.py, so it exists once.
const sfx = { open() {}, tick() {}, drop() {}, cancel() {}, skin() {} }; // only the home page has sound
const SKINS = ["riso", "ink", "neon", "aqua", "ascii", "pixel", "glass", "win95", "blueprint", "news"];
const loadStyleFonts = (() => { let done = false; return () => {
  if (done) return; done = true;
  const l = document.createElement("link"); l.rel = "stylesheet"; l.href = "/* style-fonts */"; document.head.append(l);
}; })();
let pageStyle = "";
function setSkin(name, remember) {
  if (!SKINS.includes(name) || name === pageStyle) return;
  if (!["riso", "ink"].includes(name)) loadStyleFonts();
  const apply = () => {
    pageStyle = name; root.dataset.skin = name;
    $$("[data-skin-btn]").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.skinBtn === name)));
    if (remember) store.set("circularity-style-pick", name);
    dispatchEvent(new Event("resize")); // redraws the background grid
  };
  if (remember && document.startViewTransition && !reduceMotion) document.startViewTransition(apply); else apply();
}
const savedSkin = store.get("circularity-style-pick"), systemDark = matchMedia("(prefers-color-scheme: dark)");
setSkin(SKINS.includes(savedSkin) ? savedSkin : (systemDark.matches ? "ink" : "riso"));
systemDark.addEventListener?.("change", (e) => { if (!SKINS.includes(store.get("circularity-style-pick"))) setSkin(e.matches ? "ink" : "riso"); });
