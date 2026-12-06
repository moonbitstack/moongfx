///|
test "cdt triangulates square and preserves total area" {
  let pts = [
    @moonmath.Vec2::new(0.0F, 0.0F),
    @moonmath.Vec2::new(4.0F, 0.0F),
    @moonmath.Vec2::new(4.0F, 3.0F),
    @moonmath.Vec2::new(0.0F, 3.0F),
  ]
  let tris = cdt(pts, edges=[(0, 2)])
  assert_eq(tris.length(), 2)
  assert_true((area(tris) - 12.0F).abs() < 1.0e-4F)
}
