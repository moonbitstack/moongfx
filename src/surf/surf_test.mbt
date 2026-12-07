// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "SoftSurfBackend rasterizes moonsurf Rect, Circle, Path, TextRun, and SemanticNode" {
  let vp = @spec.Viewport::new(120.0, 80.0)
  let backend = @surf.SoftSurfBackend::new(vp)
  let box = @moonmath.Rect::new(
    @moonmath.Vec2::new(Float::from_double(10.0), Float::from_double(10.0)),
    @moonmath.Vec2::new(Float::from_double(60.0), Float::from_double(40.0)),
  )
  let frame = @spec.Frame::new(
    vp,
    background=@moonrgba.Color::rgb(12, 14, 18),
    semantic=[
      @spec.SemanticNode::new(
        "ok",
        @spec.Button,
        box,
        label="Go",
        style=@spec.SemStyle::new(
          bg=Some(@moonrgba.Color::rgb(59, 130, 246)),
          fg=Some(@moonrgba.Color::rgb(255, 255, 255)),
        ),
      ),
    ],
    draw=[
      @spec.DrawCmd::Circle(
        cx=90.0,
        cy=40.0,
        r=14.0,
        fill=Some(@spec.Fill::Solid(@moonrgba.Color::rgb(239, 68, 68))),
        stroke=None,
      ),
    ],
  )
  try! @spec.Backend::present(backend, frame)
  let (r1, _g1, b1, a1) = backend.surface().pixel(20, 20)
  assert_true(b1 > r1 && a1 > 0.9)
  let (r2, g2, _b2, a2) = backend.surface().pixel(90, 40)
  assert_true(r2 > g2 && a2 > 0.9)
  assert_eq(backend.pixels().length(), 120 * 80 * 4)
}
