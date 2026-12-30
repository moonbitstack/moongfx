// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Software rasterizing `moonsurf` backend powered by `moongfx/soft`.
pub struct SoftSurfBackend {
  vp : @spec.Viewport
  surface : @soft.Surface
  canvas : @moongfx.Canvas
  glyphs : @moongfx.GlyphCache
  images : Map[String, @raster.Image]
}

///|
/// Create a `SoftSurfBackend` sized to a `moonsurf` `Viewport`.
pub fn SoftSurfBackend::new(
  vp : @spec.Viewport,
  glyphs~ : @moongfx.GlyphCache = @moongfx.GlyphCache::new(
    @moongfx.DemoFace::new(),
  ),
) -> SoftSurfBackend {
  let w = vp.width.to_int()
  let h = vp.height.to_int()
  let safe_w = if w < 1 { 1 } else { w }
  let safe_h = if h < 1 { 1 } else { h }
  let surface = @soft.Surface::new(safe_w, safe_h)
  let canvas = @moongfx.Canvas::new(surface)
  { vp, surface, canvas, glyphs, images: Map([]), }
}

///|
/// Register a raster image by id for `@spec.DrawCmd::Image` commands.
pub fn SoftSurfBackend::register_image(
  self : SoftSurfBackend,
  id : String,
  img : @raster.Image,
) -> Unit {
  self.images.set(id, img)
}

///|
/// Return the underlying software surface.
pub fn SoftSurfBackend::surface(self : SoftSurfBackend) -> @soft.Surface {
  self.surface
}

///|
/// Snapshot the rendered RGBA pixels as a `moonimage` `Image`.
pub fn SoftSurfBackend::to_image(self : SoftSurfBackend) -> @raster.Image {
  self.surface.to_image()
}

///|
/// Return the raw RGBA byte buffer of the surface.
pub fn SoftSurfBackend::pixels(self : SoftSurfBackend) -> Array[Byte] {
  self.surface.pixels
}

///|
fn to_bounds(r : @moonmath.Rect) -> @moongfx.Bounds {
  let lo = r.min()
  let hi = r.max()
  { min_x: lo.x, min_y: lo.y, max_x: hi.x, max_y: hi.y, }
}

///|
fn to_paint(fill : @spec.Fill) -> @moongfx.Paint {
  match fill {
    @spec.Fill::Solid(c) => @moongfx.solid(c)
    @spec.Fill::LinearGradient(x0~, y0~, x1~, y1~, stops~) => {
      let gstops : Array[@moongfx.Stop] = Array(capacity=stops.length())
      for s in stops {
        gstops.push({ offset: Float::from_double(s.offset), color: s.color, })
      }
      @moongfx.linear(
        @moonmath.Vec2::new(Float::from_double(x0), Float::from_double(y0)),
        @moonmath.Vec2::new(Float::from_double(x1), Float::from_double(y1)),
        @moongfx.Gradient::new(gstops),
      )
    }
    @spec.Fill::RadialGradient(cx~, cy~, r~, stops~) => {
      let gstops : Array[@moongfx.Stop] = Array(capacity=stops.length())
      for s in stops {
        gstops.push({ offset: Float::from_double(s.offset), color: s.color, })
      }
      let c = @moonmath.Vec2::new(
        Float::from_double(cx),
        Float::from_double(cy),
      )
      @moongfx.radial(c, Float::from_double(r), @moongfx.Gradient::new(gstops))
    }
  }
}

///|
fn to_path(ops : Array[@spec.PathOp]) -> @moongfx.Path {
  let b = @moongfx.Path::builder()
  for op in ops {
    match op {
      @spec.PathOp::MoveTo(x, y) =>
        ignore(
          b.move_to(
            @moonmath.Vec2::new(Float::from_double(x), Float::from_double(y)),
          ),
        )
      @spec.PathOp::LineTo(x, y) =>
        ignore(
          b.line_to(
            @moonmath.Vec2::new(Float::from_double(x), Float::from_double(y)),
          ),
        )
      @spec.PathOp::QuadTo(cx, cy, x, y) =>
        ignore(
          b.quad_to(
            @moonmath.Vec2::new(Float::from_double(cx), Float::from_double(cy)),
            @moonmath.Vec2::new(Float::from_double(x), Float::from_double(y)),
          ),
        )
      @spec.PathOp::CubicTo(c1x, c1y, c2x, c2y, x, y) =>
        ignore(
          b.cubic_to(
            @moonmath.Vec2::new(
              Float::from_double(c1x),
              Float::from_double(c1y),
            ),
            @moonmath.Vec2::new(
              Float::from_double(c2x),
              Float::from_double(c2y),
            ),
            @moonmath.Vec2::new(Float::from_double(x), Float::from_double(y)),
          ),
        )
      @spec.PathOp::Close => ignore(b.close())
    }
  }
  b.build()
}

///|
fn SoftSurfBackend::draw_cmd(
  self : SoftSurfBackend,
  cmd : @spec.DrawCmd,
) -> Unit {
  match cmd {
    @spec.DrawCmd::Rect(rect~, radius~, fill~, stroke~) => {
      let b = to_bounds(rect)
      let corners = @moongfx.Corners::same(Float::from_double(radius))
      match fill {
        Some(f) => self.canvas.fill_rounded_rect(b, corners, to_paint(f))
        None => ()
      }
      match stroke {
        Some(st) =>
          self.canvas.stroke_rounded_rect(
            b,
            corners,
            @moongfx.Stroke::new(Float::from_double(st.width)),
            @moongfx.solid(st.color),
          )
        None => ()
      }
    }
    @spec.DrawCmd::Circle(cx~, cy~, r~, fill~, stroke~) => {
      let c = @moonmath.Vec2::new(
        Float::from_double(cx),
        Float::from_double(cy),
      )
      let rad = Float::from_double(r)
      match fill {
        Some(f) => self.canvas.fill_circle(c, rad, to_paint(f))
        None => ()
      }
      match stroke {
        Some(st) =>
          self.canvas.stroke_circle(
            c,
            rad,
            @moongfx.Stroke::new(Float::from_double(st.width)),
            @moongfx.solid(st.color),
          )
        None => ()
      }
    }
    @spec.DrawCmd::Path(ops~, fill~, stroke~) => {
      let path = to_path(ops)
      match fill {
        Some(f) => self.canvas.fill(path, to_paint(f))
        None => ()
      }
      match stroke {
        Some(st) =>
          self.canvas.stroke_path(
            path,
            @moongfx.Stroke::new(Float::from_double(st.width)),
            @moongfx.solid(st.color),
          )
        None => ()
      }
    }
    @spec.DrawCmd::TextRun(x~, y~, text~, size~, color~, ..) =>
      ignore(
        self.canvas.fill_text(
          @moonmath.Vec2::new(Float::from_double(x), Float::from_double(y)),
          text,
          Float::from_double(size),
          @moongfx.solid(color),
          self.glyphs,
        ),
      )
    @spec.DrawCmd::Image(id~, dst~, opacity~) =>
      match self.images.get(id) {
        Some(img) =>
          self.canvas.draw_image_in(
            img,
            to_bounds(dst),
            opacity=Float::from_double(opacity),
          )
        None => ()
      }
    @spec.DrawCmd::PushClip(rect) => {
      self.canvas.save()
      self.canvas.clip(@moongfx.Path::builder().rect(to_bounds(rect)).build())
    }
    @spec.DrawCmd::PopClip => self.canvas.restore()
    @spec.DrawCmd::PushTransform(m) => {
      self.canvas.save()
      self.canvas.apply(m)
    }
    @spec.DrawCmd::PopTransform => self.canvas.restore()
    @spec.DrawCmd::Shadow(rect~, radius~, shadow~) => {
      let b = to_bounds(rect)
      let spread = Float::from_double(shadow.spread)
      let dx = Float::from_double(shadow.dx)
      let dy = Float::from_double(shadow.dy)
      let sb : @moongfx.Bounds = {
        min_x: b.min_x + dx - spread,
        min_y: b.min_y + dy - spread,
        max_x: b.max_x + dx + spread,
        max_y: b.max_y + dy + spread,
      }
      let rad = Float::from_double(radius)
      let rad = if rad + spread > 0.0F { rad + spread } else { 0.0F }
      self.canvas.fill_rounded_rect(
        sb,
        @moongfx.Corners::same(rad),
        @moongfx.solid(shadow.color),
      )
    }
    @spec.DrawCmd::Retained(cmds~, ..) =>
      for sub in cmds {
        self.draw_cmd(sub)
      }
    @spec.DrawCmd::PushOpacity(_) | @spec.DrawCmd::PopOpacity => ()
    @spec.DrawCmd::Mesh2D(..) | @spec.DrawCmd::Cells(..) => ()
  }
}

///|
pub impl @spec.Backend for SoftSurfBackend with fn name(_self) {
  "moongfx/soft"
}

///|
pub impl @spec.Backend for SoftSurfBackend with fn viewport(self) {
  self.vp
}

///|
pub impl @spec.Backend for SoftSurfBackend with fn present(self, frame) {
  let cmds = @lower.flatten(frame)
  self.canvas.clear(frame.background)
  for cmd in cmds {
    self.draw_cmd(cmd)
  }
  self.canvas.flush()
}
