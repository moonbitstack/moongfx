// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "boolean algebra identity on overlapping squares" {
  let a = [
    @moonmath.Vec2::new(0.0F, 0.0F),
    @moonmath.Vec2::new(10.0F, 0.0F),
    @moonmath.Vec2::new(10.0F, 10.0F),
    @moonmath.Vec2::new(0.0F, 10.0F),
  ]
  let b = [
    @moonmath.Vec2::new(5.0F, 5.0F),
    @moonmath.Vec2::new(15.0F, 5.0F),
    @moonmath.Vec2::new(15.0F, 15.0F),
    @moonmath.Vec2::new(5.0F, 15.0F),
  ]
  let u = union(a, b)
  let i = intersect(a, b)
  let d = diff(a, b)
  let x = xor(a, b)
  let mut area_u = 0.0F
  for c in u {
    area_u += signed_area(c.points).abs()
  }
  let mut area_i = 0.0F
  for c in i {
    area_i += signed_area(c.points).abs()
  }
  let mut area_d = 0.0F
  for c in d {
    area_d += signed_area(c.points).abs()
  }
  let mut area_x = 0.0F
  for c in x {
    area_x += signed_area(c.points).abs()
  }
  assert_true((area_i - 25.0F).abs() < 0.01F)
  assert_true((area_u - 175.0F).abs() < 0.01F)
  assert_true((area_u + area_i - 200.0F).abs() < 0.01F)
  assert_true((area_d - 75.0F).abs() < 0.01F)
  assert_true(area_x > 100.0F)
}

///|
test "clip_rect trims polygon" {
  let sq = [
    @moonmath.Vec2::new(0.0F, 0.0F),
    @moonmath.Vec2::new(10.0F, 0.0F),
    @moonmath.Vec2::new(10.0F, 10.0F),
    @moonmath.Vec2::new(0.0F, 10.0F),
  ]
  let out = clip_rect(sq, {
    min_x: 2.0F,
    min_y: 2.0F,
    max_x: 8.0F,
    max_y: 8.0F,
  })
  assert_true((signed_area(out).abs() - 36.0F).abs() < 0.01F)
}

///|
test "simplify drops collinear midpoint" {
  let pts = [
    @moonmath.Vec2::new(0.0F, 0.0F),
    @moonmath.Vec2::new(5.0F, 0.0F),
    @moonmath.Vec2::new(10.0F, 0.0F),
    @moonmath.Vec2::new(10.0F, 10.0F),
    @moonmath.Vec2::new(0.0F, 10.0F),
  ]
  assert_eq(simplify(pts).length(), 4)
}
