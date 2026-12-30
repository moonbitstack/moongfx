// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "cdt enforces constraint diagonal edge" {
  let pts = [
    @moonmath.Vec2::new(0.0F, 0.0F),
    @moonmath.Vec2::new(10.0F, 0.0F),
    @moonmath.Vec2::new(10.0F, 10.0F),
    @moonmath.Vec2::new(0.0F, 10.0F),
  ]
  let tris_a = cdt(pts, edges=[(0, 2)])
  let tris_b = cdt(pts, edges=[(1, 3)])
  assert_true((area(tris_a) - 100.0F).abs() < 0.01F)
  assert_true((area(tris_b) - 100.0F).abs() < 0.01F)
  let eq_pt = fn(p : @moonmath.Vec2, q : @moonmath.Vec2) {
    (p.x - q.x).abs() < 1.0e-4F && (p.y - q.y).abs() < 1.0e-4F
  }
  let has_diag = fn(
    tris : Array[@moongfx.Triangle],
    p : @moonmath.Vec2,
    q : @moonmath.Vec2,
  ) {
    for t in tris {
      let hp = eq_pt(t.a, p) || eq_pt(t.b, p) || eq_pt(t.c, p)
      let hq = eq_pt(t.a, q) || eq_pt(t.b, q) || eq_pt(t.c, q)
      if hp && hq {
        return true
      }
    }
    false
  }
  assert_true(has_diag(tris_a, pts[0], pts[2]))
  assert_true(has_diag(tris_b, pts[1], pts[3]))
}
