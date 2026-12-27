$$("[data-skin-btn]").forEach((b) => b.addEventListener("click", () => setSkin(b.dataset.skinBtn, true)));
loadStyleFonts(); // every style is about to be seen

// ---------- Style menu (all page styles) ----------
(() => {
  const btn = $("#styleBtn"), pop = $("#stylePop");
  const close = (focus) => { pop.hidden = true; btn.setAttribute("aria-expanded", "false"); if (focus) btn.focus(); };
  btn.addEventListener("click", () => {
    const open = pop.hidden; pop.hidden = !open; btn.setAttribute("aria-expanded", String(open));
    if (open) ($(".style-opt[aria-pressed='true']", pop) || $(".style-opt", pop)).focus();
  });
  pop.addEventListener("click", (e) => { if (e.target.closest(".style-opt")) close(true); });
  pop.addEventListener("keydown", (e) => {
    const opts = $$(".style-opt", pop), i = opts.indexOf(document.activeElement);
    if (e.key === "Escape") { e.stopPropagation(); close(true); }
    if (e.key === "ArrowDown" || e.key === "ArrowUp") { e.preventDefault(); opts[(i + (e.key === "ArrowDown" ? 1 : opts.length - 1)) % opts.length].focus(); }
  });
  document.addEventListener("pointerdown", (e) => { if (!pop.hidden && !e.target.closest(".style-menu")) close(false); });
})();

