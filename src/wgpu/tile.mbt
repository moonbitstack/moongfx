// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Tile grid binning dimensions for 16x16 compute vector rasterization.
pub struct TileGrid {
  cols : Int32
  rows : Int32
  counts : Array[Int32]
}

///|
/// Create a `TileGrid` covering a framebuffer of `width x height` pixels.
pub fn TileGrid::new(width : Int32, height : Int32) -> TileGrid {
  let w = if width < 1 { 1 } else { width }
  let h = if height < 1 { 1 } else { height }
  let cols = (w + 15) / 16
  let rows = (h + 15) / 16
  { cols, rows, counts: Array::make(cols * rows, 0), }
}

///|
/// Increment every tile touched by `box`.
pub fn TileGrid::bin(self : TileGrid, box : @moongfx.Bounds) -> Unit {
  let x0 = (box.min_x / 16.0F).floor().to_int()
  let y0 = (box.min_y / 16.0F).floor().to_int()
  let x1 = (box.max_x / 16.0F).ceil().to_int()
  let y1 = (box.max_y / 16.0F).ceil().to_int()
  let cx0 = if x0 < 0 {
    0
  } else if x0 >= self.cols {
    self.cols - 1
  } else {
    x0
  }
  let cy0 = if y0 < 0 {
    0
  } else if y0 >= self.rows {
    self.rows - 1
  } else {
    y0
  }
  let cx1 = if x1 < cx0 {
    cx0
  } else if x1 >= self.cols {
    self.cols
  } else {
    x1
  }
  let cy1 = if y1 < cy0 {
    cy0
  } else if y1 >= self.rows {
    self.rows
  } else {
    y1
  }
  for ty in cy0..<cy1 {
    for tx in cx0..<cx1 {
      let idx = ty * self.cols + tx
      self.counts[idx] = self.counts[idx] + 1
    }
  }
}

///|
/// Compute exclusive prefix-sum offsets across all tiles and return `(offsets, total)`.
pub fn TileGrid::prefix_sum(self : TileGrid) -> (Array[Int32], Int32) {
  let offsets : Array[Int32] = Array::make(self.counts.length(), 0)
  let mut acc = 0
  for i in 0..<self.counts.length() {
    offsets[i] = acc
    acc = acc + self.counts[i]
  }
  (offsets, acc)
}
