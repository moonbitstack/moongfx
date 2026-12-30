// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Pure-vector PDF 1.7 document backend with zero GPU dependency.
pub struct PdfDocument {
  width : Float
  height : Float
  priv stream : StringBuilder
  priv pages : Array[String]
  mut clip_depth : Int32
}

///|
/// Create a new PDF document with page size `width x height` in points.
pub fn PdfDocument::new(width : Float, height : Float) -> PdfDocument {
  let w = if width < 1.0F { 1.0F } else { width }
  let h = if height < 1.0F { 1.0F } else { height }
  { width: w, height: h, stream: StringBuilder(), pages: [], clip_depth: 0, }
}

///|
/// Start a new page by committing the current content stream.
pub fn PdfDocument::next_page(self : PdfDocument) -> Unit {
  self.pages.push(self.stream.to_string())
  self.stream.reset()
  self.clip_depth = 0
}

///|
fn fmt_num(v : Float) -> String {
  let scaled = (v.to_double() * 100.0).round().to_int()
  let neg = scaled < 0
  let abs_v = if neg { -scaled } else { scaled }
  let whole = abs_v / 100
  let frac = abs_v % 100
  let sb = StringBuilder()
  if neg {
    sb.write_char('-')
  }
  sb.write_string(whole.to_string())
  if frac > 0 {
    sb.write_char('.')
    if frac < 10 {
      sb.write_char('0')
    }
    sb.write_string(frac.to_string())
  }
  sb.to_string()
}

///|
/// Emit raw PDF path-and-fill operators for a single triangle mesh with `paint`.
pub fn PdfDocument::emit_triangles(
  self : PdfDocument,
  triangles : Array[@moongfx.Triangle],
  paint : @moongfx.Paint,
) -> Unit {
  if triangles.is_empty() {
    return
  }
  let (r, g, b, _a) = paint.sample(triangles[0].a)
  self.stream.write_string("\{fmt_num(r)} \{fmt_num(g)} \{fmt_num(b)} rg\n")
  let h = self.height
  for t in triangles {
    self.stream.write_string(
      "\{fmt_num(t.a.x)} \{fmt_num(h - t.a.y)} m " +
      "\{fmt_num(t.b.x)} \{fmt_num(h - t.b.y)} l " +
      "\{fmt_num(t.c.x)} \{fmt_num(h - t.c.y)} l h\n",
    )
  }
  self.stream.write_string("f\n")
}

///|
/// Emit a vector path using native PDF `m`, `l`, `q`->`c`, `c`, and `h` operators.
pub fn PdfDocument::emit_path(
  self : PdfDocument,
  ops : Array[@spec.PathOp],
  fill : @moonrgba.Color?,
  stroke : @spec.Stroke?,
) -> Unit {
  if ops.is_empty() {
    return
  }
  let h = self.height
  let mut cx = 0.0F
  let mut cy = 0.0F
  for op in ops {
    match op {
      @spec.PathOp::MoveTo(x, y) => {
        let fx = Float::from_double(x)
        let fy = Float::from_double(y)
        self.stream.write_string("\{fmt_num(fx)} \{fmt_num(h - fy)} m\n")
        cx = fx
        cy = fy
      }
      @spec.PathOp::LineTo(x, y) => {
        let fx = Float::from_double(x)
        let fy = Float::from_double(y)
        self.stream.write_string("\{fmt_num(fx)} \{fmt_num(h - fy)} l\n")
        cx = fx
        cy = fy
      }
      @spec.PathOp::QuadTo(qx, qy, x, y) => {
        let fqx = Float::from_double(qx)
        let fqy = Float::from_double(qy)
        let fx = Float::from_double(x)
        let fy = Float::from_double(y)
        let c1x = cx + (fqx - cx) * (2.0F / 3.0F)
        let c1y = cy + (fqy - cy) * (2.0F / 3.0F)
        let c2x = fx + (fqx - fx) * (2.0F / 3.0F)
        let c2y = fy + (fqy - fy) * (2.0F / 3.0F)
        self.stream.write_string(
          "\{fmt_num(c1x)} \{fmt_num(h - c1y)} " +
          "\{fmt_num(c2x)} \{fmt_num(h - c2y)} " +
          "\{fmt_num(fx)} \{fmt_num(h - fy)} c\n",
        )
        cx = fx
        cy = fy
      }
      @spec.PathOp::CubicTo(c1x, c1y, c2x, c2y, x, y) => {
        let fc1x = Float::from_double(c1x)
        let fc1y = Float::from_double(c1y)
        let fc2x = Float::from_double(c2x)
        let fc2y = Float::from_double(c2y)
        let fx = Float::from_double(x)
        let fy = Float::from_double(y)
        self.stream.write_string(
          "\{fmt_num(fc1x)} \{fmt_num(h - fc1y)} " +
          "\{fmt_num(fc2x)} \{fmt_num(h - fc2y)} " +
          "\{fmt_num(fx)} \{fmt_num(h - fy)} c\n",
        )
        cx = fx
        cy = fy
      }
      @spec.PathOp::Close => self.stream.write_string("h\n")
    }
  }
  match (fill, stroke) {
    (Some(fc), Some(sc)) => {
      let (fr, fg, fb) = fc.to_srgb().components()
      let (sr, sg, sb) = sc.color.to_srgb().components()
      self.stream.write_string(
        "\{fmt_num(Float::from_double(fr))} \{fmt_num(Float::from_double(fg))} \{fmt_num(Float::from_double(fb))} rg " +
        "\{fmt_num(Float::from_double(sr))} \{fmt_num(Float::from_double(sg))} \{fmt_num(Float::from_double(sb))} RG " +
        "\{fmt_num(Float::from_double(sc.width))} w B\n",
      )
    }
    (Some(fc), None) => {
      let (fr, fg, fb) = fc.to_srgb().components()
      self.stream.write_string(
        "\{fmt_num(Float::from_double(fr))} \{fmt_num(Float::from_double(fg))} \{fmt_num(Float::from_double(fb))} rg f\n",
      )
    }
    (None, Some(sc)) => {
      let (sr, sg, sb) = sc.color.to_srgb().components()
      self.stream.write_string(
        "\{fmt_num(Float::from_double(sr))} \{fmt_num(Float::from_double(sg))} \{fmt_num(Float::from_double(sb))} RG " +
        "\{fmt_num(Float::from_double(sc.width))} w S\n",
      )
    }
    (None, None) => self.stream.write_string("n\n")
  }
}

///|
fn pdf_escape(s : String) -> String {
  let sb = StringBuilder()
  for ch in s {
    if ch == '(' || ch == ')' || ch == '\\' {
      sb.write_char('\\')
    }
    sb.write_char(ch)
  }
  sb.to_string()
}

///|
/// Emit a PDF Helvetica text run at top-down coordinates `(x, y)`.
pub fn PdfDocument::emit_text(
  self : PdfDocument,
  x : Float,
  y : Float,
  text : String,
  size : Float,
  color : @moonrgba.Color,
) -> Unit {
  let (r, g, b) = color.to_srgb().components()
  self.stream.write_string(
    "BT /F1 \{fmt_num(size)} Tf " +
    "\{fmt_num(Float::from_double(r))} \{fmt_num(Float::from_double(g))} \{fmt_num(Float::from_double(b))} rg " +
    "\{fmt_num(x)} \{fmt_num(self.height - y)} Td (\{pdf_escape(text)}) Tj ET\n",
  )
}

///|
/// Serialize the document to a valid ISO 32000-1 PDF 1.7 string with monotonic `xref` offsets.
pub fn PdfDocument::to_pdf_string(self : PdfDocument) -> String {
  let all_pages = self.pages.copy()
  let tail = self.stream.to_string()
  if all_pages.is_empty() || tail.length() > 0 {
    all_pages.push(tail)
  }
  let buf = StringBuilder()
  let offsets : Array[Int32] = []
  buf.write_string("%PDF-1.7\n")
  let add_obj = fn(id : Int32, body : String) {
    offsets.push(buf.to_string().length())
    buf.write_string("\{id} 0 obj\n\{body}\nendobj\n")
  }
  // 1: Catalog, 2: Pages, 3: Helvetica font
  let page_ids : Array[String] = []
  for i = 0; i < all_pages.length(); i = i + 1 {
    page_ids.push("\{4 + i * 2} 0 R")
  }
  let kids = page_ids.join(" ")
  add_obj(1, "<< /Type /Catalog /Pages 2 0 R >>")
  add_obj(2, "<< /Type /Pages /Kids [\{kids}] /Count \{all_pages.length()} >>")
  add_obj(3, "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>")
  let w_s = fmt_num(self.width)
  let h_s = fmt_num(self.height)
  for i = 0; i < all_pages.length(); i = i + 1 {
    let page_id = 4 + i * 2
    let content_id = page_id + 1
    let content = all_pages[i]
    add_obj(
      page_id,
      "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 \{w_s} \{h_s}] " +
      "/Resources << /Font << /F1 3 0 R >> >> /Contents \{content_id} 0 R >>",
    )
    add_obj(
      content_id,
      "<< /Length \{content.length()} >>\nstream\n\{content}endstream",
    )
  }
  let xref_pos = buf.to_string().length()
  let count = offsets.length() + 1
  buf.write_string("xref\n0 \{count}\n0000000000 65535 f \n")
  for off in offsets {
    let s = off.to_string()
    let mut pad = 10 - s.length()
    while pad > 0 {
      buf.write_char('0')
      pad -= 1
    }
    buf.write_string("\{s} 00000 n \n")
  }
  buf.write_string(
    "trailer\n<< /Size \{count} /Root 1 0 R >>\nstartxref\n\{xref_pos}\n%%EOF\n",
  )
  buf.to_string()
}

///|
pub impl @moongfx.Backend for PdfDocument with fn width(self) {
  self.width.ceil().to_int()
}

///|
pub impl @moongfx.Backend for PdfDocument with fn height(self) {
  self.height.ceil().to_int()
}

///|
pub impl @moongfx.Backend for PdfDocument with fn clear(self, color) {
  self.stream.reset()
  self.clip_depth = 0
  let (r, g, b) = color.to_srgb().components()
  self.stream.write_string(
    "\{fmt_num(Float::from_double(r))} \{fmt_num(Float::from_double(g))} \{fmt_num(Float::from_double(b))} rg " +
    "0 0 \{fmt_num(self.width)} \{fmt_num(self.height)} re f\n",
  )
}

///|
pub impl @moongfx.Backend for PdfDocument with fn fill_triangles(
  self,
  triangles,
  paint,
) {
  self.emit_triangles(triangles, paint)
}

///|
pub impl @moongfx.Backend for PdfDocument with fn fill_mask(
  _self,
  _mask,
  _source,
  _quad,
  _paint,
) {
  ()
}

///|
pub impl @moongfx.Backend for PdfDocument with fn draw_image(
  _self,
  _image,
  _quad,
  _opacity,
) {
  ()
}

///|
pub impl @moongfx.Backend for PdfDocument with fn push_clip(self, _mask) {
  self.stream.write_string("q\n")
  self.clip_depth += 1
}

///|
pub impl @moongfx.Backend for PdfDocument with fn pop_clip(self) {
  if self.clip_depth > 0 {
    self.stream.write_string("Q\n")
    self.clip_depth -= 1
  }
}

///|
pub impl @moongfx.Backend for PdfDocument with fn flush(_self) {
  ()
}
