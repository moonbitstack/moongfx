// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "oklab roundtrip and perceptual mix" {
  let c = @moonrgba.Color::rgb(64, 180, 220)
  let back = @moongfx.to_oklab(c).to_color()
  let (r0, g0, b0) = c.to_srgb().components()
  let (r1, g1, b1) = back.to_srgb().components()
  assert_true((r0 - r1).abs() < 0.02)
  assert_true((g0 - g1).abs() < 0.02)
  assert_true((b0 - b1).abs() < 0.02)
  let mid = @moongfx.mix_oklab(
    @moonrgba.Color::rgb(0, 0, 255),
    @moonrgba.Color::rgb(255, 255, 0),
    0.5F,
  )
  assert_true(@moongfx.to_oklab(mid).l > 0.5)
  let oklch_mid = @moongfx.mix_oklch(
    @moonrgba.Color::rgb(255, 0, 0),
    @moonrgba.Color::rgb(0, 0, 255),
    0.5F,
  )
  assert_true(oklch_mid.alpha > 0.99)
}

///|
test "sweep gradient and mesh patch sample cleanly" {
  let sweep : @moongfx.SweepGradient = {
    centre: @moongfx.Vec2::new(50.0F, 50.0F),
    start_angle: 0.0F,
    ramp: @moongfx.Gradient::two(
      @moonrgba.Color::rgb(255, 0, 0),
      @moonrgba.Color::rgb(0, 255, 0),
    ),
  }
  let c = sweep.sample(@moongfx.Vec2::new(100.0F, 50.0F))
  assert_true(c.alpha > 0.99)
  let patch : @moongfx.MeshPatch = {
    c00: @moonrgba.Color::rgb(0, 0, 0),
    c10: @moonrgba.Color::rgb(255, 0, 0),
    c01: @moonrgba.Color::rgb(0, 255, 0),
    c11: @moonrgba.Color::rgb(255, 255, 0),
  }
  let p = patch.sample(0.5F, 0.5F)
  assert_true(@moongfx.to_oklab(p).l > 0.3)
}

///|
test "nine patch emits 9 slices" {
  let np = @moongfx.NinePatch::new(
    { min_x: 0.0F, min_y: 0.0F, max_x: 32.0F, max_y: 32.0F, },
    8.0F,
    8.0F,
    8.0F,
    8.0F,
  )
  let quads = np.emit({ min_x: 0.0F, min_y: 0.0F, max_x: 100.0F, max_y: 64.0F, })
  assert_eq(quads.length(), 9)
}

///|
test "variable_stroke produces positive area triangles" {
  let tris = @moongfx.variable_stroke([
    { point: @moongfx.Vec2::new(10.0F, 10.0F), width: 4.0F, },
    { point: @moongfx.Vec2::new(40.0F, 10.0F), width: 12.0F, },
    { point: @moongfx.Vec2::new(70.0F, 20.0F), width: 6.0F, },
  ])
  assert_true(tris.length() > 0)
  let mut area = 0.0F
  for t in tris {
    area += t.area().abs()
  }
  assert_true(area > 300.0F)
}
