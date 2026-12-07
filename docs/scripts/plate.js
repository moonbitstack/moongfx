/* The plate's instrument layer: theme, language, ruled edges, the curve motif,
   and the rasterised wordmark. No build step; every page shares this file. */
(() => {
  const root = document.documentElement;

  /* ---- scope: one load in twenty ------------------------------------------
     Decided here, at parse time, because the workbench is an inline module that
     draws as soon as it runs and asks this class which tube it is on. The roll
     happens per load until it lands, stays for the session once it has, and an
     explicit exit keeps it away until the tab is closed. `?scope=1` and
     `?scope=0` exist so the mode can be shown and a capture is not a coin toss. */
  const SCOPE_KEY = "plate-scope";

  const rollScope = () => {
    const forced = new URLSearchParams(location.search).get("scope");
    if (forced === "1") return true;
    if (forced === "0") return false;
    const kept = sessionStorage.getItem(SCOPE_KEY);
    if (kept === "off") return false;
    if (kept === "on") return true;
    const hit = Math.random() < 0.05;
    if (hit) sessionStorage.setItem(SCOPE_KEY, "on");
    return hit;
  };

  const scoped = rollScope();
  if (scoped) root.classList.add("egg");
  const THEME_KEY = "moongfx_theme";
  const TZ_KEY = "moongfx_tz";
  const LANG_KEY = "moongfx_lang";
  const reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  /* ---- theme ---- */

  const detectLang = () => {
    const saved = sessionStorage.getItem(LANG_KEY);
    if (saved === "zh" || saved === "en") return saved;
    const primary = String(
      (navigator.languages && navigator.languages[0]) || navigator.language || ""
    ).toLowerCase();
    if (primary.startsWith("zh")) return "zh";
    return "en";
  };

  const defaultTz = () => {
    try {
      return Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC";
    } catch (_) {
      return "UTC";
    }
  };

  const hourIn = (tz) => {
    try {
      const parts = new Intl.DateTimeFormat("en-GB", {
        hour: "numeric",
        hour12: false,
        timeZone: tz,
      }).formatToParts(new Date());
      const h = parts.find((p) => p.type === "hour");
      return h ? Number(h.value) % 24 : new Date().getHours();
    } catch (_) {
      return new Date().getHours();
    }
  };

  const resolveTheme = (mode, tz) => {
    if (mode === "light" || mode === "dark") return mode;
    if (mode === "scheduled") {
      const h = hourIn(tz);
      return h >= 7 && h < 19 ? "light" : "dark";
    }
    return window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches
      ? "dark"
      : "light";
  };

  const params = new URLSearchParams(location.search);
  const mode0 = params.get("theme") || sessionStorage.getItem(THEME_KEY) || "system";
  const lang0 = params.get("lang") || detectLang();
  root.dataset.themeMode = mode0;
  root.dataset.resolvedTheme = resolveTheme(mode0, sessionStorage.getItem(TZ_KEY) || defaultTz());
  root.dataset.lang = lang0;
  root.lang = lang0 === "zh" ? "zh-CN" : "en";

  const applyTheme = (mode, persist) => {
    if (persist) sessionStorage.setItem(THEME_KEY, mode);
    const tz = sessionStorage.getItem(TZ_KEY) || defaultTz();
    const resolved = resolveTheme(mode, tz);
    root.dataset.themeMode = mode;
    root.dataset.resolvedTheme = resolved;
    document.querySelectorAll("[data-theme-opt]").forEach((b) => {
      b.setAttribute("aria-pressed", String(b.dataset.themeOpt === mode));
    });
    const names = {
      en: { system: "Auto", light: "Proof", dark: "Cathode", scheduled: "Timed" },
      zh: { system: "随系统", light: "光学底稿", dark: "阴极栅格", scheduled: "定时" },
    };
    const lbl = document.getElementById("theme-label");
    if (lbl) lbl.textContent = (names[root.dataset.lang] || names.en)[mode] || "Auto";
    if (typeof window.onPlateTheme === "function") window.onPlateTheme(resolved);
  };

  const applyLang = (lang, persist) => {
    if (persist) sessionStorage.setItem(LANG_KEY, lang);
    root.dataset.lang = lang;
    root.lang = lang === "zh" ? "zh-CN" : "en";
    document.querySelectorAll("[data-en][data-zh]").forEach((el) => {
      el.textContent = lang === "zh" ? el.dataset.zh : el.dataset.en;
    });
    document.querySelectorAll("[data-en-html][data-zh-html]").forEach((el) => {
      el.innerHTML = lang === "zh" ? el.dataset.zhHtml : el.dataset.enHtml;
    });
    document.querySelectorAll("[data-ph-en][data-ph-zh]").forEach((el) => {
      el.setAttribute("placeholder", lang === "zh" ? el.dataset.phZh : el.dataset.phEn);
    });
    document.querySelectorAll("[data-word-en][data-word-zh]").forEach((el) => {
      el.dataset.word = lang === "zh" ? el.dataset.wordZh : el.dataset.wordEn;
    });
    const btn = document.getElementById("lang-toggle");
    if (btn) btn.textContent = lang === "zh" ? "EN" : "中";
    applyTheme(root.dataset.themeMode || "system", false);
    if (typeof window.onPlateLang === "function") window.onPlateLang(lang);
  };

  /* ---- ruled edges: a scanline silhouette in place of a straight rule ---- */

  const makeRng = (seed) => {
    let s = 2166136261;
    for (let i = 0; i < seed.length; i++) {
      s ^= seed.charCodeAt(i);
      s = Math.imul(s, 16777619);
    }
    return () => {
      s ^= s << 13;
      s ^= s >>> 17;
      s ^= s << 5;
      return ((s >>> 0) % 1000) / 1000;
    };
  };

  const stepEdge = (host) => {
    const rnd = makeRng(host.dataset.step || "raster");
    const w = 600;
    const h = 7;
    let x = 0;
    let level = 3;
    let d = `M0 ${h}`;
    while (x < w) {
      const run = 7 + Math.floor(rnd() * 13);
      x = Math.min(w, x + run);
      const next = 2 + Math.floor(rnd() * 4);
      level = next === level ? Math.min(6, level + 1) : next;
      d += `H${x}V${level}`;
    }
    d += `H${w}V${h}Z`;
    const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    svg.setAttribute("viewBox", `0 0 ${w} ${h}`);
    svg.setAttribute("preserveAspectRatio", "none");
    svg.setAttribute("aria-hidden", "true");
    const path = document.createElementNS("http://www.w3.org/2000/svg", "path");
    path.setAttribute("d", d);
    path.setAttribute("fill", "currentColor");
    svg.appendChild(path);
    host.appendChild(svg);
  };

  /* ---- the motif: one cubic that gives up its smoothness for cells ---- */

  const css = (name) => getComputedStyle(root).getPropertyValue(name).trim();

  const mix = (a, b, t) => {
    const pa = [1, 3, 5].map((i) => parseInt(a.slice(i, i + 2), 16));
    const pb = [1, 3, 5].map((i) => parseInt(b.slice(i, i + 2), 16));
    const c = pa.map((v, i) => Math.round(v + (pb[i] - v) * t));
    return `rgb(${c[0]} ${c[1]} ${c[2]})`;
  };

  const cubic = (p, t) => {
    const m = 1 - t;
    return [
      m * m * m * p[0][0] + 3 * m * m * t * p[1][0] + 3 * m * t * t * p[2][0] + t * t * t * p[3][0],
      m * m * m * p[0][1] + 3 * m * m * t * p[1][1] + 3 * m * t * t * p[2][1] + t * t * t * p[3][1],
    ];
  };

  let motifCell = 12;

  const drawMotif = (animate = true) => {
    const svg = document.getElementById("motif");
    if (!svg) return;
    svg.replaceChildren();
    const NS = "http://www.w3.org/2000/svg";
    const add = (tag, attrs) => {
      const el = document.createElementNS(NS, tag);
      for (const k in attrs) el.setAttribute(k, attrs[k]);
      svg.appendChild(el);
      return el;
    };
    const W = 1200;
    const H = 360;
    svg.setAttribute("viewBox", `0 0 ${W} ${H}`);
    const ink = css("--ink-3");
    const rule = css("--rule");
    const vector = css("--vector");
    const raster = css("--raster");
    const amber = css("--handle");

    // the ruled field
    [72, 180, 288].forEach((y, i) => {
      add("line", {
        x1: 0,
        y1: y + 0.5,
        x2: W,
        y2: y + 0.5,
        stroke: rule,
        "stroke-width": 0.6,
        "stroke-dasharray": i === 1 ? "1 5" : "0",
        opacity: i === 1 ? 1 : 0.8,
      });
    });
    for (let x = 0; x <= W; x += 40) {
      const major = x % 200 === 0;
      add("line", {
        x1: x + 0.5,
        y1: H - (major ? 14 : 6),
        x2: x + 0.5,
        y2: H,
        stroke: rule,
        "stroke-width": major ? 0.8 : 0.5,
        opacity: major ? 0.9 : 0.55,
      });
      if (major && x % 400 === 0) {
        add("text", {
          x: x + 6,
          y: H - 18,
          fill: ink,
          "font-family": "IBM Plex Mono, monospace",
          "font-size": 9,
          "letter-spacing": "0.12em",
        }).textContent = String(x).padStart(4, "0");
      }
    }

    const P = [
      [54, 302],
      [280, 352],
      [640, 26],
      [1150, 96],
    ];
    const tb = 0.42;

    // the exact curve: solid while it is still a curve, ghost after the handover
    const smooth = [];
    for (let i = 0; i <= 160; i++) smooth.push(cubic(P, (tb * i) / 160));
    add("polyline", {
      points: smooth.map((p) => `${p[0].toFixed(1)},${p[1].toFixed(1)}`).join(" "),
      fill: "none",
      stroke: vector,
      "stroke-width": 1.8,
      "stroke-linejoin": "round",
      "stroke-linecap": "round",
    });
    const tail = [];
    for (let i = 0; i <= 160; i++) tail.push(cubic(P, tb + ((1 - tb) * i) / 160));
    add("polyline", {
      points: tail.map((p) => `${p[0].toFixed(1)},${p[1].toFixed(1)}`).join(" "),
      fill: "none",
      stroke: vector,
      "stroke-width": 0.8,
      "stroke-dasharray": "2 4",
      opacity: 0.55,
    });

    // handles
    add("line", {
      x1: P[0][0],
      y1: P[0][1],
      x2: P[1][0],
      y2: P[1][1],
      stroke: amber,
      "stroke-width": 0.8,
      "stroke-dasharray": "3 3",
      opacity: 0.6,
    });
    add("line", {
      x1: P[2][0],
      y1: P[2][1],
      x2: P[3][0],
      y2: P[3][1],
      stroke: amber,
      "stroke-width": 0.8,
      "stroke-dasharray": "3 3",
      opacity: 0.4,
    });
    [
      { p: P[0], solid: true },
      { p: P[1], solid: false },
      { p: P[2], solid: false },
      { p: P[3], solid: true },
    ].forEach(({ p, solid }) => {
      add("rect", {
        x: p[0] - 3,
        y: p[1] - 3,
        width: 6,
        height: 6,
        fill: solid ? vector : "none",
        stroke: solid ? "none" : amber,
        "stroke-width": 1,
      });
    });

    // the handover
    const [bx, by] = cubic(P, tb);
    add("line", {
      x1: bx,
      y1: by - 34,
      x2: bx,
      y2: by + 20,
      stroke: ink,
      "stroke-width": 0.7,
      "stroke-dasharray": "2 4",
    });
    add("text", {
      x: bx + 9,
      y: by - 40,
      fill: vector,
      "font-family": "IBM Plex Mono, monospace",
      "font-size": 9,
      "letter-spacing": "0.18em",
    }).textContent = "QUANTISE";

    // cells on a 10 px grid
    const cells = [];
    let last = "";
    for (let i = 0; i <= 420; i++) {
      const t = tb + ((1 - tb) * i) / 420;
      const [x, y] = cubic(P, t);
      const gx = Math.round(x / motifCell) * motifCell;
      const gy = Math.round(y / motifCell) * motifCell;
      const key = `${gx},${gy}`;
      if (key === last) continue;
      last = key;
      const s = (t - tb) / (1 - tb);
      cells.push({ gx, gy, s, t });
    }

    cells.forEach(({ gx, gy, s }) => {
      const size = Math.max(3, Math.round(motifCell * (1 - 0.68 * s)));
      const el = document.createElementNS(NS, "rect");
      el.setAttribute("x", gx - size / 2);
      el.setAttribute("y", gy - size / 2);
      el.setAttribute("width", size);
      el.setAttribute("height", size);
      el.setAttribute("fill", mix(vector, raster, Math.min(1, s * 1.35)));
      el.setAttribute("opacity", String(Math.max(0.3, 1 - 0.68 * s)));
      svg.appendChild(el);
    });

    add("text", {
      x: 56,
      y: 338,
      fill: ink,
      "font-family": "IBM Plex Mono, monospace",
      "font-size": 9,
      "letter-spacing": "0.18em",
    }).textContent = "P0 · CONTINUOUS";
    add("text", {
      x: W - 236,
      y: 42,
      fill: ink,
      "font-family": "IBM Plex Mono, monospace",
      "font-size": 9,
      "letter-spacing": "0.18em",
    }).textContent = "P3 · COVERAGE CELLS";

    // legend
    const ly = 42;
    add("line", { x1: 56, y1: ly, x2: 96, y2: ly, stroke: vector, "stroke-width": 1.8 });
    add("text", {
      x: 104,
      y: ly + 3,
      fill: ink,
      "font-family": "IBM Plex Mono, monospace",
      "font-size": 9,
      "letter-spacing": "0.12em",
    }).textContent = "EXACT";
    add("rect", { x: 196, y: ly - 5, width: 10, height: 10, fill: raster, opacity: 0.8 });
    add("text", {
      x: 214,
      y: ly + 3,
      fill: ink,
      "font-family": "IBM Plex Mono, monospace",
      "font-size": 9,
      "letter-spacing": "0.12em",
    }).textContent = `${motifCell} PX CELL`;

    if (reduce || !animate) return;
    const line = svg.querySelector("polyline");
    const len = 1300;
    line.style.strokeDasharray = String(len);
    line.style.strokeDashoffset = String(len);
    line.style.transition = "stroke-dashoffset 1.1s cubic-bezier(.22,.7,.2,1)";
    requestAnimationFrame(() => {
      line.style.strokeDashoffset = "0";
    });
    setTimeout(() => {
      line.style.transition = "none";
      line.style.strokeDashoffset = "0";
    }, 1300);
  };

  /* ---- the wordmark: the browser's own rasteriser at 16 px per cell ---- */

  const paintWord = (c, rows) => {
    const box = c.getBoundingClientRect();
    if (!box.width || !box.height) return;
    rows = Math.max(8, Math.round(rows));
    // The grid is the canvas: one cell is one device pixel, so the browser can
    // only scale it up, never blend two cells into a third tone.
    const cols = Math.max(12, Math.round((rows * box.width) / box.height));
    const off = document.createElement("canvas");
    off.width = cols;
    off.height = rows;
    const o = off.getContext("2d", { willReadFrequently: true });
    const word = c.dataset.word || "PIXELS";
    const family = 'Archivo, "Noto Sans SC", sans-serif';
    const glyphs = [...word];
    let size = rows * 2;
    o.font = `700 ${size}px ${family}`;
    let m = o.measureText(word);
    const fit = Math.min(
      (cols * 0.985) / m.width,
      (rows * 0.9) / (m.actualBoundingBoxAscent + m.actualBoundingBoxDescent),
    );
    size *= fit;
    o.font = `700 ${size}px ${family}`;
    o.fillStyle = "#000";
    o.textBaseline = "alphabetic";
    // Measured ink, not a guessed baseline: the word sits on the optical centre.
    m = o.measureText(word);
    const asc = m.actualBoundingBoxAscent;
    const desc = m.actualBoundingBoxDescent;
    // Set the word to the full measure by opening the tracking, not by pulling
    // the letterforms: a bitmap face that is stretched sideways stops being the
    // face it came from, and the line has to end where the line above ends.
    const widths = glyphs.map((g) => o.measureText(g).width);
    const ink = widths.reduce((a, b) => a + b, 0);
    const gaps = Math.max(1, glyphs.length - 1);
    // Flush left, and set to the measure by opening the tracking rather than by
    // pulling the letterforms: a bitmap face stretched sideways stops being the
    // face it came from. Widening the tracking is what a discrete grid does when
    // it has to reach the same margin as the continuous line above it.
    const track = Math.min(size * 0.38, Math.max(0, (cols * 0.985 - ink) / gaps));
    let pen = 0;
    const baseline = (rows - (asc + desc)) / 2 + asc;
    glyphs.forEach((g, i) => {
      o.fillText(g, pen, baseline);
      pen += widths[i] + track;
    });
    const data = o.getImageData(0, 0, cols, rows).data;

    c.width = cols;
    c.height = rows;
    const ctx = c.getContext("2d");
    ctx.clearRect(0, 0, cols, rows);
    ctx.fillStyle = css("--ink");
    const at = (x, y) => data[(y * cols + x) * 4 + 3] / 255;
    for (let y = 0; y < rows; y++) {
      for (let x = 0; x < cols; x++) {
        // One bit per cell. A cell is either inked or it is not: a half-covered
        // cell next to a stem reads as dither noise, not as measurement, and the
        // measurement is what the plate below is for.
        if (at(x, y) < 0.42) continue;
        ctx.fillRect(x, y, 1, 1);
      }
    }
    ctx.globalAlpha = 1;
  };

  const rowsFor = (c) => {
    const box = c.getBoundingClientRect();
    if (!box.height) return 0;
    const egg = root.classList.contains("egg");
    // Ten and a half pixels a cell: coarse enough to read as a bitmap, fine
    // enough to keep the counters of S and X open. On the tube the lattice is
    // eight pixels, so the word steps down to match it.
    const cell = egg ? 15 : 10.5;
    return Math.min(egg ? 13 : 17, Math.max(9, Math.round(box.height / cell)));
  };

  let wordBusy = false;

  const resolveWord = (coarse, duration) => {
    const c = document.getElementById("word-ras");
    if (!c || wordBusy) return;
    if (!c.getBoundingClientRect().width) return;
    const base = rowsFor(c);
    if (reduce) {
      paintWord(c, base);
      return;
    }
    wordBusy = true;
    const from = Math.max(7, Math.round(base / coarse));
    const t0 = performance.now();
    const step = (now) => {
      const k = Math.min(1, (now - t0) / duration);
      const e = 1 - Math.pow(1 - k, 3);
      paintWord(c, Math.round(from + (base - from) * e));
      if (k < 1) requestAnimationFrame(step);
      else wordBusy = false;
    };
    requestAnimationFrame(step);
    // A throttled tab or a headless capture can stall the frames; the word must
    // still arrive at its final resolution.
    setTimeout(() => {
      paintWord(c, base);
      wordBusy = false;
    }, duration + 220);
  };

  const drawWord = (animate) => {
    const c = document.getElementById("word-ras");
    if (!c) return;
    const box = c.getBoundingClientRect();
    if (!box.width || !box.height) return;
    if (animate) resolveWord(2.2, 760);
    else paintWord(c, rowsFor(c));
  };

  /* The roll itself is decided at parse time; this side adds the tube and the
     way out. */
  let scopeLayer = null;
  let scopeTag = null;

  const paintScope = () => {
    root.classList.add("egg");
    if (!scopeLayer) {
      scopeLayer = document.createElement("div");
      scopeLayer.className = "scope-layer";
      scopeLayer.setAttribute("aria-hidden", "true");
      document.body.appendChild(scopeLayer);
    }
    if (!scopeTag) {
      scopeTag = document.createElement("button");
      scopeTag.type = "button";
      scopeTag.className = "scope-tag";
      scopeTag.title = "Back to the plate";
      scopeTag.innerHTML =
        "<i></i><b class=\"egg-day\">8bit · 1 in 20</b><b class=\"egg-night\">scope · 1 in 20</b><span>cell 8 px</span>";
      scopeTag.addEventListener("click", exitScope);
      document.body.appendChild(scopeTag);
    }
    motifCell = 16;
  };

  const exitScope = () => {
    root.classList.remove("egg");
    sessionStorage.setItem(SCOPE_KEY, "off");
    if (scopeLayer) scopeLayer.remove();
    if (scopeTag) scopeTag.remove();
    scopeLayer = null;
    scopeTag = null;
    motifCell = 12;
    if (document.getElementById("motif")) drawMotif(false);
    if (document.getElementById("word-ras")) drawWord(false);
    const spec = document.getElementById("motif-spec");
    if (spec) spec.textContent = `1200 × 360 · cell ${motifCell} px`;
  };




  /* ---- boot ---- */

  const markTop = () => root.classList.toggle("at-top", window.scrollY === 0);

  const paintRail = () => {
    const fill = document.querySelector(".rail-fill");
    if (!fill) return;
    const span = document.documentElement.scrollHeight - window.innerHeight;
    const k = span > 0 ? Math.min(1, window.scrollY / span) : 0;
    fill.style.transform = `scaleY(${Math.max(0.002, k)})`;
  };

  window.addEventListener(
    "scroll",
    () => {
      markTop();
      paintRail();
    },
    { passive: true }
  );

  window.addEventListener("resize", () => {
    drawWord(false);
  });

  document.addEventListener("DOMContentLoaded", () => {
    markTop();
    paintRail();
    document.querySelectorAll("[data-step]").forEach(stepEdge);
    if (scoped) paintScope();
    drawMotif();
    drawWord(true);

    const word = document.getElementById("word-ras");
    if (word) {
      word.addEventListener("pointerenter", () => resolveWord(2.2, 620));
    }
    const motif = document.getElementById("motif");
    if (motif) {
      motif.addEventListener("click", () => {
        motifCell = motifCell === 12 ? 8 : motifCell === 8 ? 6 : 12;
        drawMotif(false);
        const spec = document.getElementById("motif-spec");
        if (spec) spec.textContent = `1200 × 360 · cell ${motifCell} px`;
      });
    }
    document.addEventListener("keydown", (e) => {
      if (e.key === "Escape" && root.classList.contains("egg")) exitScope();
    });

    applyLang(lang0, false);

    const trig = document.getElementById("theme-trigger");
    const pop = document.getElementById("theme-pop");
    if (trig && pop) {
      trig.addEventListener("click", (e) => {
        e.stopPropagation();
        const open = !pop.classList.contains("open");
        pop.classList.toggle("open", open);
        trig.setAttribute("aria-expanded", String(open));
      });
      document.addEventListener("click", (e) => {
        if (!pop.contains(e.target) && !trig.contains(e.target)) {
          pop.classList.remove("open");
          trig.setAttribute("aria-expanded", "false");
        }
      });
      document.addEventListener("keydown", (e) => {
        if (e.key === "Escape") {
          pop.classList.remove("open");
          trig.setAttribute("aria-expanded", "false");
        }
      });
    }

    const tz = document.getElementById("tz");
    if (tz) {
      const cur = sessionStorage.getItem(TZ_KEY) || defaultTz();
      const zones = [
        cur,
        "UTC",
        "Asia/Shanghai",
        "Asia/Tokyo",
        "Europe/London",
        "America/Los_Angeles",
        "America/New_York",
      ].filter((v, i, a) => v && a.indexOf(v) === i);
      tz.innerHTML = zones.map((z) => `<option value="${z}">${z}</option>`).join("");
      tz.value = cur;
      tz.addEventListener("change", () => {
        sessionStorage.setItem(TZ_KEY, tz.value);
        applyTheme(root.dataset.themeMode || "system", false);
      });
    }

    document.querySelectorAll("[data-theme-opt]").forEach((b) => {
      b.addEventListener("click", () => applyTheme(b.dataset.themeOpt, true));
    });

    const langBtn = document.getElementById("lang-toggle");
    if (langBtn) {
      langBtn.addEventListener("click", () => {
        applyLang(root.dataset.lang === "zh" ? "en" : "zh", true);
        drawWord(false);
      });
    }

    if (window.matchMedia) {
      window
        .matchMedia("(prefers-color-scheme: dark)")
        .addEventListener("change", () => {
          if ((root.dataset.themeMode || "system") === "system") applyTheme("system", false);
        });
    }

    document.querySelectorAll("[data-copy]").forEach((b) => {
      b.addEventListener("click", async () => {
        const el = document.querySelector(b.dataset.copy);
        if (!el) return;
        try {
          await navigator.clipboard.writeText(el.textContent.trim());
          const old = b.textContent;
          b.textContent = root.dataset.lang === "zh" ? "已复制" : "Copied";
          setTimeout(() => {
            b.textContent = old;
          }, 1200);
        } catch (_) {}
      });
    });

    document.querySelectorAll(".code .copy").forEach((b) => {
      b.addEventListener("click", async () => {
        const pre = b.closest(".code").querySelector("pre");
        if (!pre) return;
        try {
          await navigator.clipboard.writeText(pre.textContent.replace(/\u00a0/g, " ").trim());
          const old = b.textContent;
          b.textContent = "COPIED";
          setTimeout(() => {
            b.textContent = old;
          }, 1200);
        } catch (_) {}
      });
    });

    const spy = document.querySelectorAll("[data-spy]");
    if (spy.length) {
      const seen = new Map();
      const obs = new IntersectionObserver(
        (entries) => {
          entries.forEach((e) => seen.set(e.target.id, e.isIntersecting));
          let best = "";
          seen.forEach((on, id) => {
            if (on && !best) best = id;
          });
          if (!best) return;
          spy.forEach((a) => a.classList.toggle("on", a.dataset.spy === best));
        },
        { rootMargin: "-88px 0px -62% 0px", threshold: 0 }
      );
      document.querySelectorAll(".prose section[id], .pkg-sec[id]").forEach((s) => obs.observe(s));
    }

    const filter = document.getElementById("api-filter");
    if (filter) {
      const counter = document.getElementById("api-count");
      const all = () => document.querySelectorAll(".pkg-sec .decl").length;
      const total = all();
      if (counter) counter.textContent = `${total} declarations`;
      filter.addEventListener("input", () => {
        const q = filter.value.trim().toLowerCase();
        let shown = 0;
        document.querySelectorAll(".pkg-sec").forEach((sec) => {
          let n = 0;
          sec.querySelectorAll(".decl").forEach((d) => {
            const hit = !q || d.textContent.toLowerCase().includes(q);
            d.classList.toggle("hidden", !hit);
            if (hit) n += 1;
          });
          sec.classList.toggle("hidden", n === 0);
          shown += n;
        });
        if (counter) counter.textContent = `${shown} / ${total} declarations`;
      });
    }
  });

  document.addEventListener("dragstart", (e) => {
    if (!(e.target.closest && e.target.closest("[draggable='true']"))) e.preventDefault();
  });

  document.addEventListener("keydown", (e) => {
    if ((e.ctrlKey || e.metaKey) && !e.altKey && !e.shiftKey && String(e.key).toLowerCase() === "a") {
      const t = e.target;
      if (t && (t.tagName === "INPUT" || t.tagName === "TEXTAREA" || t.isContentEditable)) return;
      const sel = window.getSelection && window.getSelection();
      const anchor = sel && sel.anchorNode
        ? sel.anchorNode.nodeType === 1
          ? sel.anchorNode
          : sel.anchorNode.parentElement
        : null;
      const pre = anchor && anchor.closest ? anchor.closest("pre") : null;
      if (pre && sel && !sel.isCollapsed) {
        e.preventDefault();
        const range = document.createRange();
        range.selectNodeContents(pre);
        sel.removeAllRanges();
        sel.addRange(range);
        return;
      }
      e.preventDefault();
    }
  });

  // Canvas does not wait for a web font the way layout does: ask for the face
  // by name and draw once it is in, or the block shapes come from a fallback.
  if (document.fonts) {
    document.fonts.ready.then(() => drawWord(false));
    Promise.all([
      document.fonts.load('800 64px Archivo'),
      document.fonts.load('800 64px "Noto Sans SC"'),
    ])
      .then(() => drawWord(false))
      .catch(() => {});
  }
})();
