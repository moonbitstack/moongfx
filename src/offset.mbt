// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A pressure- or velocity-sampled point for variable-width stroke expansion.
#derive(Debug)
pub(all) struct WidthSample {
  point : Vec2
  width : Float
}

///|
fn perp(d : Vec2) -> Vec2 {
  Vec2::new(-d.y, d.x)
}

///|
let coincident : Float = 1.0e-4

///|
fn clean_points(points : Array[Vec2], closed : Bool) -> Array[Vec2] {
  let kept : Array[Vec2] = []
  for p in points {
    let repeated = if kept.length() == 0 {
      false
    } else {
      kept[kept.length() - 1].distance_squared(p) <= coincident * coincident
    }
    if !repeated {
      kept.push(p)
    }
  }
  if closed {
    while kept.length() > 1 &&
          kept[kept.length() - 1].distance_squared(kept[0]) <=
          coincident * coincident {
      let _ = kept.pop()
    }
  }
  kept
}

///|
fn directions(points : Array[Vec2], closed : Bool) -> Array[Vec2] {
  let out : Array[Vec2] = []
  let count = points.length()
  let last = if closed { count } else { count - 1 }
  for i in 0..<last {
    let next = points[(i + 1) % count]
    out.push((next - points[i]).normalize())
  }
  out
}

///|
fn arc_points(
  centre : Vec2,
  radius : Float,
  start : Float,
  sweep : Float,
  tolerance : Float,
  into : Array[Vec2],
) -> Unit {
  let step = arc_step(radius, tolerance)
  let count = (sweep.abs() / step).ceil().to_int()
  let count = if count < 1 { 1 } else { count }
  let delta = sweep / as_float(count)
  for i in 1..<count {
    let angle = start + delta * as_float(i)
    into.push(
      Vec2::new(
        centre.x + radius * @math.cosf(angle),
        centre.y + radius * @math.sinf(angle),
      ),
    )
  }
}

///|
fn shortest_sweep(a : Float, b : Float) -> Float {
  let mut sweep : Float = b - a
  while sweep > half_turn {
    sweep = sweep - full_turn
  }
  while sweep <= -half_turn {
    sweep = sweep + full_turn
  }
  sweep
}

///|
fn join_at(
  p : Vec2,
  before : Vec2,
  after : Vec2,
  side : Float,
  half : Float,
  style : Stroke,
  into : Array[Vec2],
) -> Unit {
  let n1 = perp(before).scale(side)
  let n2 = perp(after).scale(side)
  let denominator : Float = 1.0 + n1.dot(n2)
  if denominator < 1.0e-4 {
    into.push(p + n1.scale(half))
    into.push(p + n2.scale(half))
    return
  }
  let meet = p + (n1 + n2).scale(half / denominator)
  let outer = before.cross(after) * side < 0.0
  if !outer {
    if meet.distance(p) > half * 2.0 {
      into.push(p + n1.scale(half))
      into.push(p + n2.scale(half))
    } else {
      into.push(meet)
    }
    return
  }
  match style.join {
    Bevel => {
      into.push(p + n1.scale(half))
      into.push(p + n2.scale(half))
    }
    Miter => {
      let cosine : Float = 1.0 + before.dot(after)
      let positive : Float = if cosine < 0.0 { 0.0 } else { cosine }
      let sine_half : Float = positive.sqrt() / 1.4142135
      let ratio : Float = 1.0 / sine_half
      if ratio <= style.miter_limit {
        into.push(meet)
      } else {
        into.push(p + n1.scale(half))
        into.push(p + n2.scale(half))
      }
    }
    Round => {
      let start = @math.atan2f(n1.y, n1.x)
      let end = @math.atan2f(n2.y, n2.x)
      arc_points(
        p,
        half,
        start,
        shortest_sweep(start, end),
        style.tolerance,
        into,
      )
      into.push(p + n2.scale(half))
    }
  }
}

///|
fn offset_side(
  points : Array[Vec2],
  dirs : Array[Vec2],
  closed : Bool,
  side : Float,
  style : Stroke,
  into : Array[Vec2],
) -> Unit {
  let half : Float = style.width / 2.0
  let count = points.length()
  for i in 0..<count {
    let p = points[i]
    if closed {
      join_at(
        p,
        dirs[(i + count - 1) % count],
        dirs[i],
        side,
        half,
        style,
        into,
      )
    } else if i == 0 {
      into.push(p + perp(dirs[0]).scale(side * half))
    } else if i == count - 1 {
      into.push(p + perp(dirs[count - 2]).scale(side * half))
    } else {
      join_at(p, dirs[i - 1], dirs[i], side, half, style, into)
    }
  }
}

///|
fn cap_points(
  p : Vec2,
  dir : Vec2,
  half : Float,
  style : Stroke,
  at_start : Bool,
  into : Array[Vec2],
) -> Unit {
  let normal = perp(dir)
  let forward = if at_start { dir.scale(-1.0) } else { dir }
  let first : Float = if at_start { -1.0 } else { 1.0 }
  match style.cap {
    Butt => ()
    Square => {
      into.push(p + normal.scale(half * first) + forward.scale(half))
      into.push(p - normal.scale(half * first) + forward.scale(half))
    }
    Round => {
      let start_point = p + normal.scale(half * first)
      let finish = p - normal.scale(half * first)
      let start = @math.atan2f(start_point.y - p.y, start_point.x - p.x)
      arc_points(p, half, start, -half_turn, style.tolerance, into)
      into.push(finish)
    }
  }
}

///|
fn outlines(
  points : Array[Vec2],
  closed : Bool,
  style : Stroke,
  into : Array[Contour],
) -> Unit {
  let dirs = directions(points, closed)
  if dirs.length() == 0 {
    return
  }
  let half = style.width / 2.0
  let left : Array[Vec2] = []
  let right : Array[Vec2] = []
  offset_side(points, dirs, closed, 1.0, style, left)
  offset_side(points, dirs, closed, -1.0, style, right)
  if closed {
    into.push({ points: left, closed: true, })
    let reversed : Array[Vec2] = []
    for i in 1..<=right.length() {
      reversed.push(right[right.length() - i])
    }
    into.push({ points: reversed, closed: true, })
    return
  }
  let poly : Array[Vec2] = []
  for p in left {
    poly.push(p)
  }
  cap_points(
    points[points.length() - 1],
    dirs[dirs.length() - 1],
    half,
    style,
    false,
    poly,
  )
  for i in 1..<=right.length() {
    poly.push(right[right.length() - i])
  }
  cap_points(points[0], dirs[0], half, style, true, poly)
  into.push({ points: poly, closed: true, })
}

///|
/// Expand a variable-width stroke with per-sample widths and smooth round caps.
pub fn variable_stroke(
  samples : Array[WidthSample],
  tolerance~ : Float = 0.25,
) -> Array[Triangle] {
  if samples.length() < 2 {
    return []
  }
  let pts = samples.map(fn(s) { s.point })
  let dirs = directions(pts, false)
  let count = samples.length()
  let left : Array[Vec2] = []
  let right : Array[Vec2] = []
  for i in 0..<count {
    let dir = if i == 0 {
      dirs[0]
    } else if i == count - 1 {
      dirs[count - 2]
    } else {
      let sum = dirs[i - 1] + dirs[i]
      if sum.length_squared() > 1.0e-6 {
        sum.normalize()
      } else {
        dirs[i]
      }
    }
    let n = perp(dir)
    let half = (if samples[i].width > 0.0 { samples[i].width } else { 0.0 }) *
      0.5
    left.push(samples[i].point + n.scale(half))
    right.push(samples[i].point - n.scale(half))
  }
  let cap_style = Stroke::new(1.0).with_cap(Round)
  let poly : Array[Vec2] = []
  for p in left {
    poly.push(p)
  }
  let end_half = (if samples[count - 1].width > 0.0 {
      samples[count - 1].width
    } else {
      0.0
    }) *
    0.5
  if end_half > 0.0 {
    cap_points(
      samples[count - 1].point,
      dirs[count - 2],
      end_half,
      cap_style.with_tolerance(Flatten::new(tolerance)),
      false,
      poly,
    )
  }
  for i in 1..<=right.length() {
    poly.push(right[right.length() - i])
  }
  let start_half = (if samples[0].width > 0.0 { samples[0].width } else { 0.0 }) *
    0.5
  if start_half > 0.0 {
    cap_points(
      samples[0].point,
      dirs[0],
      start_half,
      cap_style.with_tolerance(Flatten::new(tolerance)),
      true,
      poly,
    )
  }
  fill_contours([{ points: poly, closed: true, }], NonZero)
}
