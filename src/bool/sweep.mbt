// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Boolean set operation on closed polygons.
#derive(Debug, Eq)
pub(all) enum BoolOp {
  Union
  Intersect
  Diff
  Xor
}

///|
priv struct Seg {
  a : @moonmath.Vec2
  b : @moonmath.Vec2
}

///|
fn normalize_ccw(pts : Array[@moonmath.Vec2]) -> Array[@moonmath.Vec2] {
  if pts.length() < 3 {
    return []
  }
  let out = pts.copy()
  if signed_area(out) < 0.0F {
    out.rev_in_place()
  }
  out
}

///|
fn point_in_poly(p : @moonmath.Vec2, poly : Array[@moonmath.Vec2]) -> Bool {
  let n = poly.length()
  let mut inside = false
  let mut j = n - 1
  for i = 0; i < n; i = i + 1 {
    let a = poly[i]
    let b = poly[j]
    let cond_y = (a.y > p.y) != (b.y > p.y)
    if cond_y {
      let x_int = (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x
      if p.x < x_int {
        inside = !inside
      }
    }
    j = i
  }
  inside
}

///|
fn seg_param_t(
  a : @moonmath.Vec2,
  b : @moonmath.Vec2,
  c : @moonmath.Vec2,
  d : @moonmath.Vec2,
) -> Float? {
  let r_x = b.x - a.x
  let r_y = b.y - a.y
  let s_x = d.x - c.x
  let s_y = d.y - c.y
  let denom = r_x * s_y - r_y * s_x
  if denom.abs() < 1.0e-7F {
    return None
  }
  let qpx = c.x - a.x
  let qpy = c.y - a.y
  let t = (qpx * s_y - qpy * s_x) / denom
  let u = (qpx * r_y - qpy * r_x) / denom
  if t > 1.0e-5F && t < 1.0F - 1.0e-5F && u >= -1.0e-5F && u <= 1.0F + 1.0e-5F {
    Some(t)
  } else {
    None
  }
}

///|
fn split_polygon_against(
  subj : Array[@moonmath.Vec2],
  other : Array[@moonmath.Vec2],
) -> Array[Seg] {
  let out : Array[Seg] = []
  let n = subj.length()
  let m = other.length()
  for i = 0; i < n; i = i + 1 {
    let a = subj[i]
    let b = subj[(i + 1) % n]
    let ts : Array[Float] = [0.0F, 1.0F]
    for j = 0; j < m; j = j + 1 {
      let c = other[j]
      let d = other[(j + 1) % m]
      match seg_param_t(a, b, c, d) {
        Some(t) => ts.push(t)
        None => ()
      }
    }
    ts.sort()
    let mut prev_t = ts[0]
    for k = 1; k < ts.length(); k = k + 1 {
      let cur_t = ts[k]
      if cur_t - prev_t > 1.0e-5F {
        let p0 = @moonmath.Vec2::new(
          a.x + (b.x - a.x) * prev_t,
          a.y + (b.y - a.y) * prev_t,
        )
        let p1 = @moonmath.Vec2::new(
          a.x + (b.x - a.x) * cur_t,
          a.y + (b.y - a.y) * cur_t,
        )
        out.push({ a: p0, b: p1, })
        prev_t = cur_t
      }
    }
  }
  out
}

///|
fn mid(s : Seg) -> @moonmath.Vec2 {
  @moonmath.Vec2::new((s.a.x + s.b.x) * 0.5F, (s.a.y + s.b.y) * 0.5F)
}

///|
fn close_pts(a : @moonmath.Vec2, b : @moonmath.Vec2) -> Bool {
  let dx = a.x - b.x
  let dy = a.y - b.y
  dx * dx + dy * dy < 1.0e-4F
}

///|
fn chain_segs(segs : Array[Seg]) -> Array[@moongfx.Contour] {
  let used = Array::make(segs.length(), false)
  let out : Array[@moongfx.Contour] = []
  for i = 0; i < segs.length(); i = i + 1 {
    if used[i] {
      continue
    }
    used[i] = true
    let pts : Array[@moonmath.Vec2] = [segs[i].a, segs[i].b]
    let mut cur = segs[i].b
    let start = segs[i].a
    let mut guard_n = segs.length() + 1
    while !close_pts(cur, start) && guard_n > 0 {
      guard_n -= 1
      let mut found = -1
      for j = 0; j < segs.length(); j = j + 1 {
        if !used[j] && close_pts(cur, segs[j].a) {
          found = j
          break
        }
      }
      if found < 0 {
        break
      }
      used[found] = true
      cur = segs[found].b
      if !close_pts(cur, start) {
        pts.push(cur)
      }
    }
    if pts.length() >= 3 {
      out.push({ points: pts, closed: true, })
    }
  }
  out
}

///|
/// General polygon boolean operation supporting convex and non-convex simple contours.
pub fn boolean(
  a_raw : Array[@moonmath.Vec2],
  b_raw : Array[@moonmath.Vec2],
  op : BoolOp,
) -> Array[@moongfx.Contour] {
  let a = normalize_ccw(a_raw)
  let b = normalize_ccw(b_raw)
  if a.is_empty() && b.is_empty() {
    return []
  }
  if a.is_empty() {
    return match op {
      Union | Xor => [{ points: b, closed: true, }]
      Intersect | Diff => []
    }
  }
  if b.is_empty() {
    return match op {
      Union | Xor | Diff => [{ points: a, closed: true, }]
      Intersect => []
    }
  }
  let sa = split_polygon_against(a, b)
  let sb = split_polygon_against(b, a)
  let kept : Array[Seg] = []
  for s in sa {
    let inside = point_in_poly(mid(s), b)
    match op {
      Union => if !inside { kept.push(s) }
      Intersect => if inside { kept.push(s) }
      Diff => if !inside { kept.push(s) }
      Xor => if inside { kept.push({ a: s.b, b: s.a, }) } else { kept.push(s) }
    }
  }
  for s in sb {
    let inside = point_in_poly(mid(s), a)
    match op {
      Union => if !inside { kept.push(s) }
      Intersect => if inside { kept.push(s) }
      Diff => if inside { kept.push({ a: s.b, b: s.a, }) }
      Xor => if inside { kept.push({ a: s.b, b: s.a, }) } else { kept.push(s) }
    }
  }
  chain_segs(kept)
}

///|
/// Intersection of two closed polygons, returned as closed contours.
pub fn intersect(
  a : Array[@moonmath.Vec2],
  b : Array[@moonmath.Vec2],
) -> Array[@moongfx.Contour] {
  boolean(a, b, Intersect)
}

///|
/// Union of two closed polygons, merging overlapping boundaries.
pub fn union(
  a : Array[@moonmath.Vec2],
  b : Array[@moonmath.Vec2],
) -> Array[@moongfx.Contour] {
  boolean(a, b, Union)
}

///|
/// Difference `a \ b` as closed contours.
pub fn diff(
  a : Array[@moonmath.Vec2],
  b : Array[@moonmath.Vec2],
) -> Array[@moongfx.Contour] {
  boolean(a, b, Diff)
}

///|
/// Symmetric difference `a xor b` as closed contours.
pub fn xor(
  a : Array[@moonmath.Vec2],
  b : Array[@moonmath.Vec2],
) -> Array[@moongfx.Contour] {
  boolean(a, b, Xor)
}

///|
/// Remove nearly collinear or duplicate consecutive vertices from a contour.
pub fn simplify(
  pts : Array[@moonmath.Vec2],
  eps~ : Float = 1.0e-4F,
) -> Array[@moonmath.Vec2] {
  let n = pts.length()
  if n < 3 {
    return pts.copy()
  }
  let out : Array[@moonmath.Vec2] = []
  for i = 0; i < n; i = i + 1 {
    let prev = pts[(i + n - 1) % n]
    let cur = pts[i]
    let next = pts[(i + 1) % n]
    if close_pts(cur, prev) {
      continue
    }
    if cross(prev, cur, next).abs() > eps {
      out.push(cur)
    }
  }
  out
}
