// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Open filter extension contract for user-defined mask/effect stages.
pub(open) trait CustomFilter {
  fn apply(Self, @moongfx.Mask) -> @moongfx.Mask
}

///|
/// Apply a morphological dilation of radius `r` to a coverage mask.
pub fn dilate(mask : @moongfx.Mask, r : Int32) -> @moongfx.Mask {
  if r <= 0 || mask.width <= 0 || mask.height <= 0 {
    return mask
  }
  let w = mask.width.to_int()
  let h = mask.height.to_int()
  let out = Array::make(w * h, b'\x00')
  for y = 0; y < h; y = y + 1 {
    for x = 0; x < w; x = x + 1 {
      let mut best = 0
      for dy = -r; dy <= r; dy = dy + 1 {
        let sy = y + dy
        if sy < 0 || sy >= h {
          continue
        }
        for dx = -r; dx <= r; dx = dx + 1 {
          let sx = x + dx
          if sx < 0 || sx >= w {
            continue
          }
          let v = mask.at(sx, sy)
          if v > best {
            best = v
          }
        }
      }
      out[y * w + x] = clamp_u8(best)
    }
  }
  { width: mask.width, height: mask.height, data: out, }
}

///|
/// Apply a morphological erosion of radius `r` to a coverage mask.
pub fn erode(mask : @moongfx.Mask, r : Int32) -> @moongfx.Mask {
  if r <= 0 || mask.width <= 0 || mask.height <= 0 {
    return mask
  }
  let w = mask.width.to_int()
  let h = mask.height.to_int()
  let out = Array::make(w * h, b'\x00')
  for y = 0; y < h; y = y + 1 {
    for x = 0; x < w; x = x + 1 {
      let mut best = 255
      for dy = -r; dy <= r; dy = dy + 1 {
        let sy = y + dy
        if sy < 0 || sy >= h {
          best = 0
          continue
        }
        for dx = -r; dx <= r; dx = dx + 1 {
          let sx = x + dx
          if sx < 0 || sx >= w {
            best = 0
            continue
          }
          let v = mask.at(sx, sy)
          if v < best {
            best = v
          }
        }
      }
      out[y * w + x] = clamp_u8(best)
    }
  }
  { width: mask.width, height: mask.height, data: out, }
}

///|
/// Run a sequence of custom filters as a simple DAG chain.
pub fn run_filters(
  mask : @moongfx.Mask,
  stages : Array[&CustomFilter],
) -> @moongfx.Mask {
  let mut cur = mask
  for s in stages {
    cur = s.apply(cur)
  }
  cur
}
