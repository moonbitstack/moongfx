// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A 4x5 row-major color transformation matrix operating on normalized `[0, 1]` RGBA.
#derive(Debug)
pub struct ColorMatrix {
  m : Array[Float]
}

///|
/// Build a `ColorMatrix` from 20 row-major floats (4 rows of `[r, g, b, a, bias]`).
pub fn ColorMatrix::new(values : Array[Float]) -> ColorMatrix {
  if values.length() == 20 {
    { m: values.copy(), }
  } else {
    ColorMatrix::identity()
  }
}

///|
/// Identity 4x5 color matrix.
pub fn ColorMatrix::identity() -> ColorMatrix {
  {
    m: [
      1.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F,
      0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F,
    ],
  }
}

///|
/// Rec. 709 grayscale color matrix.
pub fn ColorMatrix::grayscale() -> ColorMatrix {
  let lr = 0.2126F
  let lg = 0.7152F
  let lb = 0.0722F
  {
    m: [
      lr, lg, lb, 0.0F, 0.0F, lr, lg, lb, 0.0F, 0.0F, lr, lg, lb, 0.0F, 0.0F, 0.0F,
      0.0F, 0.0F, 1.0F, 0.0F,
    ],
  }
}

///|
/// Warm sepia tone matrix.
pub fn ColorMatrix::sepia() -> ColorMatrix {
  {
    m: [
      0.393F, 0.769F, 0.189F, 0.0F, 0.0F, 0.349F, 0.686F, 0.168F, 0.0F, 0.0F, 0.272F,
      0.534F, 0.131F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F,
    ],
  }
}

///|
/// Invert RGB channels while preserving alpha.
pub fn ColorMatrix::invert() -> ColorMatrix {
  {
    m: [
      -1.0F,
      0.0F,
      0.0F,
      0.0F,
      1.0F,
      0.0F,
      -1.0F,
      0.0F,
      0.0F,
      1.0F,
      0.0F,
      0.0F,
      -1.0F,
      0.0F,
      1.0F,
      0.0F,
      0.0F,
      0.0F,
      1.0F,
      0.0F,
    ],
  }
}

///|
/// Scale RGB brightness by `factor`.
pub fn ColorMatrix::brightness(factor : Float) -> ColorMatrix {
  {
    m: [
      factor, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, factor, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F,
      factor, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F,
    ],
  }
}

///|
/// Scale RGB contrast about mid-gray `0.5`.
pub fn ColorMatrix::contrast(factor : Float) -> ColorMatrix {
  let bias : Float = (1.0F - factor) * 0.5F
  {
    m: [
      factor, 0.0F, 0.0F, 0.0F, bias, 0.0F, factor, 0.0F, 0.0F, bias, 0.0F, 0.0F,
      factor, 0.0F, bias, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F,
    ],
  }
}

///|
fn clamp01(v : Float) -> Float {
  if v < 0.0F {
    0.0F
  } else if v > 1.0F {
    1.0F
  } else {
    v
  }
}

///|
/// Apply a `ColorMatrix` to a straight RGBA pixel tuple in `[0, 1]`.
pub fn ColorMatrix::apply(
  self : ColorMatrix,
  r : Float,
  g : Float,
  b : Float,
  a : Float,
) -> (Float, Float, Float, Float) {
  let m = self.m
  (
    clamp01(m[0] * r + m[1] * g + m[2] * b + m[3] * a + m[4]),
    clamp01(m[5] * r + m[6] * g + m[7] * b + m[8] * a + m[9]),
    clamp01(m[10] * r + m[11] * g + m[12] * b + m[13] * a + m[14]),
    clamp01(m[15] * r + m[16] * g + m[17] * b + m[18] * a + m[19]),
  )
}
