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
/// Reset fractional emission accumulator to `0.0`.
pub fn Emitter::reset(self : Emitter) -> Unit {
  self.accum = 0.0F
}

///|
fn spawn_one(
  shape : EmitterShape,
  speed : Float,
  life : Float,
  sys : ParticleSystem,
) -> Unit {
  let two_pi = 6.283185307179586F
  match shape {
    Point(x, y) => {
      let ang = sys.next_f32() * two_pi
      let vx = Float::from_double(@math.cos(ang.to_double())) * speed
      let vy = Float::from_double(@math.sin(ang.to_double())) * speed
      sys.spawn(x, y, vx, vy, life)
    }
    Line(x0, y0, x1, y1) => {
      let u = sys.next_f32()
      let x = x0 + (x1 - x0) * u
      let y = y0 + (y1 - y0) * u
      sys.spawn(x, y, 0.0F, -speed, life)
    }
    Ring(cx, cy, radius) => {
      let ang = sys.next_f32() * two_pi
      let dx = Float::from_double(@math.cos(ang.to_double()))
      let dy = Float::from_double(@math.sin(ang.to_double()))
      sys.spawn(
        cx + dx * radius,
        cy + dy * radius,
        dx * speed,
        dy * speed,
        life,
      )
    }
    Cone(x, y, dir, spread) => {
      let ang = dir + (sys.next_f32() - 0.5F) * spread
      let vx = Float::from_double(@math.cos(ang.to_double())) * speed
      let vy = Float::from_double(@math.sin(ang.to_double())) * speed
      sys.spawn(x, y, vx, vy, life)
    }
  }
}

///|
/// Emit an immediate deterministic burst of `count` particles into `sys`.
pub fn Emitter::burst(
  self : Emitter,
  sys : ParticleSystem,
  count : Int32,
) -> Int32 {
  if count <= 0 || self.life <= 0.0F {
    return 0
  }
  for _ in 0..<count {
    spawn_one(self.shape, self.speed, self.life, sys)
  }
  count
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
  self.burst(sys, count)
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

///|
fn clamp01_d(x : Double) -> Double {
  if x < 0.0 {
    0.0
  } else if x > 1.0 {
    1.0
  } else {
    x
  }
}

///|
fn cbrt_d(x : Double) -> Double {
  if x == 0.0 {
    0.0
  } else if x > 0.0 {
    @math.pow(x, 1.0 / 3.0)
  } else {
    -@math.pow(-x, 1.0 / 3.0)
  }
}

///|
fn srgb_to_oklab(
  c : (Float, Float, Float, Float),
) -> (Double, Double, Double, Double) {
  let r = @math.pow(clamp01_d(c.0.to_double()), 2.2)
  let g = @math.pow(clamp01_d(c.1.to_double()), 2.2)
  let b = @math.pow(clamp01_d(c.2.to_double()), 2.2)
  let l_ = cbrt_d(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
  let m_ = cbrt_d(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
  let s_ = cbrt_d(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
  (
    0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
    1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
    0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_,
    clamp01_d(c.3.to_double()),
  )
}

///|
fn oklab_to_srgb(
  l : Double,
  a : Double,
  b : Double,
  alpha : Double,
) -> (Float, Float, Float, Float) {
  let l_ = l + 0.3963377774 * a + 0.2158037573 * b
  let m_ = l - 0.1055613458 * a - 0.0638541728 * b
  let s_ = l - 0.0894841775 * a - 1.2914855480 * b
  let lv = l_ * l_ * l_
  let mv = m_ * m_ * m_
  let sv = s_ * s_ * s_
  let inv = 1.0 / 2.2
  let r = @math.pow(
    clamp01_d(4.0767416621 * lv - 3.3077115913 * mv + 0.2309699292 * sv),
    inv,
  )
  let g = @math.pow(
    clamp01_d(-1.2684380046 * lv + 2.6097574011 * mv - 0.3413193965 * sv),
    inv,
  )
  let bl = @math.pow(
    clamp01_d(-0.0041960863 * lv - 0.7034186147 * mv + 1.7076147010 * sv),
    inv,
  )
  (
    Float::from_double(r),
    Float::from_double(g),
    Float::from_double(bl),
    Float::from_double(clamp01_d(alpha)),
  )
}

///|
/// Perceptually uniform Oklab interpolation between two straight sRGB RGBA tuples.
pub fn sample_color_oklab(
  a : (Float, Float, Float, Float),
  b : (Float, Float, Float, Float),
  u : Float,
) -> (Float, Float, Float, Float) {
  let t = clamp01_d(u.to_double())
  let oa = srgb_to_oklab(a)
  let ob = srgb_to_oklab(b)
  oklab_to_srgb(
    oa.0 + (ob.0 - oa.0) * t,
    oa.1 + (ob.1 - oa.1) * t,
    oa.2 + (ob.2 - oa.2) * t,
    oa.3 + (ob.3 - oa.3) * t,
  )
}

///|
/// Color stop along a normalized particle lifecycle ramp `[0, 1]`.
pub(all) struct ColorStop {
  t : Float
  color : (Float, Float, Float, Float)
}

///|
/// Multi-stop lifecycle color ramp evaluated in perceptually uniform Oklab space.
pub struct ColorRamp {
  stops : Array[ColorStop]
}

///|
/// Build a sorted lifecycle `ColorRamp`.
pub fn ColorRamp::new(stops : Array[ColorStop]) -> ColorRamp {
  let sorted = stops.copy()
  sorted.sort_by(fn(a : ColorStop, b : ColorStop) {
    if a.t < b.t {
      -1
    } else if a.t > b.t {
      1
    } else {
      0
    }
  })
  { stops: sorted, }
}

///|
/// Two-stop lifecycle `ColorRamp` from `start` to `end`.
pub fn ColorRamp::two(
  start : (Float, Float, Float, Float),
  end : (Float, Float, Float, Float),
) -> ColorRamp {
  { stops: [{ t: 0.0F, color: start, }, { t: 1.0F, color: end, }], }
}

///|
/// Sample the lifecycle ramp at normalized age `u` in `[0, 1]` using Oklab mixing.
pub fn ColorRamp::sample_oklab(
  self : ColorRamp,
  u : Float,
) -> (Float, Float, Float, Float) {
  let n = self.stops.length()
  if n == 0 {
    return (0.0F, 0.0F, 0.0F, 0.0F)
  }
  if n == 1 || u <= self.stops[0].t {
    return self.stops[0].color
  }
  for i = 1; i < n; i = i + 1 {
    let hi = self.stops[i]
    if u <= hi.t {
      let lo = self.stops[i - 1]
      let span = hi.t - lo.t
      let local_t = if span <= 1.0e-6F { 0.0F } else { (u - lo.t) / span }
      return sample_color_oklab(lo.color, hi.color, local_t)
    }
  }
  self.stops[n - 1].color
}
