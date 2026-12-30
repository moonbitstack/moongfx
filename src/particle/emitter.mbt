// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Geometric source shape for deterministic particle emission.
pub(all) enum EmitterShape {
  Point(Float, Float)
  Line(Float, Float, Float, Float)
  Ring(Float, Float, Float)
  Cone(Float, Float, Float, Float)
}

///|
/// Configurable emitter driving a `ParticleSystem` with explicit `dt`.
pub struct Emitter {
  shape : EmitterShape
  rate : Float
  speed : Float
  life : Float
  mut accum : Float
}

///|
/// Create a new emitter spawning `rate` particles per second.
pub fn Emitter::new(
  shape : EmitterShape,
  rate : Float,
  speed : Float,
  life : Float,
) -> Emitter {
  { shape, rate, speed, life, accum: 0.0F, }
}

///|
/// Emit particles deterministically into `sys` over timestep `dt`.
pub fn Emitter::emit(self : Emitter, sys : ParticleSystem, dt : Float) -> Int32 {
  if dt <= 0.0F || self.rate <= 0.0F || self.life <= 0.0F {
    return 0
  }
  self.accum += self.rate * dt
  let count = self.accum.floor().to_int()
  self.accum -= Float::from_int(count)
  let two_pi = 6.283185307179586F
  for _ in 0..<count {
    match self.shape {
      Point(x, y) => {
        let ang = sys.next_f32() * two_pi
        let vx = Float::from_double(@math.cos(ang.to_double())) * self.speed
        let vy = Float::from_double(@math.sin(ang.to_double())) * self.speed
        sys.spawn(x, y, vx, vy, self.life)
      }
      Line(x0, y0, x1, y1) => {
        let u = sys.next_f32()
        let x = x0 + (x1 - x0) * u
        let y = y0 + (y1 - y0) * u
        sys.spawn(x, y, 0.0F, -self.speed, self.life)
      }
      Ring(cx, cy, radius) => {
        let ang = sys.next_f32() * two_pi
        let dx = Float::from_double(@math.cos(ang.to_double()))
        let dy = Float::from_double(@math.sin(ang.to_double()))
        sys.spawn(
          cx + dx * radius,
          cy + dy * radius,
          dx * self.speed,
          dy * self.speed,
          self.life,
        )
      }
      Cone(x, y, dir, spread) => {
        let ang = dir + (sys.next_f32() - 0.5F) * spread
        let vx = Float::from_double(@math.cos(ang.to_double())) * self.speed
        let vy = Float::from_double(@math.sin(ang.to_double())) * self.speed
        sys.spawn(x, y, vx, vy, self.life)
      }
    }
  }
  count
}

///|
/// Exponential velocity damping affector.
pub struct Drag {
  factor : Float
}

///|
pub fn Drag::new(factor : Float) -> Drag {
  { factor, }
}

///|
pub impl Affector for Drag with fn apply(self, sys, dt) {
  let k = 1.0F - self.factor * dt
  let damp = if k < 0.0F { 0.0F } else { k }
  for i = 0; i < sys.vx.length(); i = i + 1 {
    sys.vx[i] = sys.vx[i] * damp
    sys.vy[i] = sys.vy[i] * damp
  }
}

///|
/// Tangential vortex swirl affector around `(cx, cy)`.
pub struct Vortex {
  cx : Float
  cy : Float
  strength : Float
}

///|
pub fn Vortex::new(cx : Float, cy : Float, strength : Float) -> Vortex {
  { cx, cy, strength, }
}

///|
pub impl Affector for Vortex with fn apply(self, sys, dt) {
  for i = 0; i < sys.px.length(); i = i + 1 {
    let dx = sys.px[i] - self.cx
    let dy = sys.py[i] - self.cy
    let d2 = dx * dx + dy * dy + 1.0F
    let inv = self.strength * dt / d2
    sys.vx[i] = sys.vx[i] - dy * inv
    sys.vy[i] = sys.vy[i] + dx * inv
  }
}

///|
/// Sample a scalar curve over normalized particle lifetime `u` in `[0, 1]`.
pub fn sample_size(start_size : Float, end_size : Float, u : Float) -> Float {
  let t = if u < 0.0F { 0.0F } else if u > 1.0F { 1.0F } else { u }
  start_size + (end_size - start_size) * t
}

///|
/// Linearly interpolate an RGBA tuple over normalized particle lifetime `u`.
pub fn sample_color(
  a : (Float, Float, Float, Float),
  b : (Float, Float, Float, Float),
  u : Float,
) -> (Float, Float, Float, Float) {
  let t = if u < 0.0F { 0.0F } else if u > 1.0F { 1.0F } else { u }
  (
    a.0 + (b.0 - a.0) * t,
    a.1 + (b.1 - a.1) * t,
    a.2 + (b.2 - a.2) * t,
    a.3 + (b.3 - a.3) * t,
  )
}
