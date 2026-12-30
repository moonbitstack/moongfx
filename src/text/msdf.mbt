// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Compute the median of three distance channels (used to reconstruct MSDF edges).
pub fn median3(r : Float, g : Float, b : Float) -> Float {
  let lo = if r < g { r } else { g }
  let hi = if r > g { r } else { g }
  if b < lo {
    lo
  } else if b > hi {
    hi
  } else {
    b
  }
}

///|
/// Sample an MSDF RGB texel at normalized distance `threshold` with anti-aliased smoothing.
pub fn sample_msdf(
  r : Float,
  g : Float,
  b : Float,
  threshold~ : Float = 0.5F,
  smooth~ : Float = 0.08F,
) -> Float {
  let sd = median3(r, g, b)
  if smooth <= 1.0e-6F {
    return if sd >= threshold { 1.0F } else { 0.0F }
  }
  let t = (sd - threshold + smooth) / (2.0F * smooth)
  if t <= 0.0F {
    0.0F
  } else if t >= 1.0F {
    1.0F
  } else {
    t * t * (3.0F - 2.0F * t)
  }
}

///|
/// Build an 8-bit signed distance field mask from a binary/alpha glyph `Mask`.
/// `spread` controls the distance range in pixels mapped to `[0, 255]`.
pub fn sdf_from_mask(
  mask : @moongfx.Mask,
  spread~ : Float = 4.0F,
) -> @moongfx.Mask {
  let w = mask.width.to_int()
  let h = mask.height.to_int()
  if w <= 0 || h <= 0 {
    return mask
  }
  let sp = if spread < 1.0F { 1.0F } else { spread }
  let r = sp.ceil().to_int()
  let out = Array::make(w * h, b'\x00')
  for y = 0; y < h; y = y + 1 {
    for x = 0; x < w; x = x + 1 {
      let inside = mask.at(x, y) >= 128
      let mut best_sq = (r + 1) * (r + 1)
      let y0 = if y - r < 0 { 0 } else { y - r }
      let y1 = if y + r >= h { h - 1 } else { y + r }
      let x0 = if x - r < 0 { 0 } else { x - r }
      let x1 = if x + r >= w { w - 1 } else { x + r }
      for sy = y0; sy <= y1; sy = sy + 1 {
        let dy = sy - y
        for sx = x0; sx <= x1; sx = sx + 1 {
          let other_in = mask.at(sx, sy) >= 128
          if other_in != inside {
            let dx = sx - x
            let dsq = dx * dx + dy * dy
            if dsq < best_sq {
              best_sq = dsq
            }
          }
        }
      }
      let dist = Float::from_int(best_sq).sqrt()
      let signed = if inside { dist } else { -dist }
      let norm = 0.5F + signed / (2.0F * sp)
      let byte_v = (norm * 255.0F).round().to_int()
      let clamped = if byte_v <= 0 {
        0
      } else if byte_v >= 255 {
        255
      } else {
        byte_v
      }
      out[y * w + x] = clamped.to_byte()
    }
  }
  { width: mask.width, height: mask.height, data: out, }
}
