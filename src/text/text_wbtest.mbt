///|
test "wrap_lines and layout_text with DemoFace GlyphSource" {
  let face = @moongfx.DemoFace::new()
  let box = TextBox::new(30.0F, align=Center, wrap=Word)
  let lines = layout_text(face, "ab cd ef", 10.0F, box)
  assert_true(lines.length() >= 2)
  assert_true(lines[0].y > 0.0F)
}
