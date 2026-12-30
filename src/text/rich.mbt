// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Text decoration flags for rich paragraph spans.
#derive(Eq)
pub(all) enum Decoration {
  None
  Underline
  WavyUnderline
  Strikethrough
}

///|
/// Styling attributes attached to a single span inside a `RichParagraph`.
pub(all) struct RichStyle {
  size : Float
  bold : Bool
  italic : Bool
  decoration : Decoration
}

///|
/// A styled text run inside a rich paragraph.
pub(all) struct RichSpan {
  text : String
  style : RichStyle
}

///|
/// A positioned run produced by `layout_rich`.
pub(all) struct RichRun {
  text : String
  x : Float
  y : Float
  width : Float
  style : RichStyle
}

///|
/// Lay out multiple styled spans across a line with baseline alignment and width measurement.
pub fn layout_rich(
  src : &@moongfx.GlyphSource,
  spans : Array[RichSpan],
) -> Array[RichRun] {
  let mut max_asc = 0.0F
  for s in spans {
    let a = src.ascent(s.style.size)
    if a > max_asc {
      max_asc = a
    }
  }
  let out : Array[RichRun] = []
  let mut x = 0.0F
  for s in spans {
    let w = measure_str(src, s.text, s.style.size)
    out.push({ text: s.text, x, y: max_asc, width: w, style: s.style, })
    x += w
  }
  out
}

///|
/// Hit-test a horizontal coordinate `px` inside a laid-out `RichRun` array,
/// returning `(span_index, char_offset)` or `None` if empty.
pub fn hit_rich(
  src : &@moongfx.GlyphSource,
  runs : Array[RichRun],
  px : Float,
) -> (Int32, Int32)? {
  if runs.is_empty() {
    return None
  }
  for i = 0; i < runs.length(); i = i + 1 {
    let r = runs[i]
    if px <= r.x + r.width || i == runs.length() - 1 {
      let mut cur = r.x
      let mut idx = 0
      for ch in r.text {
        let gw = match src.glyph(ch, r.style.size) {
          Some(g) => g.advance
          None => r.style.size * 0.5F
        }
        if px < cur + gw * 0.5F {
          return Some((i, idx))
        }
        cur += gw
        idx += 1
      }
      return Some((i, idx))
    }
  }
  None
}
