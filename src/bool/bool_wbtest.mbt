///|
test "clip_poly, clip_rect, intersect, diff preserve area invariants" {
  let sq1 = [
    @moonmath.Vec2::new(0.0F, 0.0F),
    @moonmath.Vec2::new(4.0F, 0.0F),
    @moonmath.Vec2::new(4.0F, 4.0F),
    @moonmath.Vec2::new(0.0F, 4.0F),
  ]
  let sq2 = [
    @moonmath.Vec2::new(2.0F, 2.0F),
    @moonmath.Vec2::new(6.0F, 2.0F),
    @moonmath.Vec2::new(6.0F, 6.0F),
    @moonmath.Vec2::new(2.0F, 6.0F),
  ]
  let inter = intersect(sq1, sq2)
  assert_eq(inter.length(), 1)
  assert_true((signed_area(inter[0].points) - 4.0F).abs() < 1.0e-3F)

  let rect_clip = clip_rect(sq1, {
    min_x: 1.0F,
    min_y: 1.0F,
    max_x: 3.0F,
    max_y: 3.0F,
  })
  assert_true((signed_area(rect_clip) - 4.0F).abs() < 1.0e-3F)

  let d = diff(sq1, sq2)
  assert_eq(d.length(), 2)
  assert_true(
    (signed_area(d[0].points) + signed_area(d[1].points) - 12.0F).abs() <
    1.0e-3F,
  )
}
