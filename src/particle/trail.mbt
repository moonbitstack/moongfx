// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A timestamped vertex sample along a ribbon trail.
pub(all) struct TrailPoint {
  x : Float
  y : Float
  width : Float
  mut age : Float
}

///|
/// A ribbon trail vertex pair emitted for triangle-strip rendering.
pub(all) struct TrailVertex {
  lx : Float
  ly : Float
  rx : Float
  ry : Float
  alpha : Float
}

///|
/// Deterministic ribbon trail storing recent path samples with lifetime fade.
pub struct Trail {
  max_age : Float
  points : Array[TrailPoint]
}

///|
/// Create an empty ribbon trail whose samples fade out after `max_age` seconds.
pub fn Trail::new(max_age : Float) -> Trail {
  { max_age, points: [], }
}

///|
/// Number of live control points in the trail.
pub fn Trail::len(self : Trail) -> Int32 {
  self.points.length()
}

///|
/// Remove all control points from the trail.
pub fn Trail::clear(self : Trail) -> Unit {
  self.points.clear()
}

///|
/// Append a new ribbon sample point.
pub fn Trail::push(self : Trail, x : Float, y : Float, width : Float) -> Unit {
  self.points.push({ x, y, width, age: 0.0F, })
}

///|
/// Keep at most the `max_points` newest ribbon samples.
pub fn Trail::trim_to(self : Trail, max_points : Int32) -> Unit {
  if max_points <= 0 {
    self.points.clear()
    return
  }
  let drop = self.points.length() - max_points
  if drop <= 0 {
    return
  }
  let kept : Array[TrailPoint] = []
  for i = drop; i < self.points.length(); i = i + 1 {
    kept.push(self.points[i])
  }
  self.points.clear()
  for p in kept {
    self.points.push(p)
  }
}

///|
/// Total world-space arc length of the live trail polyline.
pub fn Trail::length_world(self : Trail) -> Float {
  let n = self.points.length()
  if n < 2 {
    return 0.0F
  }
  let mut total = 0.0F
  for i = 0; i < n - 1; i = i + 1 {
    let dx = self.points[i + 1].x - self.points[i].x
    let dy = self.points[i + 1].y - self.points[i].y
    total += (dx * dx + dy * dy).sqrt()
  }
  total
}

///|
/// Advance sample ages by `dt` and drop expired points.
pub fn Trail::step(self : Trail, dt : Float) -> Unit {
  if dt <= 0.0F {
    return
  }
  let kept : Array[TrailPoint] = []
  for p in self.points {
    let next_age = p.age + dt
    if next_age < self.max_age {
      kept.push({ x: p.x, y: p.y, width: p.width, age: next_age, })
    }
  }
  self.points.clear()
  for p in kept {
    self.points.push(p)
  }
}

///|
/// Build tapered left/right ribbon vertices for triangle-strip rendering.
pub fn Trail::strip(self : Trail) -> Array[TrailVertex] {
  let n = self.points.length()
  if n < 2 {
    return []
  }
  let out : Array[TrailVertex] = []
  for i = 0; i < n; i = i + 1 {
    let p = self.points[i]
    let (dx, dy) = if i == 0 {
      (self.points[1].x - p.x, self.points[1].y - p.y)
    } else if i == n - 1 {
      (p.x - self.points[n - 2].x, p.y - self.points[n - 2].y)
    } else {
      (
        self.points[i + 1].x - self.points[i - 1].x,
        self.points[i + 1].y - self.points[i - 1].y,
      )
    }
    let len = (dx * dx + dy * dy).sqrt()
    let (nx, ny) = if len > 1.0e-6F {
      (-dy / len, dx / len)
    } else {
      (0.0F, 1.0F)
    }
    let fade = if self.max_age > 0.0F {
      let f = 1.0F - p.age / self.max_age
      if f < 0.0F {
        0.0F
      } else {
        f
      }
    } else {
      1.0F
    }
    let half = p.width * 0.5F * fade
    out.push({
      lx: p.x + nx * half,
      ly: p.y + ny * half,
      rx: p.x - nx * half,
      ry: p.y - ny * half,
      alpha: fade,
    })
  }
  out
}

///|
/// Build ribbon vertices paired with normalized arc-length coordinate `u` in `[0, 1]`.
pub fn Trail::sample_uv(self : Trail) -> Array[(TrailVertex, Float)] {
  let verts = self.strip()
  let n = verts.length()
  if n < 2 {
    return []
  }
  let denom = Float::from_int(n - 1)
  let out : Array[(TrailVertex, Float)] = []
  for i = 0; i < n; i = i + 1 {
    out.push((verts[i], Float::from_int(i) / denom))
  }
  out
}
