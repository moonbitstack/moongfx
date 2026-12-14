///|
test "wrap_lines and layout_text with DemoFace GlyphSource" {
  let face = @moongfx.DemoFace::new()
  let box = TextBox::new(30.0F, align=Center, wrap=Word)
  let lines = layout_text(face, "ab cd ef", 10.0F, box)
  assert_true(lines.length() >= 2)
  assert_true(lines[0].y > 0.0F)
}

///|
test "bidi_runs and layout_text_bidi resolve LTR, RTL, and mixed runs" {
  let rtl = bidi_runs("שלום", base_dir=@shape.Direction::Rtl)
  assert_eq(rtl.length(), 1)
  assert_eq(rtl[0].direction, @shape.Direction::Rtl)

  let mixed = bidi_runs("hi שלום", base_dir=@shape.Direction::Ltr)
  assert_eq(mixed.length(), 2)
  assert_eq(mixed[0].direction, @shape.Direction::Ltr)
  assert_eq(mixed[1].direction, @shape.Direction::Rtl)

  let face = @moongfx.DemoFace::new()
  let box = TextBox::new(120.0F, wrap=NoWrap)
  let lines = layout_text_bidi(
    face,
    "ab של",
    10.0F,
    box,
    base_dir=@shape.Direction::Ltr,
  )
  assert_eq(lines.length(), 1)
  assert_eq(lines[0].text, "ab לש")
}
