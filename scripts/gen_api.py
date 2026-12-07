#!/usr/bin/env python3
# Copyright 2026 Leo Cheng
# SPDX-License-Identifier: Apache-2.0
"""Generate docs/api.html from docs/api.template.html, moon.mod, pkg.generated.mbti and /// comments.

The reference has to list every public declaration, so the parser reads the
generated interface files rather than the source: `pub fn[T]` and `pub using`
re-exports are in there too. Numbers on the page (version, package count,
declaration count) are written here so no page carries a hand-typed figure.
"""

import html
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
TEMPLATE = ROOT / "docs" / "api.template.html"
OUT = ROOT / "docs" / "api.html"
INDEX = ROOT / "docs" / "index.html"

DECL = re.compile(
    r"^pub(?:\([a-z]+\))?\s+"
    r"(fn(?:\[[^\]]*\])?|let|struct|enum|suberror|trait|type|typealias|impl(?:\[[^\]]*\])?|using)\s+"
    r"([A-Za-z_]\w*(?:::[A-Za-z_]\w*)?)"
)
# Equality, hashing, formatting and comparison are plumbing, not the API a
# reader looks up; the reference omits them and lists the type once.
SKIP_IMPL = re.compile(
    r"::(equal|not_equal|output|to_string|to_repr|hash|hash_combine|compare)\("
)
KINDS = {
    "fn": "value",
    "let": "value",
    "struct": "type",
    "enum": "type",
    "suberror": "error",
    "trait": "trait",
    "type": "alias",
    "typealias": "alias",
    "impl": "impl",
    "using": "alias",
}


def read_meta():
    mod = (ROOT / "moon.mod").read_text(encoding="utf-8")
    name = re.search(r'^name\s*=\s*"([^"]+)"', mod, re.M).group(1)
    return name


def collect_docs(folder):
    """`///` blocks by declaration name, as the source writes them."""
    docs = {}
    for path in sorted(folder.glob("*.mbt")):
        if path.name.endswith(("_test.mbt", "_wbtest.mbt")):
            continue
        pending = []
        for line in path.read_text(encoding="utf-8").splitlines():
            s = line.strip()
            if s == "///|":
                pending = []
                continue
            if s.startswith("///"):
                pending.append(s[3:].strip())
                continue
            if s.startswith("#"):
                continue
            m = DECL.match(s)
            if m and pending:
                text = " ".join(p for p in pending if p and not p.startswith("```"))
                docs[m.group(2)] = text
            pending = []
    return docs


def parse_mbti(path):
    """Declarations with their full signature, one entry per item."""
    entries = []
    current = None
    for line in path.read_text(encoding="utf-8").splitlines():
        if current is not None:
            current["lines"].append(line)
            if line.startswith("}"):
                entries.append(current)
                current = None
            continue
        if not line.startswith("pub"):
            continue
        if SKIP_IMPL.search(line):
            continue
        m = DECL.match(line)
        if not m:
            continue
        key = m.group(2)
        kind = KINDS.get(m.group(1).split("[")[0], "value")
        entry = {"key": key, "kind": kind, "lines": [line]}
        if line.rstrip().endswith("{"):
            current = entry
        else:
            entries.append(entry)
    return entries


def main():
    module = read_meta()
    src = ROOT / "src"
    mod = (ROOT / "moon.mod").read_text(encoding="utf-8")
    version = re.search(r'^version\s*=\s*"([^"]+)"', mod, re.M).group(1)

    packages = []
    mbtis = list(src.rglob("pkg.generated.mbti"))
    mbtis.sort(key=lambda m: (m.parent != src, m.parent.relative_to(src).as_posix()))
    for mbti in mbtis:
        rel = mbti.parent.relative_to(src).as_posix()
        if "examples" in rel.split("/") or "internal" in rel.split("/"):
            continue
        pkg = module if rel == "." else f"{module}/{rel}"
        short = "core" if rel == "." else rel.replace("/", " / ")
        slug = "pkg-core" if rel == "." else "pkg-" + rel.replace("/", "-")
        packages.append(
            {
                "pkg": pkg,
                "short": short,
                "slug": slug,
                "entries": parse_mbti(mbti),
                "docs": collect_docs(mbti.parent),
            }
        )

    total = sum(len(p["entries"]) for p in packages)
    nav = "\n        ".join(
        f'<a href="#{p["slug"]}" data-spy="{p["slug"]}"><i>{i:02d}</i><span>{html.escape(p["short"])}</span></a>'
        for i, p in enumerate(packages, 1)
    )

    sections = []
    for i, p in enumerate(packages, 1):
        rows = []
        for item in p["entries"]:
            sig = html.escape("\n".join(item["lines"]), quote=False)
            doc = p["docs"].get(item["key"], "")
            tail = f'\n            <p class="decl-doc">{html.escape(doc, quote=False)}</p>' if doc else ""
            rows.append(
                f'          <article class="decl" data-kind="{item["kind"]}">\n'
                f'            <span class="decl-kind" data-kind="{item["kind"]}">{item["kind"]}</span>\n'
                f'            <pre class="decl-sig" data-nocheck>{sig}</pre>{tail}\n'
                f"          </article>"
            )
        sections.append(
            f'        <section class="pkg-sec" data-pkg="{html.escape(p["pkg"])}" id="{p["slug"]}">\n'
            f'          <div class="pkg-head"><span class="n">{i:02d}</span>'
            f'<h2>{html.escape(p["pkg"])}</h2>'
            f'<span class="ct">{len(p["entries"])} items</span></div>\n'
            + "\n".join(rows)
            + "\n        </section>"
        )

    text = TEMPLATE.read_text(encoding="utf-8")
    text = (
        text.replace("<!-- VERSION -->", version)
        .replace("<!-- PKG_COUNT -->", str(len(packages)))
        .replace("<!-- ITEM_COUNT -->", str(total))
        .replace("<!-- PKG_NAV -->", nav)
        .replace("<!-- GENERATED_API -->", "\n".join(sections))
    )
    for key, value in (
        ("version", version),
        ("packages", str(len(packages))),
        ("declarations", str(total)),
    ):
        text = re.sub(
            r'(<(\w+)[^>]*data-fill="%s"[^>]*>)[^<]*(</\2>)' % key,
            lambda m: f"{m.group(1)}{value}{m.group(3)}",
            text,
        )
    OUT.write_text(text, encoding="utf-8", newline="\n")

    for page in (INDEX,):
        if not page.exists():
            continue
        body = page.read_text(encoding="utf-8")
        for key, value in (
            ("version", version),
            ("packages", str(len(packages))),
            ("declarations", str(total)),
        ):
            body = re.sub(
                r'(<(\w+)[^>]*data-fill="%s"[^>]*>)[^<]*(</\2>)' % key,
                lambda m: f"{m.group(1)}{value}{m.group(3)}",
                body,
            )
        page.write_text(body, encoding="utf-8", newline="\n")

    print(
        f"wrote {OUT.relative_to(ROOT)} ({len(packages)} packages, {total} declarations)"
    )


if __name__ == "__main__":
    main()
