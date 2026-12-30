// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "color matrix and blend modes" {
  let (r, g, b, a) = ColorMatrix::invert().apply(0.2F, 0.5F, 0.8F, 1.0F)
  assert_true((r - 0.8F).abs() < 1.0e-4F)
  assert_true((g - 0.5F).abs() < 1.0e-4F)
  assert_true((b - 0.2F).abs() < 1.0e-4F)
  assert_true((a - 1.0F).abs() < 1.0e-4F)
  let over = blend_premul(
    SrcOver,
    (0.5F, 0.0F, 0.0F, 0.5F),
    (0.0F, 0.0F, 1.0F, 1.0F),
  )
  assert_true((over.0 - 0.5F).abs() < 1.0e-4F)
  assert_true((over.2 - 0.5F).abs() < 1.0e-4F)
  assert_true((over.3 - 1.0F).abs() < 1.0e-4F)
  let mul = blend_premul(
    Multiply,
    (0.5F, 1.0F, 0.0F, 1.0F),
    (0.5F, 0.5F, 1.0F, 1.0F),
  )
  assert_true((mul.0 - 0.25F).abs() < 1.0e-4F)
  let clr = blend_premul(
    Clear,
    (1.0F, 1.0F, 1.0F, 1.0F),
    (1.0F, 1.0F, 1.0F, 1.0F),
  )
  assert_eq(clr.3, 0.0F)
}

///|
test "morphological dilate and erode" {
  let m = @moongfx.Mask::new(5, 5)
  m.set(2, 2, 255)
  let d = dilate(m, 1)
  assert_eq(d.at(1, 1), 255)
  let e = erode(d, 1)
  assert_eq(e.at(2, 2), 255)
  assert_eq(e.at(0, 0), 0)
}
