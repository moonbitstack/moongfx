// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A scalar Lottie keyframe with normalized cubic-bezier easing handles.
#derive(Debug)
pub(all) struct Keyframe {
  frame : Float
  value : Float
  out_x : Float
  out_y : Float
  in_x : Float
  in_y : Float
}

///|
fn eval_cubic(t : Float, p1 : Float, p2 : Float) -> Float {
  let inv = 1.0F - t
  3.0F * inv * inv * t * p1 + 3.0F * inv * t * t * p2 + t * t * t
}

///|
/// Evaluate a cubic bezier easing curve at normalized progress `u` in `[0, 1]`.
pub fn ease_cubic(
  u : Float,
  x1 : Float,
  y1 : Float,
  x2 : Float,
  y2 : Float,
) -> Float {
  if u <= 0.0F {
    return 0.0F
  }
  if u >= 1.0F {
    return 1.0F
  }
  let mut lo = 0.0F
  let mut hi = 1.0F
  for _ in 0..<12 {
    let mid = (lo + hi) * 0.5F
    if eval_cubic(mid, x1, x2) < u {
      lo = mid
    } else {
      hi = mid
    }
  }
  eval_cubic((lo + hi) * 0.5F, y1, y2)
}

///|
/// Sample a sorted array of Lottie keyframes at frame time `t`.
pub fn sample_keyframes(keys : Array[Keyframe], t : Float) -> Float {
  let n = keys.length()
  if n == 0 {
    return 0.0F
  }
  if t <= keys[0].frame || n == 1 {
    return keys[0].value
  }
  if t >= keys[n - 1].frame {
    return keys[n - 1].value
  }
  for i = 1; i < n; i = i + 1 {
    let k1 = keys[i]
    if t <= k1.frame {
      let k0 = keys[i - 1]
      let span = k1.frame - k0.frame
      if span <= 1.0e-6F {
        return k0.value
      }
      let u = (t - k0.frame) / span
      let e = ease_cubic(u, k0.out_x, k0.out_y, k1.in_x, k1.in_y)
      return k0.value + (k1.value - k0.value) * e
    }
  }
  keys[n - 1].value
}
