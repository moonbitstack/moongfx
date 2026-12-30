// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Slice insets for a DPI-aware nine-patch UI sprite.
#derive(Debug, Eq)
pub(all) struct NinePatch {
  source : Bounds
  left : Float
  top : Float
  right : Float
  bottom : Float
}

///|
/// One source-to-destination textured slice emitted by `NinePatch::emit`.
#derive(Debug, Eq)
pub(all) struct PatchQuad {
  src : Bounds
  dst : Bounds
}

///|
/// Build a `NinePatch` from source image bounds and corner inset sizes.
pub fn NinePatch::new(
  source : Bounds,
  left : Float,
  top : Float,
  right : Float,
  bottom : Float,
) -> NinePatch {
  { source, left, top, right, bottom, }
}

///|
/// Emit up to 9 non-overlapping source/destination slice quads covering `dst`.
pub fn NinePatch::emit(self : NinePatch, dst : Bounds) -> Array[PatchQuad] {
  let sx = [
    self.source.min_x,
    self.source.min_x + self.left,
    self.source.max_x - self.right,
    self.source.max_x,
  ]
  let sy = [
    self.source.min_y,
    self.source.min_y + self.top,
    self.source.max_y - self.bottom,
    self.source.max_y,
  ]
  let dw = dst.width()
  let dh = dst.height()
  let scale_x : Float = if self.left + self.right > dw &&
    self.left + self.right > 0.0 {
    dw / (self.left + self.right)
  } else {
    1.0
  }
  let scale_y : Float = if self.top + self.bottom > dh &&
    self.top + self.bottom > 0.0 {
    dh / (self.top + self.bottom)
  } else {
    1.0
  }
  let dx = [
    dst.min_x,
    dst.min_x + self.left * scale_x,
    dst.max_x - self.right * scale_x,
    dst.max_x,
  ]
  let dy = [
    dst.min_y,
    dst.min_y + self.top * scale_y,
    dst.max_y - self.bottom * scale_y,
    dst.max_y,
  ]
  let out : Array[PatchQuad] = []
  for row in 0..<3 {
    for col in 0..<3 {
      let s : Bounds = {
        min_x: sx[col],
        min_y: sy[row],
        max_x: sx[col + 1],
        max_y: sy[row + 1],
      }
      let d : Bounds = {
        min_x: dx[col],
        min_y: dy[row],
        max_x: dx[col + 1],
        max_y: dy[row + 1],
      }
      if s.width() > 0.0 &&
        s.height() > 0.0 &&
        d.width() > 0.0 &&
        d.height() > 0.0 {
        out.push({ src: s, dst: d, })
      }
    }
  }
  out
}
