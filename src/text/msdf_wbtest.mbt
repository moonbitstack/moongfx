// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "msdf median and sdf_from_mask" {
  assert_eq(median3(0.2F, 0.8F, 0.5F), 0.5F)
  assert_true(sample_msdf(0.9F, 0.9F, 0.1F) > 0.9F)
  assert_true(sample_msdf(0.1F, 0.1F, 0.9F) < 0.1F)
  let m = @moongfx.Mask::new(7, 7)
  m.set(3, 3, 255)
  let sdf = sdf_from_mask(m, spread=2.0F)
  assert_true(sdf.at(3, 3) > sdf.at(0, 0))
}

///|
test "rich paragraph layout and hit test" {
  let src = @moongfx.DemoFace::new()
  let st : RichStyle = {
    size: 12.0F,
    bold: false,
    italic: false,
    decoration: Underline,
  }
  let runs = layout_rich(src, [
    { text: "Hello ", style: st, },
    { text: "World", style: st, },
  ])
  assert_eq(runs.length(), 2)
  assert_true(runs[1].x > 0.0F)
  match hit_rich(src, runs, 0.0F) {
    Some((span_idx, _)) => assert_eq(span_idx, 0)
    None => fail("expected hit")
  }
}
