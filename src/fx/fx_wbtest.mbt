///|
test "box_blur, gauss_blur, and drop_shadow" {
  let m = @moongfx.Mask::new(9, 9)
  m.set(4, 4, 255)
  let b = box_blur(m, 1)
  assert_true(b.at(4, 4) > 0 && b.at(4, 4) < 255)
  let g = gauss_blur(m, 1.0)
  assert_true(g.at(4, 4) > g.at(3, 4))
  let sh = drop_shadow(m, 2, 1, 1.0)
  assert_true(sh.at(6, 5) > sh.at(4, 4))
}
