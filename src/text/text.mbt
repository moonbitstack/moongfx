// Text alignment, line breaking, and `moonfont` `GlyphSource` integration.

///|
/// Horizontal text alignment inside a layout box.
#derive(Eq)
pub(all) enum Align {
  Left
  Center
  Right
}

///|
/// Line-wrapping policy.
#derive(Eq)
pub(all) enum Wrap {
  NoWrap
  Word
  Char
}

///|
/// A laid-out line of text with its x-offset, baseline y, and measured width.
#derive(Eq)
pub(all) struct Line {
  text : String
  x : Float
  y : Float
  width : Float
}

///|
/// Text layout box configuration.
#derive(Eq)
pub(all) struct TextBox {
  width : Float
  line_height : Float
  align : Align
  wrap : Wrap
}

///|
pub fn TextBox::new(
  width : Float,
  line_height~ : Float = 1.2F,
  align~ : Align = Left,
  wrap~ : Wrap = Word,
) -> TextBox {
  { width, line_height, align, wrap, }
}

///|
/// Adapter implementing `@moongfx.GlyphSource` over `@moonfont.Face`.
pub struct FontFace {
  face : @moonfont.Face
}

///|
pub fn FontFace::new(face : @moonfont.Face) -> FontFace {
  { face, }
}

///|
pub impl @moongfx.GlyphSource for FontFace with fn ascent(self, size) {
  let m = self.face.font_metrics()
  let upem = if m.units_per_em <= 0 {
    1000.0F
  } else {
    Float::from_int(m.units_per_em)
  }
  Float::from_int(m.ascent) / upem * size
}

///|
pub impl @moongfx.GlyphSource for FontFace with fn descent(self, size) {
  let m = self.face.font_metrics()
  let upem = if m.units_per_em <= 0 {
    1000.0F
  } else {
    Float::from_int(m.units_per_em)
  }
  Float::from_int(m.descent) / upem * size
}

///|
pub impl @moongfx.GlyphSource for FontFace with fn glyph(self, ch, size) {
  let gid = match self.face.glyph_for(ch) {
    Some(g) => g
    None => return None
  }
  let px = size.round().to_int()
  let sz = if px <= 0 { 1 } else { px }
  let cm = self.face.rasterise(gid, sz) catch { _ => return None }
  let data = Array::makei(cm.samples.length(), fn(i) { cm.samples[i] })
  let mask : @moongfx.Mask = { width: cm.width, height: cm.height, data, }
  let adv_units = self.face.advance(gid)
  let upem = self.face.units_per_em()
  let adv = if upem > 0 {
    Float::from_int(adv_units) / Float::from_int(upem) * size
  } else {
    size * 0.5F
  }
  Some({ mask, left: cm.left, top: cm.top, advance: adv, })
}

///|
fn measure_str(src : &@moongfx.GlyphSource, s : String, size : Float) -> Float {
  let mut w = 0.0F
  for ch in s {
    match src.glyph(ch, size) {
      Some(g) => w += g.advance
      None => w += size * 0.5F
    }
  }
  w
}

///|
/// Wrap `text` into lines fitting `max_width` under `wrap` policy.
pub fn wrap_lines(
  src : &@moongfx.GlyphSource,
  text : String,
  size : Float,
  max_width : Float,
  wrap~ : Wrap = Word,
) -> Array[String] {
  let out : Array[String] = []
  let para_buf = StringBuilder()
  let paras : Array[String] = []
  for ch in text {
    if ch == '\n' {
      paras.push(para_buf.to_string())
      para_buf.reset()
    } else {
      para_buf.write_char(ch)
    }
  }
  paras.push(para_buf.to_string())
  for para in paras {
    if wrap == NoWrap || max_width <= 0.0F {
      out.push(para)
      continue
    }
    if wrap == Char {
      let cur = StringBuilder()
      let mut cw = 0.0F
      for ch in para {
        let gw = match src.glyph(ch, size) {
          Some(g) => g.advance
          None => size * 0.5F
        }
        if cw > 0.0F && cw + gw > max_width {
          out.push(cur.to_string())
          cur.reset()
          cw = 0.0F
        }
        cur.write_char(ch)
        cw += gw
      }
      out.push(cur.to_string())
      continue
    }
    // Word wrap
    let words : Array[String] = []
    let wb = StringBuilder()
    for ch in para {
      if ch == ' ' {
        if wb.to_string().length() > 0 {
          words.push(wb.to_string())
          wb.reset()
        }
      } else {
        wb.write_char(ch)
      }
    }
    if wb.to_string().length() > 0 {
      words.push(wb.to_string())
    }
    if words.length() == 0 {
      out.push("")
      continue
    }
    let line = StringBuilder()
    let space_w = measure_str(src, " ", size)
    let mut lw = 0.0F
    for w in words {
      let ww = measure_str(src, w, size)
      if lw > 0.0F && lw + space_w + ww > max_width {
        out.push(line.to_string())
        line.reset()
        line.write_string(w)
        lw = ww
      } else {
        if lw > 0.0F {
          line.write_char(' ')
          lw += space_w
        }
        line.write_string(w)
        lw += ww
      }
    }
    out.push(line.to_string())
  }
  out
}

///|
/// Lay out `text` inside `box` using `src`, returning positioned `Line` records.
pub fn layout_text(
  src : &@moongfx.GlyphSource,
  text : String,
  size : Float,
  box : TextBox,
) -> Array[Line] {
  let lines = wrap_lines(src, text, size, box.width, wrap=box.wrap)
  let asc = src.ascent(size)
  let step = size * box.line_height
  let out : Array[Line] = []
  for i = 0; i < lines.length(); i = i + 1 {
    let s = lines[i]
    let w = measure_str(src, s, size)
    let x = match box.align {
      Left => 0.0F
      Center => (box.width - w) * 0.5F
      Right => box.width - w
    }
    out.push({ text: s, x, y: asc + Float::from_int(i) * step, width: w, })
  }
  out
}

///|
/// Shape a text run with OpenType GSUB/GPOS/kern tables via `moonfont/shape`.
pub fn FontFace::shape_text(
  self : FontFace,
  text : StringView,
  direction~ : @shape.Direction = Ltr,
  features~ : Array[@shape.Feature] = @shape.default_features(),
) -> Array[@shape.ShapedGlyph] {
  self.face.shape(text, features~, direction~)
}

///|
pub impl @parley.FontResolver for FontFace with fn shape_span(
  self,
  _font_id,
  text,
  direction,
) {
  self.face.shape(text, direction~)
}

///|
pub impl @parley.FontResolver for FontFace with fn line_metrics(self, _font_id) {
  let m = self.face.font_metrics()
  let desc = if m.descent < 0 { -m.descent } else { m.descent }
  (m.ascent, desc, m.line_gap)
}

///|
/// Resolve bidirectional runs using `moonfont/parley` UAX #9.
pub fn bidi_runs(
  text : StringView,
  base_dir~ : @shape.Direction = Ltr,
) -> Array[@parley.BidiRun] {
  @parley.resolve_bidi(text, base_dir~)
}

///|
fn to_parley_align(align : Align) -> @parley.Align {
  match align {
    Left => @parley.Align::Start
    Center => @parley.Align::Center
    Right => @parley.Align::End
  }
}

///|
/// Lay out a shaped bidirectional paragraph via `moonfont/parley`.
pub fn layout_bidi_paragraph(
  text : String,
  face : FontFace,
  size : Float,
  box : TextBox,
  base_dir~ : @shape.Direction = Ltr,
) -> @parley.Paragraph {
  let px = size.round().to_int()
  let font_size = if px < 1 { 1 } else { px }
  let max_w = box.width.round().to_int()
  let span : @parley.TextSpan = {
    text,
    style: { font_id: 0, font_size, letter_spacing: 0, },
  }
  if max_w > 0 {
    @parley.layout_paragraph(
      [span],
      face,
      max_width=max_w,
      align=to_parley_align(box.align),
      base_dir~,
    )
  } else {
    @parley.layout_paragraph(
      [span],
      face,
      align=to_parley_align(box.align),
      base_dir~,
    )
  }
}

///|
fn reorder_bidi_line(line : String, base_dir : @shape.Direction) -> String {
  let chars = line.to_array()
  if chars.is_empty() {
    return line
  }
  let runs = @parley.resolve_bidi(line, base_dir~)
  let ordered_runs = match base_dir {
    @shape.Direction::Rtl => {
      let rev : Array[@parley.BidiRun] = []
      let mut i = runs.length() - 1
      while i >= 0 {
        rev.push(runs[i])
        i = i - 1
      }
      rev
    }
    @shape.Direction::Ltr => runs
  }
  let sb = StringBuilder()
  let n = chars.length()
  for run in ordered_runs {
    let s = if run.start < 0 { 0 } else { run.start }
    let e = if run.stop > n { n } else { run.stop }
    if run.direction == @shape.Direction::Rtl {
      let mut idx = e - 1
      while idx >= s {
        sb.write_char(chars[idx])
        idx = idx - 1
      }
    } else {
      for idx = s; idx < e; idx = idx + 1 {
        sb.write_char(chars[idx])
      }
    }
  }
  sb.to_string()
}

///|
/// Lay out `text` inside `box` with UAX #9 bidi run reordering.
pub fn layout_text_bidi(
  src : &@moongfx.GlyphSource,
  text : String,
  size : Float,
  box : TextBox,
  base_dir~ : @shape.Direction = Ltr,
) -> Array[Line] {
  let wrapped = wrap_lines(src, text, size, box.width, wrap=box.wrap)
  let asc = src.ascent(size)
  let step = size * box.line_height
  let out : Array[Line] = []
  for i = 0; i < wrapped.length(); i = i + 1 {
    let vis = reorder_bidi_line(wrapped[i], base_dir)
    let w = measure_str(src, vis, size)
    let x = match box.align {
      Left => 0.0F
      Center => (box.width - w) * 0.5F
      Right => box.width - w
    }
    out.push({ text: vis, x, y: asc + Float::from_int(i) * step, width: w, })
  }
  out
}
