#!/usr/bin/env python3
# Copyright 2026 Leo Cheng
# SPDX-License-Identifier: Apache-2.0
"""Check the properties of the site that the other scripts cannot see.

`gen_api.py` and `check_snippets.py` prove the reference is complete and the
MoonBit compiles. This one holds the design contract: every page carries the
same chrome, the scrollbars and selection rules are the site's own, the logo is
a drawing rather than a framed rectangle, and the figures printed on the pages
match the source. Run it in CI after the generator, as `check_site.py` does not
write anything.
"""

import html
import pathlib
import re
import sys
from html.parser import HTMLParser

ROOT = pathlib.Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs"
PAGES = sorted(p for p in DOCS.glob("*.html") if not p.name.startswith("."))
CSS = DOCS / "styles" / "plate.css"
JS = DOCS / "scripts" / "plate.js"
LOGO = DOCS / "assets" / "logo.svg"

sys.path.insert(0, str(ROOT / "scripts"))
import gen_api  # noqa: E402

failures = []


def check(condition, message):
    if not condition:
        failures.append(message)


def text(path):
    return path.read_text(encoding="utf-8")


class Tags(HTMLParser):
    """Opening tags with their attributes, so an attribute that contains markup
    (the `data-en-html` strings do) is read as text rather than as a tag."""

    def __init__(self):
        super().__init__()
        self.tags = []

    def handle_starttag(self, tag, attrs):
        self.tags.append((tag, dict(attrs)))


def page_checks():
    required_pages = {"index.html", "guide.html", "api.html"}
    check(required_pages <= {p.name for p in PAGES}, "the site is missing a page")
    for page in PAGES:
        body = text(page)
        name = page.name
        check(body.startswith("<!doctype html>"), f"{name}: no doctype")
        check('<html lang="en">' in body, f"{name}: the default language is not English")
        check('name="viewport"' in body, f"{name}: no viewport")
        check('rel="icon"' in body, f"{name}: no favicon")
        check('href="./styles/plate.css"' in body, f"{name}: no shared stylesheet")
        check('src="./scripts/plate.js"' in body, f"{name}: no shared script")
        for target in ('href="./"', 'href="./guide.html"', 'href="./api.html"'):
            check(target in body, f"{name}: navigation is missing {target}")
        check(
            body.count("github.com/moonbitstack/moongfx") >= 2,
            f"{name}: the repository is not linked from header and footer",
        )
        check('id="theme-trigger"' in body, f"{name}: no theme control")
        check('id="lang-toggle"' in body, f"{name}: no language control")
        check('data-theme-opt="scheduled"' in body, f"{name}: no scheduled theme")
        check('id="tz"' in body, f"{name}: no time zone control")
        check("data-step" in body, f"{name}: no raster edge between sections")

        tags = Tags()
        tags.feed(body)
        for tag, attrs in tags.tags:
            label = tag + " " + (attrs.get("class") or attrs.get("id") or "")
            for en, zh in (
                ("data-en", "data-zh"),
                ("data-en-html", "data-zh-html"),
                ("data-ph-en", "data-ph-zh"),
                ("data-word-en", "data-word-zh"),
            ):
                if en in attrs:
                    check(zh in attrs, f"{name}: {label.strip()} has {en} but no {zh}")
                if zh in attrs:
                    check(en in attrs, f"{name}: {label.strip()} has {zh} but no {en}")
            if tag == "pre":
                check(
                    "data-nocheck" in attrs or attrs.get("data-lang") in ("mbt", "moonbit"),
                    f"{name}: a pre block is neither MoonBit nor marked nocheck",
                )
            if tag == "img":
                check("alt" in attrs, f"{name}: an image has no alt")

        if name == "guide.html":
            check('<pre data-lang="mbt">' in body, "guide: no MoonBit blocks")


def css_checks():
    body = text(CSS)
    check(
        "@supports selector(::-webkit-scrollbar)" in body
        and "@supports not selector(::-webkit-scrollbar)" in body,
        "css: the two scrollbar branches are not both present",
    )
    standard = re.search(
        r"@supports not selector\(::-webkit-scrollbar\)\s*\{(?P<body>.*?)\n\}",
        body,
        re.S,
    )
    inside = standard.group("body") if standard else ""
    outside = body.replace(inside, "") if inside else body
    check("scrollbar-width" not in outside, "css: scrollbar-width escapes its @supports block")
    check("scrollbar-color" not in outside, "css: scrollbar-color escapes its @supports block")
    check("scrollbar-width: thin" in inside, "css: no standard scrollbar fallback")
    check("user-select: none" in outside, "css: text is selectable by default")
    check(
        re.search(r"pre,\s*\ncode,\s*\ninput,\s*\ntextarea,\s*\nselect\s*\{[^}]*user-select: text", outside)
        is not None,
        "css: the readable blocks do not opt back into selection",
    )
    check("font-variant-ligatures: no-contextual" in body, "css: ligatures are left on")
    check("prefers-reduced-motion" in body, "css: reduced motion is ignored")
    for radius in re.findall(r"border-radius:\s*([^;]+);", body):
        check(radius.strip() == "99px", f"css: unexpected border-radius {radius.strip()}")
    check(
        re.search(r"@media \(width <= 760px\)", body) is not None,
        "css: no narrow-screen rule",
    )
    check("minmax(0, 1fr)" in body, "css: a grid column can be widened by long code")


def js_checks():
    body = text(JS)
    check("dragstart" in body, "js: image dragging is not blocked")
    check('String(e.key).toLowerCase() === "a"' in body, "js: page-wide select-all is not blocked")
    check("sessionStorage" in body, "js: preferences outlive the visit")
    check("localStorage" not in body, "js: preferences survive a refresh and stop following the system")
    check("navigator.languages" in body, "js: the first visit does not read the browser language")
    check("prefers-color-scheme" in body, "js: the system theme is not followed")
    check("data-step" in body, "js: raster edges are never drawn")
    check("motif" in body, "js: the curve figure is never drawn")


def logo_checks():
    body = text(LOGO)
    check('xmlns="http://www.w3.org/2000/svg"' in body, "logo: no xmlns")
    check('viewBox="0 0 96 96"' in body, "logo: no square viewBox")
    check("<title>moongfx</title>" in body, "logo: no title")
    check('role="img"' in body, "logo: no img role")
    check(
        "the letter G assembled from raised square cells" in body,
        "logo: the accessible name does not describe the mark",
    )
    check(
        len(re.findall(r"<rect[^>]*width=\"96\"", body)) == 0,
        "logo: a rectangle covers the whole canvas",
    )

    # The mark is one extruded mask: a lit top plane, a shaded right plane, the
    # front plane itself, and the grooves between neighbouring cells. Each is a
    # single path, so two adjacent faces cannot alias against each other.
    plane = re.search(r'<path d="([^"]+)" fill="#c9452e" fill-rule="nonzero"/>', body)
    check(plane is not None, "logo: no front plane")
    if plane is None:
        return
    cell = 5.0
    found = re.findall(r"M([\d.]+) ([\d.]+)h5\.0v5\.0h-5\.0Z", plane.group(1))
    check(len(found) >= 80, "logo: the front plane has too few cells")
    cells = {(float(x), float(y)) for x, y in found}
    check(len(cells) == len(found), "logo: a cell is drawn twice")

    check('fill="url(#lit)"' in body, "logo: the top faces are not lit")
    check(body.count("<stop") >= 2, "logo: the light has no falloff")
    check('fill="#6b1f0c"' in body, "logo: the right faces are not shaded")

    # Every groove must join two cells, so the count has to match the mask: a
    # groove on the silhouette would be a cut, not a seam.
    grooves = re.search(r'<path d="([^"]+)" fill="none" stroke="#9c3521"', body)
    check(grooves is not None, "logo: the cells are not grooved")
    if grooves is None:
        return
    want_v = sum(1 for (x, y) in cells if (x + cell, y) in cells)
    want_h = sum(1 for (x, y) in cells if (x, y + cell) in cells)
    check(
        grooves.group(1).count("v5.45") == want_v,
        "logo: the vertical grooves do not match the cell adjacency",
    )
    check(
        grooves.group(1).count("h5.45") == want_h,
        "logo: the horizontal grooves do not match the cell adjacency",
    )


def figure_checks():
    mod = text(ROOT / "moon.mod")
    version = re.search(r'^version\s*=\s*"([^"]+)"', mod, re.M).group(1)
    index = text(DOCS / "index.html")
    for value in re.findall(r'data-fill="version">([^<]*)<', index):
        check(value == version, "index: the printed version is not moon.mod's")
    api = text(DOCS / "api.html")
    stated = re.search(r'data-fill="declarations">(\d+)<', api)
    listed = len(re.findall(r'class="decl"', api))
    check(stated is not None, "api: no declaration count")
    if stated:
        check(int(stated.group(1)) == listed, "api: the count does not match the rows printed")
    for value in re.findall(r'data-fill="packages">([^<]*)<', index):
        check(value.isdigit() and int(value) > 0, "index: the package count was not filled in")

    # Every public declaration of the interface files must appear on the page.
    src = ROOT / "src"
    for mbti in sorted(src.rglob("pkg.generated.mbti")):
        rel = mbti.parent.relative_to(src).as_posix()
        if "examples" in rel.split("/"):
            continue
        for entry in gen_api.parse_mbti(mbti):
            check(
                html.escape(entry["key"], quote=False) in api,
                f"api: {rel}: {entry['key']} is missing from the reference",
            )


def main():
    page_checks()
    css_checks()
    js_checks()
    logo_checks()
    figure_checks()
    for failure in failures:
        print(f"FAIL {failure}")
    print(f"{len(PAGES)} pages, {len(failures)} failures")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
