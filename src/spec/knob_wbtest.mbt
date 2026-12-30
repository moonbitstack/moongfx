// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "resolve render config respects preset < config < flat precedence" {
  let preset = RenderConfig::preview()
  let cfg : RenderOverrides = {
    ..RenderOverrides::empty(),
    tolerance: Some(0.1F),
    grad_space: Some(Oklch),
  }
  let flat : RenderOverrides = {
    ..RenderOverrides::empty(),
    tolerance: Some(0.05F),
    pdf_profile: Some(PdfA2b),
  }
  let out = resolve_render_config(preset, config=cfg, flat~)
  assert_eq(out.aa, Fast)
  assert_eq(out.tolerance, 0.05F)
  assert_eq(out.grad_space, Oklch)
  assert_eq(out.pdf_profile, PdfA2b)
  assert_eq(out.tile_size, 16)
}

///|
test "render config merge respects Wins::Base" {
  let m = @moonknob.Merge::new(Base)
  let out = m.combine(RenderConfig::preview(), RenderConfig::print())
  assert_eq(out, RenderConfig::preview())
  let m2 = @moonknob.Merge::new(Extra)
  let out2 = m2.combine(RenderConfig::preview(), RenderConfig::print())
  assert_eq(out2, RenderConfig::print())
}

///|
test "resolve stroke config and pdf config merge" {
  let cfg : StrokeOverrides = {
    ..StrokeOverrides::empty(),
    width: Some(3.0F),
    join: Some(Round),
  }
  let flat : StrokeOverrides = {
    ..StrokeOverrides::empty(),
    cap: Some(Square),
    width: Some(5.0F),
  }
  let s = resolve_stroke_config(StrokeConfig::default(), config=cfg, flat~)
  assert_eq(s.width, 5.0F)
  assert_eq(s.join, Round)
  assert_eq(s.cap, Square)
  assert_eq(s.miter_limit, 4.0F)
  let m = @moonknob.Merge::new(Extra)
  let pdf = m.combine(PdfConfig::default(), {
    ..PdfConfig::default(),
    profile: PdfA2b,
    compress: false,
  })
  assert_eq(pdf.profile, PdfA2b)
  assert_eq(pdf.compress, false)
  assert_eq(pdf.subset_fonts, true)
}
