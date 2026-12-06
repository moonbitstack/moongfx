// Mask filters: box blur, Gaussian blur, drop shadow, and kernel convolution.

///|
fn clamp_u8(v : Int32) -> Byte {
  if v <= 0 {
    b'\x00'
  } else if v >= 255 {
    b'\xFF'
  } else {
    v.to_byte()
  }
}

///|
/// Separable box blur of radius `r` on a `@moongfx.Mask`.
pub fn box_blur(mask : @moongfx.Mask, r : Int32) -> @moongfx.Mask {
  if r <= 0 || mask.width <= 0 || mask.height <= 0 {
    return mask
  }
  let w = mask.width.to_int()
  let h = mask.height.to_int()
  let tmp = Array::make(w * h, 0)
  let diam = 2 * r + 1
  for y = 0; y < h; y = y + 1 {
    for x = 0; x < w; x = x + 1 {
      let mut s = 0
      for dx = -r; dx <= r; dx = dx + 1 {
        let sx = x + dx
        if sx >= 0 && sx < w {
          s += mask.at(sx, y)
        }
      }
      tmp[y * w + x] = s / diam
    }
  }
  let out = Array::make(w * h, b'\x00')
  for y = 0; y < h; y = y + 1 {
    for x = 0; x < w; x = x + 1 {
      let mut s = 0
      for dy = -r; dy <= r; dy = dy + 1 {
        let sy = y + dy
        if sy >= 0 && sy < h {
          s += tmp[sy * w + x]
        }
      }
      out[y * w + x] = clamp_u8(s / diam)
    }
  }
  { width: mask.width, height: mask.height, data: out, }
}

///|
/// Separable Gaussian blur with standard deviation `sigma`.
pub fn gauss_blur(mask : @moongfx.Mask, sigma : Double) -> @moongfx.Mask {
  if sigma <= 0.1 || mask.width <= 0 || mask.height <= 0 {
    return mask
  }
  let r = (sigma * 3.0).ceil().to_int()
  let k_len = 2 * r + 1
  let kern = Array::make(k_len, 0.0)
  let mut ksum = 0.0
  for i = -r; i <= r; i = i + 1 {
    let v = @math.exp(-0.5 * (i * i).to_double() / (sigma * sigma))
    kern[i + r] = v
    ksum += v
  }
  for i = 0; i < k_len; i = i + 1 {
    kern[i] = kern[i] / ksum
  }
  let w = mask.width.to_int()
  let h = mask.height.to_int()
  let tmp = Array::make(w * h, 0.0)
  for y = 0; y < h; y = y + 1 {
    for x = 0; x < w; x = x + 1 {
      let mut s = 0.0
      for dx = -r; dx <= r; dx = dx + 1 {
        let sx = x + dx
        if sx >= 0 && sx < w {
          s += mask.at(sx, y).to_double() * kern[dx + r]
        }
      }
      tmp[y * w + x] = s
    }
  }
  let out = Array::make(w * h, b'\x00')
  for y = 0; y < h; y = y + 1 {
    for x = 0; x < w; x = x + 1 {
      let mut s = 0.0
      for dy = -r; dy <= r; dy = dy + 1 {
        let sy = y + dy
        if sy >= 0 && sy < h {
          s += tmp[sy * w + x] * kern[dy + r]
        }
      }
      out[y * w + x] = clamp_u8(s.round().to_int())
    }
  }
  { width: mask.width, height: mask.height, data: out, }
}

///|
/// Offset and Gaussian-blur `mask` to produce a drop shadow mask.
pub fn drop_shadow(
  mask : @moongfx.Mask,
  dx : Int32,
  dy : Int32,
  sigma : Double,
) -> @moongfx.Mask {
  let w = mask.width.to_int()
  let h = mask.height.to_int()
  let shifted = @moongfx.Mask::new(mask.width, mask.height)
  for y = 0; y < h; y = y + 1 {
    for x = 0; x < w; x = x + 1 {
      let sx = x - dx
      let sy = y - dy
      if sx >= 0 && sx < w && sy >= 0 && sy < h {
        shifted.set(x, y, mask.at(sx, sy))
      }
    }
  }
  gauss_blur(shifted, sigma)
}
