// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Perceptually uniform Oklab color coordinates.
#derive(Debug)
pub(all) struct Oklab {
  l : Double
  a : Double
  b : Double
  alpha : Double
}

///|
/// Polar form of Oklab (lightness, chroma, hue in radians).
#derive(Debug)
pub(all) struct Oklch {
  l : Double
  c : Double
  h : Double
  alpha : Double
}

///|
fn cbrt(x : Double) -> Double {
  if x == 0.0 {
    0.0
  } else if x > 0.0 {
    @math.pow(x, 1.0 / 3.0)
  } else {
    -@math.pow(-x, 1.0 / 3.0)
  }
}

///|
fn clamp01(x : Double) -> Double {
  if x < 0.0 {
    0.0
  } else if x > 1.0 {
    1.0
  } else {
    x
  }
}

///|
/// Convert an sRGB `Color` into `Oklab`.
pub fn to_oklab(color : @moonrgba.Color) -> Oklab {
  let (sr, sg, sb) = color.to_srgb().components()
  let r = @math.pow(clamp01(sr), 2.2)
  let g = @math.pow(clamp01(sg), 2.2)
  let b = @math.pow(clamp01(sb), 2.2)
  let l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
  let m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
  let s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b
  let l_ = cbrt(l)
  let m_ = cbrt(m)
  let s_ = cbrt(s)
  {
    l: 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
    a: 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
    b: 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_,
    alpha: clamp01(color.alpha),
  }
}

///|
/// Convert an `Oklab` value back to sRGB `Color`.
pub fn Oklab::to_color(self : Oklab) -> @moonrgba.Color {
  let l_ = self.l + 0.3963377774 * self.a + 0.2158037573 * self.b
  let m_ = self.l - 0.1055613458 * self.a - 0.0638541728 * self.b
  let s_ = self.l - 0.0894841775 * self.a - 1.2914855480 * self.b
  let l = l_ * l_ * l_
  let m = m_ * m_ * m_
  let s = s_ * s_ * s_
  let r = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
  let g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
  let b = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
  let inv = 1.0 / 2.2
  @moonrgba.Color::srgb(
    @math.pow(clamp01(r), inv),
    @math.pow(clamp01(g), inv),
    @math.pow(clamp01(b), inv),
    alpha=clamp01(self.alpha),
  )
}

///|
/// Interpolate two colors linearly in perceptually uniform Oklab space.
pub fn mix_oklab(
  a : @moonrgba.Color,
  b : @moonrgba.Color,
  t : Float,
) -> @moonrgba.Color {
  let u = clamp01(t.to_double())
  let oa = to_oklab(a)
  let ob = to_oklab(b)
  Oklab::{
    l: oa.l + (ob.l - oa.l) * u,
    a: oa.a + (ob.a - oa.a) * u,
    b: oa.b + (ob.b - oa.b) * u,
    alpha: oa.alpha + (ob.alpha - oa.alpha) * u,
  }.to_color()
}

///|
/// Convert an `Oklab` value to polar `Oklch`.
pub fn Oklab::to_oklch(self : Oklab) -> Oklch {
  {
    l: self.l,
    c: (self.a * self.a + self.b * self.b).sqrt(),
    h: @math.atan2(self.b, self.a),
    alpha: self.alpha,
  }
}

///|
/// Convert an `Oklch` value back to `Oklab`.
pub fn Oklch::to_oklab(self : Oklch) -> Oklab {
  {
    l: self.l,
    a: self.c * @math.cos(self.h),
    b: self.c * @math.sin(self.h),
    alpha: self.alpha,
  }
}

///|
/// Interpolate two colors along the shortest hue arc in Oklch space.
pub fn mix_oklch(
  a : @moonrgba.Color,
  b : @moonrgba.Color,
  t : Float,
) -> @moonrgba.Color {
  let u = clamp01(t.to_double())
  let la = to_oklab(a).to_oklch()
  let lb = to_oklab(b).to_oklch()
  let mut dh = lb.h - la.h
  while dh > @math.PI {
    dh -= 2.0 * @math.PI
  }
  while dh < -@math.PI {
    dh += 2.0 * @math.PI
  }
  Oklch::{
    l: la.l + (lb.l - la.l) * u,
    c: la.c + (lb.c - la.c) * u,
    h: la.h + dh * u,
    alpha: la.alpha + (lb.alpha - la.alpha) * u,
  }
  .to_oklab()
  .to_color()
}

///|
/// Sample a gradient ramp in Oklab space at parameter `t`.
pub fn Gradient::at_oklab(self : Gradient, t : Float) -> @moonrgba.Color {
  let count = self.stops.length()
  if count == 0 {
    return @moonrgba.Color::transparent()
  }
  if count == 1 {
    return self.stops[0].color
  }
  let mut value = t
  match self.spread {
    Pad => if value < 0.0 { value = 0.0 } else if value > 1.0 { value = 1.0 }
    Repeat => {
      let span : Float = value - value.floor()
      value = if span < 0.0 { span + 1.0 } else { span }
    }
    Reflect => {
      let turn = value.floor()
      let base : Float = value - turn
      let odd = turn - (turn / 2.0).floor() * 2.0 != 0.0
      value = if odd { 1.0 - base } else { base }
    }
  }
  if value <= self.stops[0].offset {
    return self.stops[0].color
  }
  for i in 1..<count {
    let high = self.stops[i]
    if value <= high.offset {
      let low = self.stops[i - 1]
      let span = high.offset - low.offset
      let along : Float = if span <= 0.0 {
        0.0
      } else {
        (value - low.offset) / span
      }
      return mix_oklab(low.color, high.color, along)
    }
  }
  self.stops[count - 1].color
}

///|
/// Conic (sweep) gradient around `centre` starting at `start_angle` radians.
#derive(Debug)
pub(all) struct SweepGradient {
  centre : Vec2
  start_angle : Float
  ramp : Gradient
}

///|
/// Sample a conic sweep gradient at `p` using Oklab interpolation.
pub fn SweepGradient::sample(self : SweepGradient, p : Vec2) -> @moonrgba.Color {
  let dx = p.x - self.centre.x
  let dy = p.y - self.centre.y
  let angle = @math.atan2f(dy, dx) - self.start_angle
  let tau = full_turn
  let mut norm = angle / tau
  norm = norm - norm.floor()
  if norm < 0.0 {
    norm = norm + 1.0
  }
  self.ramp.at_oklab(norm)
}

///|
/// Four-corner Coons color patch evaluated bilinearly in Oklab space.
#derive(Debug)
pub(all) struct MeshPatch {
  c00 : @moonrgba.Color
  c10 : @moonrgba.Color
  c01 : @moonrgba.Color
  c11 : @moonrgba.Color
}

///|
/// Evaluate a `MeshPatch` at normalized `(u, v)` in `[0, 1] x [0, 1]`.
pub fn MeshPatch::sample(
  self : MeshPatch,
  u : Float,
  v : Float,
) -> @moonrgba.Color {
  let top = mix_oklab(self.c00, self.c10, u)
  let bot = mix_oklab(self.c01, self.c11, u)
  mix_oklab(top, bot, v)
}
