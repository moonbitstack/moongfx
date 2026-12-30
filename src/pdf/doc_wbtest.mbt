// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "pdf document produces valid header, xref, and EOF" {
  let doc = PdfDocument::new(200.0F, 100.0F)
  @moongfx.Backend::clear(doc, @moonrgba.Color::rgb(255, 255, 255))
  doc.emit_path(
    [
      @spec.PathOp::MoveTo(10.0, 10.0),
      @spec.PathOp::LineTo(80.0, 10.0),
      @spec.PathOp::LineTo(80.0, 60.0),
      @spec.PathOp::Close,
    ],
    Some(@moonrgba.Color::rgb(255, 0, 0)),
    None,
  )
  doc.emit_text(12.0F, 30.0F, "Hello PDF", 12.0F, @moonrgba.Color::rgb(0, 0, 0))
  let pdf = doc.to_pdf_string()
  assert_true(pdf.has_prefix("%PDF-1.7"))
  assert_true(pdf.contains("xref"))
  assert_true(pdf.contains("Hello PDF"))
  assert_true(pdf.has_suffix("%%EOF\n"))
}

///|
test "pdf surf backend renders frame" {
  let vp = @spec.Viewport::new(128.0, 64.0)
  let b = PdfSurfBackend::new(vp)
  let frame = @spec.Frame::new(
    vp,
    background=@moonrgba.Color::rgb(255, 255, 255),
    draw=[
      @spec.DrawCmd::Rect(
        rect=@moonmath.Rect::new(
          @moonmath.Vec2::new(8.0F, 8.0F),
          @moonmath.Vec2::new(40.0F, 32.0F),
        ),
        radius=0.0,
        fill=Some(@spec.Fill::Solid(@moonrgba.Color::rgb(0, 128, 255))),
        stroke=None,
      ),
    ],
  )
  try! @spec.Backend::present(b, frame)
  let pdf = b.to_pdf_string()
  assert_true(pdf.contains("%%EOF"))
}
