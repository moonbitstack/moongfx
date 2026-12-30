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
/// Append a new ribbon sample point.
pub fn Trail::push(self : Trail, x : Float, y : Float, width : Float) -> Unit {
  self.points.push({ x, y, width, age: 0.0F, })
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
