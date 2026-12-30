// ---------- Shake pad ----------
(() => {
  const pad = $("#shakePad"), meter = $("#shakeMeter"), text = $("#shakeText");
  let samples = [], lastX = null, done = 0;
  pad.addEventListener("pointermove", (e) => {
    const now = performance.now();
    if (lastX !== null && Math.abs(e.clientX - lastX) > 2) samples.push({ t: now, dir: Math.sign(e.clientX - lastX) });
    lastX = e.clientX; samples = samples.filter((s) => now - s.t < 800);
    let rev = 0; for (let i = 1; i < samples.length; i++) if (samples[i].dir !== samples[i - 1].dir) rev++;
    meter.style.width = Math.min(100, rev / 4 * 100) + "%";
    if (rev >= 4 && now - done > 1200) { done = now; pad.classList.add("hit"); text.textContent = "wheel opened ✦"; sfx.open(); samples = [];
      setTimeout(() => { pad.classList.remove("hit"); text.textContent = "shake your pointer here ↔"; meter.style.width = "0"; }, 1100); }
  });
  pad.addEventListener("pointerleave", () => { lastX = null; samples = []; meter.style.width = "0"; });
  pad.addEventListener("keydown", (e) => {
    if (e.key !== "ArrowLeft" && e.key !== "ArrowRight") return;
    e.preventDefault();
    const r = pad.getBoundingClientRect(); lastX = lastX ?? r.left + r.width / 2;
    pad.dispatchEvent(new PointerEvent("pointermove", { clientX: lastX + (e.key === "ArrowRight" ? 30 : -30), bubbles: true }));
  });
})();

// ---------- Three wheels: keycaps (and the real keys) switch the wheel ----------
(() => {
  const sec = document.getElementById("wheels");
  if (!sec) return;
  const keys = [...sec.querySelectorAll(".wk-key")], panel = document.getElementById("wk-panel"), plate = document.getElementById("wkPlate"), img = document.getElementById("wkImg");
  const title = document.getElementById("wkTitle"), line = document.getElementById("wkLine"), chips = document.getElementById("wkChips");
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const W = {
    convert: { img: "assets/wheel-convert.jpg", alt: "The Convert wheel with keycaps above it, Convert lit: PNG, JPG, AVIF, Compress, Resize and More around a photo",
      title: "The format you need, at your pointer.",
      line: "Pictures, PDFs, documents, video and audio, each with the formats that make sense for it. Hover a button and the centre tells you how big the result will be.",
      chips: ["JPG", "PNG", "HEIC", "AVIF", "PDF", "DOCX", "MP4", "MOV", "GIF", "MP3", "M4A", "WAV", "FLAC"] },
    tools: { img: "assets/wheel-tools.jpg", alt: "The Tools wheel for a PDF, Tools lit: Compress, Fit, Text, Pages, Lock and More",
      title: "Change the file itself.",
      line: "Make it fit an email or WhatsApp, copy the text out of a screenshot, crop for Instagram or Stories around the subject, trim a video or change its speed, lock a PDF or reorder its pages.",
      chips: ["Make it fit", "Text", "Social 1:1 → 9:16", "OCR", "Compress", "Crop", "Resize", "Trim", "Speed", "Mute", "Pages", "Lock", "Split", "No GPS", "Cut out"] },
    actions: { img: "assets/wheel-actions.jpg", alt: "The Actions wheel for a folder, Actions lit: AirDrop, Copy, Zip, Path, Stash and More",
      title: "Do something with it.",
      line: "For any file or folder, even ones nothing can convert: send it, copy it, zip it, rename a whole batch, collect it in the Stash, or open its folder in Terminal.",
      chips: ["AirDrop", "Copy", "Zip", "Copy path", "Stash", "Rename", "Mail", "Terminal", "Move to", "Copy to", "Quick Look"] },
  };
  Object.values(W).forEach((w) => { const i = new Image(); i.src = w.img; }); // switch without a blank frame
  let current = "convert", swapTimer = 0;
  function select(name, focus) {
    if (!W[name]) return;
    keys.forEach((k) => {
      const on = k.dataset.wheel === name;
      k.setAttribute("aria-selected", String(on)); k.tabIndex = on ? 0 : -1;
      if (on) { panel.setAttribute("aria-labelledby", k.id); if (focus) k.focus(); }
    });
    if (name === current) return;
    current = name;
    const w = W[name];
    title.textContent = w.title; line.textContent = w.line;
    chips.innerHTML = w.chips.map((c) => `<li>${c}</li>`).join("");
    if (reduce) { img.src = w.img; img.alt = w.alt; return; }
    clearTimeout(swapTimer);
    plate.classList.add("swap");
    swapTimer = setTimeout(() => { img.src = w.img; img.alt = w.alt; plate.classList.remove("swap"); }, 170);
  }
  keys.forEach((k, i) => {
    k.addEventListener("click", () => select(k.dataset.wheel));
    k.addEventListener("keydown", (e) => {
      const d = { ArrowDown: 1, ArrowRight: 1, ArrowUp: -1, ArrowLeft: -1 }[e.key];
      if (d) { e.preventDefault(); select(keys[(i + d + keys.length) % keys.length].dataset.wheel, true); }
    });
  });
  // The real keys, only while this section is on screen (the hero and the demo use them too).
  let visible = false;
  new IntersectionObserver((es) => { visible = es[0].isIntersecting; }, { threshold: 0.35 }).observe(sec);
  const byKey = { Shift: "convert", Meta: "tools", Control: "actions" };
  addEventListener("keydown", (e) => {
    const name = byKey[e.key];
    if (!visible || !name || e.repeat || /^(INPUT|TEXTAREA|SELECT)$/.test(document.activeElement?.tagName || "")) return;
    select(name);
    const k = keys.find((x) => x.dataset.wheel === name);
    k?.classList.add("pressed");
  });
  addEventListener("keyup", (e) => { const name = byKey[e.key]; if (name) keys.find((x) => x.dataset.wheel === name)?.classList.remove("pressed"); });
  addEventListener("blur", () => keys.forEach((k) => k.classList.remove("pressed")));
})();

// ---------- Feature explorer: tabs that play by themselves ----------
(() => {
  const root = $("#explorer"), tabs = $$(".ex-tab", root), panels = $$(".ex-panel", root);
  const DUR = 7000; let current = 0, timer = 0, paused = document.documentElement.dataset.motion === "paused", visible = false;
  function show(i, focus) {
    current = (i + tabs.length) % tabs.length;
    tabs.forEach((t, k) => { const on = k === current; t.setAttribute("aria-selected", String(on)); t.tabIndex = on ? 0 : -1; $(".bar", t).classList.remove("run"); });
    panels.forEach((p, k) => { p.hidden = k !== current; p.classList.remove("enter"); });
    const panel = panels[current]; void panel.offsetWidth; panel.classList.add("enter");
    if (focus) tabs[current].focus();
    schedule();
  }
  function schedule() {
    clearTimeout(timer);
    if (reduceMotion || paused || !visible) return;
    const bar = $(".bar", tabs[current]); bar.style.setProperty("--dur", DUR + "ms"); void bar.offsetWidth; bar.classList.add("run");
    timer = setTimeout(() => show(current + 1), DUR);
  }
  tabs.forEach((t, k) => {
    t.addEventListener("click", () => { paused = true; show(k); });
    t.addEventListener("keydown", (e) => {
      const d = { ArrowRight: 1, ArrowLeft: -1, Home: -current, End: tabs.length - 1 - current }[e.key];
      if (d === undefined) return; e.preventDefault(); paused = true; show(current + d, true);
    });
  });
  root.addEventListener("pointerenter", () => { paused = true; clearTimeout(timer); $$(".bar", root).forEach((b) => b.classList.remove("run")); });
  root.addEventListener("focusin", () => { paused = true; clearTimeout(timer); });
  new IntersectionObserver((en) => { visible = en[0].isIntersecting; schedule(); }, { threshold: 0.35 }).observe(root);
})();

