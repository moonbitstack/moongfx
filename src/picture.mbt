// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A recorded device-space drawing operation inside a retained `Picture`.
pub(all) enum PictureOp {
  Clear(@moonrgba.Color)
  FillTris(Array[Triangle], Paint, Bounds)
  FillMask(Mask, Bounds, Quad, Paint)
  DrawImage(@moonimage.Image, Quad, Float)
  PushClip(Mask)
  PopClip
}

///|
/// Retained immutable display list recorded from a `Canvas`.
pub struct Picture {
  width : Int32
  height : Int32
  ops : Array[PictureOp]
  bounds : Bounds
}

///|
/// Target width of the recorded picture in pixels.
pub fn Picture::width(self : Picture) -> Int32 {
  self.width
}

///|
/// Target height of the recorded picture in pixels.
pub fn Picture::height(self : Picture) -> Int32 {
  self.height
}

///|
/// Number of recorded drawing operations.
pub fn Picture::op_count(self : Picture) -> Int32 {
  self.ops.length()
}

///|
/// Bounding box covering every geometric operation in the picture.
pub fn Picture::bounds(self : Picture) -> Bounds {
  self.bounds
}

///|
priv struct Recorder {
  width : Int32
  height : Int32
  ops : Array[PictureOp]
  mut bounds : Bounds
}

///|
fn triangles_bounds(tris : Array[Triangle]) -> Bounds {
  let mut b = Bounds::nothing()
  for t in tris {
    b = b.add_point(t.a).add_point(t.b).add_point(t.c)
  }
  b
}

///|
impl Backend for Recorder with fn width(self) {
  self.width
}

///|
impl Backend for Recorder with fn height(self) {
  self.height
}

///|
impl Backend for Recorder with fn clear(self, color) {
  self.ops.push(Clear(color))
  self.bounds = self.bounds
    .add_point(Vec2::new(0.0F, 0.0F))
    .add_point(Vec2::new(as_float(self.width), as_float(self.height)))
}

///|
impl Backend for Recorder with fn fill_triangles(self, tris, paint) {
  if tris.length() == 0 {
    return
  }
  let b = triangles_bounds(tris)
  self.bounds = self.bounds.union(b)
  self.ops.push(FillTris(tris, paint, b))
}

///|
impl Backend for Recorder with fn fill_mask(self, mask, source, quad, paint) {
  let b = quad.bounds()
  self.bounds = self.bounds.union(b)
  self.ops.push(FillMask(mask, source, quad, paint))
}

///|
impl Backend for Recorder with fn draw_image(self, image, quad, opacity) {
  let b = quad.bounds()
  self.bounds = self.bounds.union(b)
  self.ops.push(DrawImage(image, quad, opacity))
}

///|
impl Backend for Recorder with fn push_clip(self, mask) {
  self.ops.push(PushClip(mask))
}

///|
impl Backend for Recorder with fn pop_clip(self) {
  self.ops.push(PopClip)
}

///|
impl Backend for Recorder with fn flush(_self) {
  ()
}

///|
/// Record all drawing calls emitted by `draw` into an immutable `Picture`.
pub fn Picture::record(
  width : Int32,
  height : Int32,
  draw : (Canvas) -> Unit,
) -> Picture {
  let rec : Recorder = { width, height, ops: [], bounds: Bounds::nothing(), }
  let canvas = Canvas::new(rec)
  draw(canvas)
  canvas.flush()
  { width, height, ops: rec.ops, bounds: rec.bounds, }
}

///|
/// Replay every recorded operation into `backend`.
pub fn Picture::replay(self : Picture, backend : &Backend) -> Unit {
  for op in self.ops {
    match op {
      Clear(color) => backend.clear(color)
      FillTris(tris, paint, _) => backend.fill_triangles(tris, paint)
      FillMask(mask, src, quad, paint) =>
        backend.fill_mask(mask, src, quad, paint)
      DrawImage(image, quad, opacity) =>
        backend.draw_image(image, quad, opacity)
      PushClip(mask) => backend.push_clip(mask)
      PopClip => backend.pop_clip()
    }
  }
  backend.flush()
}

///|
fn op_bounds(op : PictureOp, width : Int32, height : Int32) -> Bounds {
  match op {
    Clear(_) | PushClip(_) | PopClip =>
      {
        min_x: 0.0F,
        min_y: 0.0F,
        max_x: as_float(width),
        max_y: as_float(height),
      }
    FillTris(_, _, b) => b
    FillMask(_, _, q, _) => q.bounds()
    DrawImage(_, q, _) => q.bounds()
  }
}

///|
fn colors_eq(a : @moonrgba.Color, b : @moonrgba.Color) -> Bool {
  let (ar, ag, ab) = a.to_srgb().components()
  let (br, bg, bb) = b.to_srgb().components()
  ar == br && ag == bg && ab == bb && a.alpha == b.alpha
}

///|
fn stops_eq(a : Array[Stop], b : Array[Stop]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i = 0; i < a.length(); i = i + 1 {
    if a[i].offset != b[i].offset || !colors_eq(a[i].color, b[i].color) {
      return false
    }
  }
  true
}

///|
fn paints_eq(a : Paint, b : Paint) -> Bool {
  match (a, b) {
    (Solid(c1), Solid(c2)) => colors_eq(c1, c2)
    (Linear(l1), Linear(l2)) =>
      l1.from == l2.from &&
      l1.to == l2.to &&
      l1.ramp.spread == l2.ramp.spread &&
      stops_eq(l1.ramp.stops, l2.ramp.stops)
    (Radial(r1), Radial(r2)) =>
      r1.centre == r2.centre &&
      r1.radius == r2.radius &&
      r1.focus == r2.focus &&
      r1.space == r2.space &&
      r1.ramp.spread == r2.ramp.spread &&
      stops_eq(r1.ramp.stops, r2.ramp.stops)
    _ => false
  }
}

///|
fn tris_eq(a : Triangle, b : Triangle) -> Bool {
  a.a == b.a && a.b == b.b && a.c == b.c
}

///|
fn ops_equal(a : PictureOp, b : PictureOp) -> Bool {
  match (a, b) {
    (Clear(c1), Clear(c2)) => colors_eq(c1, c2)
    (PopClip, PopClip) => true
    (FillTris(t1, p1, b1), FillTris(t2, p2, b2)) => {
      if b1 != b2 || t1.length() != t2.length() {
        return false
      }
      if !paints_eq(p1, p2) {
        return false
      }
      for i = 0; i < t1.length(); i = i + 1 {
        if !tris_eq(t1[i], t2[i]) {
          return false
        }
      }
      true
    }
    _ => false
  }
}

///|
fn mark_box_tiles(
  b : Bounds,
  cols : Int32,
  rows : Int32,
  tile_size : Int32,
  dirty : Array[Bool],
) -> Unit {
  if b.is_empty() || cols <= 0 || rows <= 0 {
    return
  }
  let ts = as_float(tile_size)
  let mut x0 = (b.min_x / ts).floor().to_int()
  let mut y0 = (b.min_y / ts).floor().to_int()
  let mut x1 = ((b.max_x - 1.0e-4F) / ts).floor().to_int()
  let mut y1 = ((b.max_y - 1.0e-4F) / ts).floor().to_int()
  if x0 < 0 {
    x0 = 0
  }
  if y0 < 0 {
    y0 = 0
  }
  if x1 >= cols {
    x1 = cols - 1
  }
  if y1 >= rows {
    y1 = rows - 1
  }
  for ty = y0; ty <= y1; ty = ty + 1 {
    for tx = x0; tx <= x1; tx = tx + 1 {
      dirty[ty * cols + tx] = true
    }
  }
}

///|
/// Return the `(tx, ty)` coordinates of `tile_size x tile_size` tiles whose operations differ.
pub fn Picture::diff_dirty_tiles(
  self : Picture,
  other : Picture,
  tile_size~ : Int32 = 16,
) -> Array[(Int32, Int32)] {
  let ts = if tile_size > 0 { tile_size } else { 16 }
  let w = if self.width > other.width { self.width } else { other.width }
  let h = if self.height > other.height { self.height } else { other.height }
  if w <= 0 || h <= 0 {
    return []
  }
  let cols = (w + ts - 1) / ts
  let rows = (h + ts - 1) / ts
  let dirty : Array[Bool] = Array::make(cols * rows, false)
  let n1 = self.ops.length()
  let n2 = other.ops.length()
  let shared = if n1 < n2 { n1 } else { n2 }
  for i = 0; i < shared; i = i + 1 {
    if !ops_equal(self.ops[i], other.ops[i]) {
      mark_box_tiles(op_bounds(self.ops[i], w, h), cols, rows, ts, dirty)
      mark_box_tiles(op_bounds(other.ops[i], w, h), cols, rows, ts, dirty)
    }
  }
  for i = shared; i < n1; i = i + 1 {
    mark_box_tiles(op_bounds(self.ops[i], w, h), cols, rows, ts, dirty)
  }
  for i = shared; i < n2; i = i + 1 {
    mark_box_tiles(op_bounds(other.ops[i], w, h), cols, rows, ts, dirty)
  }
  let out : Array[(Int32, Int32)] = []
  for ty = 0; ty < rows; ty = ty + 1 {
    for tx = 0; tx < cols; tx = tx + 1 {
      if dirty[ty * cols + tx] {
        out.push((tx, ty))
      }
    }
  }
  out
}
