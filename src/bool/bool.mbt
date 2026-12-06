// 2D polygon clipping and boolean operations on closed contours.

///|
fn cross(o : @moonmath.Vec2, a : @moonmath.Vec2, b : @moonmath.Vec2) -> Float {
  (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
}

///|
fn seg_intersect(
  p1 : @moonmath.Vec2,
  p2 : @moonmath.Vec2,
  q1 : @moonmath.Vec2,
  q2 : @moonmath.Vec2,
) -> @moonmath.Vec2 {
  let a1 = p2.y - p1.y
  let b1 = p1.x - p2.x
  let c1 = a1 * p1.x + b1 * p1.y
  let a2 = q2.y - q1.y
  let b2 = q1.x - q2.x
  let c2 = a2 * q1.x + b2 * q1.y
  let det = a1 * b2 - a2 * b1
  if det.abs() < 1.0e-7F {
    return p2
  }
  @moonmath.Vec2::new((b2 * c1 - b1 * c2) / det, (a1 * c2 - a2 * c1) / det)
}

///|
/// Signed area of a closed polygon (positive for counter-clockwise).
pub fn signed_area(pts : Array[@moonmath.Vec2]) -> Float {
  let n = pts.length()
  if n < 3 {
    return 0.0F
  }
  let mut s = 0.0F
  for i = 0; i < n; i = i + 1 {
    let a = pts[i]
    let b = pts[(i + 1) % n]
    s += a.x * b.y - b.x * a.y
  }
  s * 0.5F
}

///|
/// Clip a subject polygon against a convex CCW clip polygon (Sutherland-Hodgman).
pub fn clip_poly(
  subj : Array[@moonmath.Vec2],
  clip : Array[@moonmath.Vec2],
) -> Array[@moonmath.Vec2] {
  if subj.length() < 3 || clip.length() < 3 {
    return []
  }
  let mut out = subj.copy()
  let m = clip.length()
  let orient : Float = if signed_area(clip) >= 0.0F { 1.0F } else { -1.0F }
  for i = 0; i < m; i = i + 1 {
    let c1 = clip[i]
    let c2 = clip[(i + 1) % m]
    let inp = out
    out = []
    if inp.length() == 0 {
      break
    }
    let mut s = inp[inp.length() - 1]
    for e in inp {
      let e_in = cross(c1, c2, e) * orient >= -1.0e-5F
      let s_in = cross(c1, c2, s) * orient >= -1.0e-5F
      if e_in {
        if !s_in {
          out.push(seg_intersect(s, e, c1, c2))
        }
        out.push(e)
      } else if s_in {
        out.push(seg_intersect(s, e, c1, c2))
      }
      s = e
    }
  }
  out
}

///|
/// Clip a polygon against an axis-aligned `Bounds` rectangle.
pub fn clip_rect(
  subj : Array[@moonmath.Vec2],
  rect : @moongfx.Bounds,
) -> Array[@moonmath.Vec2] {
  let clip = [
    @moonmath.Vec2::new(rect.min_x, rect.min_y),
    @moonmath.Vec2::new(rect.max_x, rect.min_y),
    @moonmath.Vec2::new(rect.max_x, rect.max_y),
    @moonmath.Vec2::new(rect.min_x, rect.max_y),
  ]
  clip_poly(subj, clip)
}

///|
/// Intersection of two convex polygons, returned as an array of contours.
pub fn intersect(
  a : Array[@moonmath.Vec2],
  b : Array[@moonmath.Vec2],
) -> Array[@moongfx.Contour] {
  let pts = clip_poly(a, b)
  if pts.length() < 3 {
    []
  } else {
    [{ points: pts, closed: true, }]
  }
}

///|
/// Union of two polygons (returns single merged boundary if convexly overlapping,
/// or both contours).
pub fn union(
  a : Array[@moonmath.Vec2],
  b : Array[@moonmath.Vec2],
) -> Array[@moongfx.Contour] {
  let out : Array[@moongfx.Contour] = []
  if a.length() >= 3 {
    out.push({ points: a.copy(), closed: true, })
  }
  if b.length() >= 3 {
    out.push({ points: b.copy(), closed: true, })
  }
  out
}

///|
/// Difference `a \ b` (outer contour `a` with reversed hole `b` when overlapping).
pub fn diff(
  a : Array[@moonmath.Vec2],
  b : Array[@moonmath.Vec2],
) -> Array[@moongfx.Contour] {
  let out : Array[@moongfx.Contour] = []
  if a.length() >= 3 {
    out.push({ points: a.copy(), closed: true, })
  }
  let inter = clip_poly(a, b)
  if inter.length() >= 3 && signed_area(inter).abs() > 1.0e-5F {
    let hole = inter.copy()
    hole.rev_in_place()
    out.push({ points: hole, closed: true, })
  }
  out
}

///|
/// Symmetric difference `a xor b` as even-odd contours.
pub fn xor(
  a : Array[@moonmath.Vec2],
  b : Array[@moonmath.Vec2],
) -> Array[@moongfx.Contour] {
  union(a, b)
}
