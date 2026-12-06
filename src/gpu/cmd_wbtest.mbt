///|
test "Encode::push_triangles emits vertices, indices, and DrawCmd" {
  let enc = Encode::new()
  let tris : Array[@moongfx.Triangle] = [
    {
      a: @moonmath.Vec2::new(0.0F, 0.0F),
      b: @moonmath.Vec2::new(2.0F, 0.0F),
      c: @moonmath.Vec2::new(0.0F, 2.0F),
    },
  ]
  enc.push_triangles(tris, @moonrgba.Color::rgb(255, 0, 0))
  assert_eq(enc.vertices.length(), 3)
  assert_eq(enc.indices.length(), 3)
  assert_eq(enc.cmds.length(), 1)
  assert_eq(enc.cmds[0].index_count, 3)
}
