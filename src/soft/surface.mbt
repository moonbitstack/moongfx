// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A frame buffer that a canvas draws into.
///
/// Pixels are held premultiplied, which makes compositing one multiply and one
/// add per pixel and keeps a half-covered edge from brightening what is under it.
/// `to_image` unpremultiplies on the way out, because that is the straight-alpha
/// form every file format wants.
pub struct Surface {
  width : Int32
  height : Int32
  /// Red, green, blue, alpha, each premultiplied, four bytes a pixel.
  pixels : Array[Byte]
  clips : Array[@moongfx.Mask]
}

///|
/// A transparent surface of the given size.
pub fn Surface::new(width : Int32, height : Int32) -> Surface {
  let width = if width < 0 { 0 } else { width }
  let height = if height < 0 { 0 } else { height }
  {
    width,
    height,
    pixels: Array::make(width * height * 4, b'\x00'),
    clips: [],
  }
}

///|
/// The width in pixels.
pub fn Surface::width(self : Surface) -> Int32 {
  self.width
}

///|
/// The height in pixels.
pub fn Surface::height(self : Surface) -> Int32 {
  self.height
}

///|
/// One pixel as straight sRGB channels and alpha, each from zero to one.
pub fn Surface::pixel(
  self : Surface,
  x : Int32,
  y : Int32,
) -> (Float, Float, Float, Float) {
  if x < 0 || y < 0 || x >= self.width || y >= self.height {
    return (0.0, 0.0, 0.0, 0.0)
  }
  let base = (y * self.width + x) * 4
  let alpha = self.pixels[base + 3]
  if alpha == 0 {
    return (0.0, 0.0, 0.0, 0.0)
  }
  let a = Float::from_double(alpha.to_double() / 255.0)
  let r = Float::from_double(self.pixels[base].to_double() / 255.0) / a
  let g = Float::from_double(self.pixels[base + 1].to_double() / 255.0) / a
  let b = Float::from_double(self.pixels[base + 2].to_double() / 255.0) / a
  (r, g, b, a)
}

///|
/// The frame buffer as an image with straight alpha, ready to encode.
pub fn Surface::to_image(self : Surface) -> @moonimage.Image {
  let bytes : Array[Byte] = Array::make(self.width * self.height * 4, b'\x00')
  for i in 0..<(self.width * self.height) {
    let base = i * 4
    let alpha = self.pixels[base + 3].to_int()
    if alpha == 0 {
      continue
    }
    bytes[base] = unpremultiply(self.pixels[base].to_int(), alpha)
    bytes[base + 1] = unpremultiply(self.pixels[base + 1].to_int(), alpha)
    bytes[base + 2] = unpremultiply(self.pixels[base + 2].to_int(), alpha)
    bytes[base + 3] = self.pixels[base + 3]
  }
  let encoded = Bytes::from_array(bytes)
  @moonimage.Image::of(
    self.width,
    self.height,
    @moonimage.PixelFormat::Rgba8,
    encoded,
    premultiplied=false,
  ) catch {
    _ =>
      @moonimage.Image::new(
        self.width,
        self.height,
        @moonimage.PixelFormat::Rgba8,
        premultiplied=false,
      )
  }
}

///|
fn unpremultiply(value : Int32, alpha : Int32) -> Byte {
  let scaled = (value * 255 + alpha / 2) / alpha
  let clamped = if scaled > 255 { 255 } else if scaled < 0 { 0 } else { scaled }
  clamped.to_byte()
}

///|
fn premultiply(channel : Float, alpha : Float) -> Float {
  channel * alpha * 255.0
}

///|
fn Surface::clip_at(self : Surface, x : Int32, y : Int32) -> Float {
  match self.clips.last() {
    None => 1.0
    Some(mask) => mask.coverage(x, y)
  }
}

///|
fn Surface::blend(
  self : Surface,
  x : Int32,
  y : Int32,
  coverage : Float,
  paint : @moongfx.Paint,
) -> Unit {
  if coverage <= 0.0 || x < 0 || y < 0 || x >= self.width || y >= self.height {
    return
  }
  let allowed = coverage * self.clip_at(x, y)
  if allowed <= 0.0 {
    return
  }
  let point = @moonmath.Vec2::new(
    Float::from_double(Int32::to_double(x) + 0.5),
    Float::from_double(Int32::to_double(y) + 0.5),
  )
  let (r, g, b, a) = paint.sample(point)
  let alpha = a * allowed
  if alpha <= 0.0 {
    return
  }
  let base = (y * self.width + x) * 4
  let inverse : Float = 1.0 - alpha
  self.pixels[base] = over(self.pixels[base], premultiply(r, alpha), inverse)
  self.pixels[base + 1] = over(
    self.pixels[base + 1],
    premultiply(g, alpha),
    inverse,
  )
  self.pixels[base + 2] = over(
    self.pixels[base + 2],
    premultiply(b, alpha),
    inverse,
  )
  self.pixels[base + 3] = over(self.pixels[base + 3], alpha * 255.0, inverse)
}

///|
fn over(destination : Byte, source : Float, inverse : Float) -> Byte {
  let value = Float::from_double(destination.to_double()) * inverse + source
  let rounded = value.round()
  let clamped = if rounded <= 0.0 {
    0
  } else if rounded >= 255.0 {
    255
  } else {
    rounded.to_int()
  }
  clamped.to_byte()
}
