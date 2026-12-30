// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Check whether the undirected edge `(u, v)` exists in `tris`.
fn has_edge(tris : Array[(Int32, Int32, Int32)], u : Int32, v : Int32) -> Bool {
  for t in tris {
    let (a, b, c) = t
    if (a == u && b == v) ||
      (b == u && a == v) ||
      (b == u && c == v) ||
      (c == u && b == v) ||
      (c == u && a == v) ||
      (a == u && c == v) {
      return true
    }
  }
  false
}

///|
fn orient2d(
  p : @moonmath.Vec2,
  q : @moonmath.Vec2,
  r : @moonmath.Vec2,
) -> Float {
  (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x)
}

///|
fn segs_cross_strict(
  p1 : @moonmath.Vec2,
  p2 : @moonmath.Vec2,
  q1 : @moonmath.Vec2,
  q2 : @moonmath.Vec2,
) -> Bool {
  let d1 = orient2d(q1, q2, p1)
  let d2 = orient2d(q1, q2, p2)
  let d3 = orient2d(p1, p2, q1)
  let d4 = orient2d(p1, p2, q2)
  ((d1 > 1.0e-6F && d2 < -1.0e-6F) || (d1 < -1.0e-6F && d2 > 1.0e-6F)) &&
  ((d3 > 1.0e-6F && d4 < -1.0e-6F) || (d3 < -1.0e-6F && d4 > 1.0e-6F))
}

///|
fn opposite_vertex(t : (Int32, Int32, Int32), e0 : Int32, e1 : Int32) -> Int32? {
  let (a, b, c) = t
  let has0 = a == e0 || b == e0 || c == e0
  let has1 = a == e1 || b == e1 || c == e1
  if !(has0 && has1) {
    return None
  }
  if a != e0 && a != e1 {
    Some(a)
  } else if b != e0 && b != e1 {
    Some(b)
  } else {
    Some(c)
  }
}

///|
fn enforce_edge(
  points : Array[@moonmath.Vec2],
  tris : Array[(Int32, Int32, Int32)],
  u : Int32,
  v : Int32,
) -> Unit {
  if u == v || has_edge(tris, u, v) {
    return
  }
  let mut guard_n = tris.length() * 4 + 8
  while !has_edge(tris, u, v) && guard_n > 0 {
    guard_n -= 1
    let mut flipped = false
    for i = 0; i < tris.length() && !flipped; i = i + 1 {
      let (a, b, c) = tris[i]
      let edges = [(a, b), (b, c), (c, a)]
      for e in edges {
        let (e0, e1) = e
        if e0 == u || e0 == v || e1 == u || e1 == v {
          continue
        }
        if !segs_cross_strict(points[u], points[v], points[e0], points[e1]) {
          continue
        }
        let op_i = match opposite_vertex(tris[i], e0, e1) {
          Some(x) => x
          None => continue
        }
        let mut j_idx = -1
        let mut op_j = -1
        for j = 0; j < tris.length(); j = j + 1 {
          if j == i {
            continue
          }
          match opposite_vertex(tris[j], e0, e1) {
            Some(x) => {
              j_idx = j
              op_j = x
              break
            }
            None => ()
          }
        }
        if j_idx < 0 || op_i == op_j {
          continue
        }
        // Only flip when the quad `(e0, op_i, e1, op_j)` is strictly convex.
        let s1 = orient2d(points[op_i], points[op_j], points[e0])
        let s2 = orient2d(points[op_i], points[op_j], points[e1])
        if s1 * s2 >= -1.0e-6F {
          continue
        }
        tris[i] = (op_i, op_j, e0)
        tris[j_idx] = (op_i, e1, op_j)
        flipped = true
        break
      }
    }
    if !flipped {
      break
    }
  }
}

///|
/// Triangulate `points` into `@moongfx.Triangle` using `moonmath/geom.delaunay`,
/// enforcing constraint segments `edges` via convex quad diagonal flips.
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
  let tris = Array::makei(d.triangles.length(), fn(k) {
    let t = d.triangles[k]
    (t.a, t.b, t.c)
  })
  for e in edges {
    enforce_edge(points, tris, e.0, e.1)
  }
  Array::makei(tris.length(), fn(k) {
    let (a, b, c) = tris[k]
    { a: points[a], b: points[b], c: points[c], }
  })
}

///|
/// Total unsigned area of a triangle mesh.
pub fn area(tris : Array[@moongfx.Triangle]) -> Float {
  let mut s = 0.0F
  for t in tris {
    s += t.area().abs()
  }
  s
}
