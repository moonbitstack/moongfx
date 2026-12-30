// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// W3C Compositing and Blending Level 1 Porter-Duff, separable, and HSL modes.
#derive(Debug, Eq)
pub(all) enum BlendMode {
  Clear
  Src
  Dst
  SrcOver
  DstOver
  SrcIn
  DstIn
  SrcOut
  DstOut
  SrcAtop
  DstAtop
  Xor
  Plus
  Multiply
  Screen
  Overlay
  Darken
  Lighten
  ColorDodge
  ColorBurn
  HardLight
  SoftLight
  Difference
  Exclusion
  Hue
  Saturation
  Color
  Luminosity
  Modulate
}

///|
fn clampf(v : Float) -> Float {
  if v < 0.0F {
    0.0F
  } else if v > 1.0F {
    1.0F
  } else {
    v
  }
}

///|
fn minf(a : Float, b : Float) -> Float {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn maxf(a : Float, b : Float) -> Float {
  if a > b {
    a
  } else {
    b
  }
}

///|
fn lum(r : Float, g : Float, b : Float) -> Float {
  0.3F * r + 0.59F * g + 0.11F * b
}

///|
fn clip_color(r : Float, g : Float, b : Float) -> (Float, Float, Float) {
  let l = lum(r, g, b)
  let n = minf(r, minf(g, b))
  let x = maxf(r, maxf(g, b))
  let mut rr = r
  let mut gg = g
  let mut bb = b
  if n < 0.0F && l - n > 1.0e-6F {
    let k = l / (l - n)
    rr = l + (rr - l) * k
    gg = l + (gg - l) * k
    bb = l + (bb - l) * k
  }
  if x > 1.0F && x - l > 1.0e-6F {
    let k = (1.0F - l) / (x - l)
    rr = l + (rr - l) * k
    gg = l + (gg - l) * k
    bb = l + (bb - l) * k
  }
  (clampf(rr), clampf(gg), clampf(bb))
}

///|
fn set_lum(
  r : Float,
  g : Float,
  b : Float,
  target : Float,
) -> (Float, Float, Float) {
  let d = target - lum(r, g, b)
  clip_color(r + d, g + d, b + d)
}

///|
fn sat(r : Float, g : Float, b : Float) -> Float {
  maxf(r, maxf(g, b)) - minf(r, minf(g, b))
}

///|
fn set_sat(r : Float, g : Float, b : Float, s : Float) -> (Float, Float, Float) {
  let vals = [r, g, b]
  let idx = [0, 1, 2]
  if vals[idx[0]] > vals[idx[1]] {
    let t = idx[0]
    idx[0] = idx[1]
    idx[1] = t
  }
  if vals[idx[1]] > vals[idx[2]] {
    let t = idx[1]
    idx[1] = idx[2]
    idx[2] = t
  }
  if vals[idx[0]] > vals[idx[1]] {
    let t = idx[0]
    idx[0] = idx[1]
    idx[1] = t
  }
  let out = [0.0F, 0.0F, 0.0F]
  let lo = vals[idx[0]]
  let mid = vals[idx[1]]
  let hi = vals[idx[2]]
  if hi > lo {
    out[idx[1]] = (mid - lo) * s / (hi - lo)
    out[idx[2]] = s
  }
  (out[0], out[1], out[2])
}

///|
fn blend_sep(mode : BlendMode, cb : Float, cs : Float) -> Float {
  match mode {
    Multiply | Modulate => cb * cs
    Screen => cb + cs - cb * cs
    Overlay =>
      if cb <= 0.5F {
        2.0F * cb * cs
      } else {
        1.0F - 2.0F * (1.0F - cb) * (1.0F - cs)
      }
    Darken => minf(cb, cs)
    Lighten => maxf(cb, cs)
    ColorDodge =>
      if cb <= 0.0F {
        0.0F
      } else if cs >= 1.0F {
        1.0F
      } else {
        minf(1.0F, cb / (1.0F - cs))
      }
    ColorBurn =>
      if cb >= 1.0F {
        1.0F
      } else if cs <= 0.0F {
        0.0F
      } else {
        1.0F - minf(1.0F, (1.0F - cb) / cs)
      }
    HardLight =>
      if cs <= 0.5F {
        2.0F * cb * cs
      } else {
        1.0F - 2.0F * (1.0F - cb) * (1.0F - cs)
      }
    SoftLight =>
      if cs <= 0.5F {
        cb - (1.0F - 2.0F * cs) * cb * (1.0F - cb)
      } else {
        let d = if cb <= 0.25F {
          ((16.0F * cb - 12.0F) * cb + 4.0F) * cb
        } else {
          cb.sqrt()
        }
        cb + (2.0F * cs - 1.0F) * (d - cb)
      }
    Difference => (cb - cs).abs()
    Exclusion => cb + cs - 2.0F * cb * cs
    _ => cs
  }
}

///|
/// Composite premultiplied source `(sr, sg, sb, sa)` onto destination `(dr, dg, db, da)`.
pub fn blend_premul(
  mode : BlendMode,
  src : (Float, Float, Float, Float),
  dst : (Float, Float, Float, Float),
) -> (Float, Float, Float, Float) {
  let (sr, sg, sb, sa) = src
  let (dr, dg, db, da) = dst
  match mode {
    Clear => (0.0F, 0.0F, 0.0F, 0.0F)
    Src => (sr, sg, sb, sa)
    Dst => (dr, dg, db, da)
    SrcOver => {
      let inv = 1.0F - sa
      (sr + dr * inv, sg + dg * inv, sb + db * inv, clampf(sa + da * inv))
    }
    DstOver => {
      let inv = 1.0F - da
      (dr + sr * inv, dg + sg * inv, db + sb * inv, clampf(da + sa * inv))
    }
    SrcIn => (sr * da, sg * da, sb * da, sa * da)
    DstIn => (dr * sa, dg * sa, db * sa, da * sa)
    SrcOut => {
      let inv = 1.0F - da
      (sr * inv, sg * inv, sb * inv, sa * inv)
    }
    DstOut => {
      let inv = 1.0F - sa
      (dr * inv, dg * inv, db * inv, da * inv)
    }
    SrcAtop => {
      let inv = 1.0F - sa
      (sr * da + dr * inv, sg * da + dg * inv, sb * da + db * inv, da)
    }
    DstAtop => {
      let inv = 1.0F - da
      (dr * sa + sr * inv, dg * sa + sg * inv, db * sa + sb * inv, sa)
    }
    Xor => {
      let ia = 1.0F - sa
      let ib = 1.0F - da
      (
        sr * ib + dr * ia,
        sg * ib + dg * ia,
        sb * ib + db * ia,
        clampf(sa * ib + da * ia),
      )
    }
    Plus =>
      (
        minf(1.0F, sr + dr),
        minf(1.0F, sg + dg),
        minf(1.0F, sb + db),
        minf(1.0F, sa + da),
      )
    _ => {
      let cs = if sa > 1.0e-6F {
        (sr / sa, sg / sa, sb / sa)
      } else {
        (0.0F, 0.0F, 0.0F)
      }
      let cb = if da > 1.0e-6F {
        (dr / da, dg / da, db / da)
      } else {
        (0.0F, 0.0F, 0.0F)
      }
      let (br, bg, bb) = match mode {
        Hue => {
          let (tr, tg, tb) = set_sat(cs.0, cs.1, cs.2, sat(cb.0, cb.1, cb.2))
          set_lum(tr, tg, tb, lum(cb.0, cb.1, cb.2))
        }
        Saturation => {
          let (tr, tg, tb) = set_sat(cb.0, cb.1, cb.2, sat(cs.0, cs.1, cs.2))
          set_lum(tr, tg, tb, lum(cb.0, cb.1, cb.2))
        }
        Color => set_lum(cs.0, cs.1, cs.2, lum(cb.0, cb.1, cb.2))
        Luminosity => set_lum(cb.0, cb.1, cb.2, lum(cs.0, cs.1, cs.2))
        _ =>
          (
            blend_sep(mode, cb.0, cs.0),
            blend_sep(mode, cb.1, cs.1),
            blend_sep(mode, cb.2, cs.2),
          )
      }
      let oa = clampf(sa + da - sa * da)
      let or = sr * (1.0F - da) + dr * (1.0F - sa) + sa * da * br
      let og = sg * (1.0F - da) + dg * (1.0F - sa) + sa * da * bg
      let ob = sb * (1.0F - da) + db * (1.0F - sa) + sa * da * bb
      (clampf(or), clampf(og), clampf(ob), oa)
    }
  }
}
