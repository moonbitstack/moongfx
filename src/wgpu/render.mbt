// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub impl @moongfx.Backend for WgpuBackend with fn width(self) {
  self.width
}

///|
pub impl @moongfx.Backend for WgpuBackend with fn height(self) {
  self.height
}

///|
pub impl @moongfx.Backend for WgpuBackend with fn clear(self, color) {
  self.clear_color = color
  self.draws.clear()
  self.error_state = None
}

///|
pub impl @moongfx.Backend for WgpuBackend with fn fill_triangles(
  self,
  triangles,
  paint,
) {
  if triangles.is_empty() {
    return
  }
  let bytes : Array[Byte] = Array(capacity=triangles.length() * 3 * 24)
  for tri in triangles {
    for pt in [tri.a, tri.b, tri.c] {
      let (r, g, b, a) = paint.sample(pt)
      append_path_vertex(
        bytes,
        to_ndc_x(pt.x, self.width),
        to_ndc_y(pt.y, self.height),
        r,
        g,
        b,
        a,
      )
    }
  }
  self.draws.push(
    Path(
      vertices=Bytes::from_array(bytes),
      vertex_count=triangles.length() * 3,
      scissor=self.active_scissor(),
    ),
  )
}

///|
pub impl @moongfx.Backend for WgpuBackend with fn fill_mask(
  self,
  mask,
  source,
  quad,
  paint,
) {
  if mask.width <= 0 || mask.height <= 0 {
    return
  }
  let rgba : Array[Byte] = Array(capacity=mask.width * mask.height * 4)
  for cov in mask.data {
    rgba.push(b'\xff')
    rgba.push(b'\xff')
    rgba.push(b'\xff')
    rgba.push(cov)
  }
  let centre = @moonmath.Vec2::new(
    (quad.top_left.x + quad.bottom_right.x) * 0.5F,
    (quad.top_left.y + quad.bottom_right.y) * 0.5F,
  )
  let (r, g, b, a) = paint.sample(centre)
  self.queue_textured_quad(
    quad,
    source,
    mask.width,
    mask.height,
    Bytes::from_array(rgba),
    (r, g, b, a),
  )
}

///|
pub impl @moongfx.Backend for WgpuBackend with fn draw_image(
  self,
  image,
  quad,
  opacity,
) {
  if image.width <= 0 || image.height <= 0 {
    return
  }
  let bounds : @moongfx.Bounds = {
    min_x: 0.0F,
    min_y: 0.0F,
    max_x: Float::from_int(image.width),
    max_y: Float::from_int(image.height),
  }
  let rgba = image.convert(@moonimage.PixelFormat::Rgba8).pixels
  self.queue_textured_quad(
    quad,
    bounds,
    image.width,
    image.height,
    rgba,
    (1.0F, 1.0F, 1.0F, opacity),
  )
}

///|
pub impl @moongfx.Backend for WgpuBackend with fn push_clip(self, mask) {
  let cur = self.active_scissor()
  let mut min_x = mask.width
  let mut min_y = mask.height
  let mut max_x = 0
  let mut max_y = 0
  let mw = if mask.width < self.width { mask.width } else { self.width }
  let mh = if mask.height < self.height { mask.height } else { self.height }
  for y in 0..<mh {
    for x in 0..<mw {
      if mask.data[y * mask.width + x].to_int() > 0 {
        if x < min_x {
          min_x = x
        }
        if y < min_y {
          min_y = y
        }
        if x + 1 > max_x {
          max_x = x + 1
        }
        if y + 1 > max_y {
          max_y = y + 1
        }
      }
    }
  }
  let next = if min_x >= max_x || min_y >= max_y {
    { x: cur.x, y: cur.y, w: 0, h: 0, }
  } else {
    let x0 = if min_x > cur.x { min_x } else { cur.x }
    let y0 = if min_y > cur.y { min_y } else { cur.y }
    let cur_x1 = cur.x + cur.w
    let cur_y1 = cur.y + cur.h
    let x1 = if max_x < cur_x1 { max_x } else { cur_x1 }
    let y1 = if max_y < cur_y1 { max_y } else { cur_y1 }
    {
      x: x0,
      y: y0,
      w: if x1 > x0 {
        x1 - x0
      } else {
        0
      },
      h: if y1 > y0 {
        y1 - y0
      } else {
        0
      },
    }
  }
  self.clip_stack.push(next)
}

///|
pub impl @moongfx.Backend for WgpuBackend with fn pop_clip(self) {
  if !self.clip_stack.is_empty() {
    ignore(self.clip_stack.pop())
  }
}

///|
pub impl @moongfx.Backend for WgpuBackend with fn flush(self) {
  let prepared : Array[(QueuedDraw, @moonwgpu.Buffer)] = []
  try {
    for draw in self.draws {
      match draw {
        Path(vertices~, vertex_count~, scissor~) => {
          if scissor.w <= 0 || scissor.h <= 0 || vertex_count <= 0 {
            continue
          }
          let vb = self.device.create_buffer(
            descriptor=@types.BufferDescriptor::new(
              size=vertices.length(),
              usage=@types.BufferUsages::vertex() |
                @types.BufferUsages::copy_dst(),
            ),
          )
          self.device.queue().write_buffer(buffer=vb, offset=0, data=vertices)
          prepared.push((draw, vb))
        }
        Textured(vertices~, bind_group=_, scissor~) => {
          if scissor.w <= 0 || scissor.h <= 0 {
            continue
          }
          let vb = self.device.create_buffer(
            descriptor=@types.BufferDescriptor::new(
              size=vertices.length(),
              usage=@types.BufferUsages::vertex() |
                @types.BufferUsages::copy_dst(),
            ),
          )
          self.device.queue().write_buffer(buffer=vb, offset=0, data=vertices)
          prepared.push((draw, vb))
        }
      }
    }
  } catch {
    err => {
      self.error_state = Some(err)
      return
    }
  }
  let encoder = self.device.create_command_encoder(label="moongfx-flush")
  let pass = try {
    let (r, g, b) = self.clear_color.components()
    encoder.begin_render_pass(
      descriptor=@types.RenderPassDescriptor::new(
        color_attachments=[
          @types.ColorAttachment::new(
            view=self.target_view.id(),
            load_op=@types.LoadOp::Clear,
            clear_value=@types.Color::new(r~, g~, b~, a=self.clear_color.alpha),
          ),
        ],
        label="moongfx-pass",
      ),
    )
  } catch {
    err => {
      self.error_state = Some(err)
      return
    }
  }
  let mut draws_sent = 0
  let mut tris_sent = 0
  try {
    for item in prepared {
      let (draw, vb) = item
      match draw {
        Path(vertices=_, vertex_count~, scissor~) => {
          pass.set_pipeline(pipeline=self.path_pipeline)
          pass.set_scissor_rect(
            x=scissor.x,
            y=scissor.y,
            width=scissor.w,
            height=scissor.h,
          )
          pass.set_vertex_buffer(slot=0, buffer=vb)
          pass.draw(arguments=@types.DrawArguments::new(vertex_count~))
          draws_sent = draws_sent + 1
          tris_sent = tris_sent + vertex_count / 3
        }
        Textured(vertices=_, bind_group~, scissor~) => {
          pass.set_pipeline(pipeline=self.glyph_pipeline)
          pass.set_bind_group(index=0, bind_group~)
          pass.set_scissor_rect(
            x=scissor.x,
            y=scissor.y,
            width=scissor.w,
            height=scissor.h,
          )
          pass.set_vertex_buffer(slot=0, buffer=vb)
          pass.draw(arguments=@types.DrawArguments::new(vertex_count=6))
          draws_sent = draws_sent + 1
          tris_sent = tris_sent + 2
        }
      }
    }
    pass.end()
    self.device.queue().submit(command_buffers=[encoder.finish()])
  } catch {
    err => {
      self.error_state = Some(err)
      return
    }
  }
  self.submitted_draw_count = draws_sent
  self.submitted_tri_count = tris_sent
  self.draws.clear()
}
