// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Pure-vector PDF `moonsurf` backend with zero GPU dependency.
pub struct PdfSurfBackend {
  vp : @spec.Viewport
  doc : PdfDocument
}

///|
/// Create a `PdfSurfBackend` matching a `moonsurf` `Viewport`.
pub fn PdfSurfBackend::new(vp : @spec.Viewport) -> PdfSurfBackend {
  {
    vp,
    doc: PdfDocument::new(
      Float::from_double(vp.width),
      Float::from_double(vp.height),
    ),
  }
}

///|
/// Return the serialized ISO 32000-1 PDF 1.7 document string.
pub fn PdfSurfBackend::to_pdf_string(self : PdfSurfBackend) -> String {
  self.doc.to_pdf_string()
}

///|
fn fill_color(fill : @spec.Fill?) -> @moonrgba.Color? {
  match fill {
    Some(@spec.Fill::Solid(c)) => Some(c)
    Some(@spec.Fill::LinearGradient(stops~, ..)) =>
      if stops.is_empty() {
        None
      } else {
        Some(stops[0].color)
      }
    Some(@spec.Fill::RadialGradient(stops~, ..)) =>
      if stops.is_empty() {
        None
      } else {
        Some(stops[0].color)
      }
    None => None
  }
}

///|
fn PdfSurfBackend::draw_cmd(self : PdfSurfBackend, cmd : @spec.DrawCmd) -> Unit {
  match cmd {
    @spec.DrawCmd::Rect(rect~, fill~, stroke~, ..) => {
      let lo = rect.min()
      let hi = rect.max()
      let x0 = lo.x.to_double()
      let y0 = lo.y.to_double()
      let x1 = hi.x.to_double()
      let y1 = hi.y.to_double()
      self.doc.emit_path(
        [
          @spec.PathOp::MoveTo(x0, y0),
          @spec.PathOp::LineTo(x1, y0),
          @spec.PathOp::LineTo(x1, y1),
          @spec.PathOp::LineTo(x0, y1),
          @spec.PathOp::Close,
        ],
        fill_color(fill),
        stroke,
      )
    }
    @spec.DrawCmd::Path(ops~, fill~, stroke~) =>
      self.doc.emit_path(ops, fill_color(fill), stroke)
    @spec.DrawCmd::TextRun(x~, y~, text~, size~, color~, ..) =>
      self.doc.emit_text(
        Float::from_double(x),
        Float::from_double(y),
        text,
        Float::from_double(size),
        color,
      )
    @spec.DrawCmd::Retained(cmds~, ..) =>
      for sub in cmds {
        self.draw_cmd(sub)
      }
    @spec.DrawCmd::PushClip(_) =>
      @moongfx.Backend::push_clip(self.doc, @moongfx.Mask::new(1, 1))
    @spec.DrawCmd::PopClip => @moongfx.Backend::pop_clip(self.doc)
    _ => ()
  }
}

///|
pub impl @spec.Backend for PdfSurfBackend with fn name(_self) {
  "moongfx/pdf"
}

///|
pub impl @spec.Backend for PdfSurfBackend with fn viewport(self) {
  self.vp
}

///|
pub impl @spec.Backend for PdfSurfBackend with fn present(self, frame) {
  @moongfx.Backend::clear(self.doc, frame.background)
  for cmd in @lower.flatten(frame) {
    self.draw_cmd(cmd)
  }
}
