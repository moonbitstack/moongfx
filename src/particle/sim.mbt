// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Open force/affector extension contract for deterministic particle simulation.
pub(open) trait Affector {
  fn apply(Self, ParticleSystem, Float) -> Unit
}

///|
/// Structure-of-Arrays (SoA) deterministic 2D particle simulation.
pub struct ParticleSystem {
  px : Array[Float]
  py : Array[Float]
  vx : Array[Float]
  vy : Array[Float]
  age : Array[Float]
  life : Array[Float]
  mut rng : UInt32
}

///|
/// Create an empty `ParticleSystem` seeded with an explicit PRNG state.
pub fn ParticleSystem::new(seed~ : UInt32 = 0x12345678U) -> ParticleSystem {
  { px: [], py: [], vx: [], vy: [], age: [], life: [], rng: seed, }
}

///|
/// Create an empty `ParticleSystem` with pre-allocated SoA capacity.
pub fn ParticleSystem::with_capacity(
  cap : Int32,
  seed~ : UInt32 = 0x12345678U,
) -> ParticleSystem {
  let n = if cap < 0 { 0 } else { cap }
  {
    px: Array(capacity=n),
    py: Array(capacity=n),
    vx: Array(capacity=n),
    vy: Array(capacity=n),
    age: Array(capacity=n),
    life: Array(capacity=n),
    rng: seed,
  }
}

///|
/// Remove all live particles without resetting the PRNG stream.
pub fn ParticleSystem::clear(self : ParticleSystem) -> Unit {
  self.px.clear()
  self.py.clear()
  self.vx.clear()
  self.vy.clear()
  self.age.clear()
  self.life.clear()
}

///|
/// Number of currently live particles.
pub fn ParticleSystem::len(self : ParticleSystem) -> Int32 {
  self.px.length()
}

///|
/// Normalized age ratio in `[0, 1]` for particle `idx`.
pub fn ParticleSystem::age_ratio(self : ParticleSystem, idx : Int32) -> Float {
  if idx < 0 || idx >= self.age.length() || self.life[idx] <= 0.0F {
    return 0.0F
  }
  let r = self.age[idx] / self.life[idx]
  if r < 0.0F {
    0.0F
  } else if r > 1.0F {
    1.0F
  } else {
    r
  }
}

///|
/// Axis-aligned bounding box `(min_x, min_y, max_x, max_y)` of live particles.
pub fn ParticleSystem::bounds(
  self : ParticleSystem,
) -> (Float, Float, Float, Float)? {
  let n = self.px.length()
  if n == 0 {
    return None
  }
  let mut min_x = self.px[0]
  let mut max_x = self.px[0]
  let mut min_y = self.py[0]
  let mut max_y = self.py[0]
  for i = 1; i < n; i = i + 1 {
    let x = self.px[i]
    let y = self.py[i]
    if x < min_x {
      min_x = x
    }
    if x > max_x {
      max_x = x
    }
    if y < min_y {
      min_y = y
    }
    if y > max_y {
      max_y = y
    }
  }
  Some((min_x, min_y, max_x, max_y))
}

///|
/// Deterministic xorshift32 sample in `[0, 1)`.
pub fn ParticleSystem::next_f32(self : ParticleSystem) -> Float {
  let mut x = self.rng
  if x == 0U {
    x = 0x6D2B79F5U
  }
  x = x ^ (x << 13)
  x = x ^ (x >> 17)
  x = x ^ (x << 5)
  self.rng = x
  Float::from_int((x & 0x7FFFFFU).reinterpret_as_int()) / 8388608.0F
}

///|
/// Spawn a single particle with explicit position, velocity, and lifetime.
pub fn ParticleSystem::spawn(
  self : ParticleSystem,
  x : Float,
  y : Float,
  vx : Float,
  vy : Float,
  life : Float,
) -> Unit {
  if life <= 0.0F {
    return
  }
  self.px.push(x)
  self.py.push(y)
  self.vx.push(vx)
  self.vy.push(vy)
  self.age.push(0.0F)
  self.life.push(life)
}

///|
/// Advance all particles by explicit timestep `dt`, applying optional affectors and reaping expired ones.
pub fn ParticleSystem::step(
  self : ParticleSystem,
  dt : Float,
  affectors~ : Array[&Affector] = [],
) -> Unit {
  if dt <= 0.0F {
    return
  }
  for a in affectors {
    a.apply(self, dt)
  }
  let mut i = 0
  while i < self.px.length() {
    let next_age = self.age[i] + dt
    if next_age >= self.life[i] {
      let last = self.px.length() - 1
      self.px[i] = self.px[last]
      self.py[i] = self.py[last]
      self.vx[i] = self.vx[last]
      self.vy[i] = self.vy[last]
      self.age[i] = self.age[last]
      self.life[i] = self.life[last]
      ignore(self.px.pop())
      ignore(self.py.pop())
      ignore(self.vx.pop())
      ignore(self.vy.pop())
      ignore(self.age.pop())
      ignore(self.life.pop())
    } else {
      self.age[i] = next_age
      self.px[i] = self.px[i] + self.vx[i] * dt
      self.py[i] = self.py[i] + self.vy[i] * dt
      i += 1
    }
  }
}

///|
/// Advance `steps` fixed sub-steps of size `dt` deterministically.
pub fn ParticleSystem::step_n(
  self : ParticleSystem,
  dt : Float,
  steps : Int32,
  affectors~ : Array[&Affector] = [],
) -> Unit {
  if steps <= 0 || dt <= 0.0F {
    return
  }
  for _ in 0..<steps {
    self.step(dt, affectors~)
  }
}

///|
/// Built-in constant acceleration affector (e.g. gravity).
pub struct Gravity {
  ax : Float
  ay : Float
}

///|
pub fn Gravity::new(ax : Float, ay : Float) -> Gravity {
  { ax, ay, }
}

///|
pub impl Affector for Gravity with fn apply(self, sys, dt) {
  for i = 0; i < sys.vx.length(); i = i + 1 {
    sys.vx[i] = sys.vx[i] + self.ax * dt
    sys.vy[i] = sys.vy[i] + self.ay * dt
  }
}

///|
/// Divergence-free trigonometric 2D curl-noise affector (stateless, deterministic).
pub struct CurlNoise {
  freq : Float
  strength : Float
}

///|
pub fn CurlNoise::new(freq : Float, strength : Float) -> CurlNoise {
  { freq, strength, }
}

///|
pub impl Affector for CurlNoise with fn apply(self, sys, dt) {
  let k = self.strength * dt
  let f = self.freq
  for i = 0; i < sys.px.length(); i = i + 1 {
    let x = (sys.px[i] * f).to_double()
    let y = (sys.py[i] * f).to_double()
    // Analytical curl of psi(x, y) = sin(x) * cos(y)
    let fx = Float::from_double(-@math.sin(x) * @math.sin(y))
    let fy = Float::from_double(-@math.cos(x) * @math.cos(y))
    sys.vx[i] = sys.vx[i] + fx * k
    sys.vy[i] = sys.vy[i] + fy * k
  }
}
