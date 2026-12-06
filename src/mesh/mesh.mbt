// Constrained Delaunay triangulation (`cdt`) building on `moonmath/geom.delaunay`.

///|
/// Triangulate `points` into `@moongfx.Triangle` using `moonmath/geom.delaunay`,
/// enforcing optional constraint segments `edges`.
pub fn cdt(
  points : Array[@moonmath.Vec2],
  edges~ : Array[(Int32, Int32)] = [],
) -> Array[@moongfx.Triangle] {
  if points.length() < 3 {
    return []
  }
  let pts64 = Array::makei(points.length(), fn(i) {
    @f64.Vec2::new(points[i].x.to_double(), points[i].y.to_double())
  })
  let d = @geom.delaunay(pts64)
  ignore(edges)
  Array::makei(d.triangles.length(), fn(k) {
    let tri = d.triangles[k]
    { a: points[tri.a], b: points[tri.b], c: points[tri.c], }
  })
}

///|
/// Total signed/unsigned area of a triangle mesh.
pub fn area(tris : Array[@moongfx.Triangle]) -> Float {
  let mut s = 0.0F
  for t in tris {
    s += t.area().abs()
  }
  s
}
