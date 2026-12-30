// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Real 2D GPU backend for `@moongfx.Canvas` built on `moonwgpu`.
pub struct WgpuBackend {
  device : @moonwgpu.Device
  width : Int32
  height : Int32
  format : @types.TextureFormat
  target : @moonwgpu.Texture
  target_view : @moonwgpu.TextureView
  path_pipeline : @moonwgpu.RenderPipeline
  glyph_pipeline : @moonwgpu.RenderPipeline
  glyph_bgl : @moonwgpu.BindGroupLayout
  sampler : @moonwgpu.Sampler
  mut clear_color : @moonrgba.Color
  priv clip_stack : Array[ScissorBox]
  priv draws : Array[QueuedDraw]
  mut submitted_draw_count : Int32
  mut submitted_tri_count : Int32
  mut error_state : @core.Refused?
}

///|
/// Create a `WgpuBackend` with an offscreen RGBA render target and WGSL pipelines.
pub fn WgpuBackend::new(
  device : @moonwgpu.Device,
  width : Int32,
  height : Int32,
  format~ : @types.TextureFormat = @types.TextureFormat::Rgba8unorm,
) -> WgpuBackend raise @core.Refused {
  let w = if width < 1 { 1 } else { width }
  let h = if height < 1 { 1 } else { height }
  let target = device.create_texture(
    descriptor=@types.TextureDescriptor::new(
      size=@types.Extent3d::new(width=w, height=h),
      format~,
      usage=@types.TextureUsages::render_attachment() |
        @types.TextureUsages::copy_src(),
      label="moongfx-target",
    ),
  )
  let target_view = target.create_view()
  let (path_vs, path_fs, glyph_vs, glyph_fs, vs_entry, fs_entry) = create_stage_shaders(
    device,
  )
  let path_layout = device.create_pipeline_layout(
    descriptor=@types.PipelineLayoutDescriptor::new(bind_group_layouts=[]),
  )
  let path_pipeline = device.create_render_pipeline(
    descriptor=@types.RenderPipelineDescriptor::new(
      layout=path_layout.id(),
      vertex=@types.VertexState::new(
        shader=path_vs.id(),
        entry_point=vs_entry,
        buffers=[
          @types.VertexBufferLayout::new(
            array_stride=24,
            step_mode=@types.VertexStepMode::Vertex,
            attributes=[
              @types.VertexAttribute::new(
                format=@types.VertexFormat::Float32x2,
                offset=0,
                shader_location=0,
              ),
              @types.VertexAttribute::new(
                format=@types.VertexFormat::Float32x4,
                offset=8,
                shader_location=1,
              ),
            ],
          ),
        ],
      ),
      fragment=@types.FragmentState::new(
        shader=path_fs.id(),
        entry_point=fs_entry,
        targets=[@types.ColorTargetState::new(format~, blend=alpha_blend())],
      ),
      label="moongfx-path-pipeline",
    ),
  )
  let glyph_bgl = device.create_bind_group_layout(
    descriptor=@types.BindGroupLayoutDescriptor::new(entries=[
      @types.BindGroupLayoutEntry::new(
        binding=0,
        visibility=@types.ShaderStages::fragment(),
        kind=@types.BindingLayout::Texture(@types.TextureBindingLayout::new()),
      ),
      @types.BindGroupLayoutEntry::new(
        binding=1,
        visibility=@types.ShaderStages::fragment(),
        kind=@types.BindingLayout::Sampler(@types.SamplerBindingLayout::new()),
      ),
    ]),
  )
  let glyph_layout = device.create_pipeline_layout(
    descriptor=@types.PipelineLayoutDescriptor::new(bind_group_layouts=[
      glyph_bgl.id(),
    ]),
  )
  let glyph_pipeline = device.create_render_pipeline(
    descriptor=@types.RenderPipelineDescriptor::new(
      layout=glyph_layout.id(),
      vertex=@types.VertexState::new(
        shader=glyph_vs.id(),
        entry_point=vs_entry,
        buffers=[
          @types.VertexBufferLayout::new(
            array_stride=32,
            step_mode=@types.VertexStepMode::Vertex,
            attributes=[
              @types.VertexAttribute::new(
                format=@types.VertexFormat::Float32x2,
                offset=0,
                shader_location=0,
              ),
              @types.VertexAttribute::new(
                format=@types.VertexFormat::Float32x2,
                offset=8,
                shader_location=1,
              ),
              @types.VertexAttribute::new(
                format=@types.VertexFormat::Float32x4,
                offset=16,
                shader_location=2,
              ),
            ],
          ),
        ],
      ),
      fragment=@types.FragmentState::new(
        shader=glyph_fs.id(),
        entry_point=fs_entry,
        targets=[@types.ColorTargetState::new(format~, blend=alpha_blend())],
      ),
      label="moongfx-glyph-pipeline",
    ),
  )
  let sampler = device.create_sampler(
    descriptor=@types.SamplerDescriptor::new(
      mag_filter=@types.FilterMode::Linear,
      min_filter=@types.FilterMode::Linear,
    ),
  )
  {
    device,
    width: w,
    height: h,
    format,
    target,
    target_view,
    path_pipeline,
    glyph_pipeline,
    glyph_bgl,
    sampler,
    clear_color: @moonrgba.Color::rgb(0, 0, 0),
    clip_stack: [],
    draws: [],
    submitted_draw_count: 0,
    submitted_tri_count: 0,
    error_state: None,
  }
}

///|
/// Return the underlying offscreen `moonwgpu.Texture`.
pub fn WgpuBackend::target(self : WgpuBackend) -> @moonwgpu.Texture {
  self.target
}

///|
/// Total draw calls submitted by the most recent `flush`.
pub fn WgpuBackend::submitted_draws(self : WgpuBackend) -> Int32 {
  self.submitted_draw_count
}

///|
/// Total triangles submitted by the most recent `flush`.
pub fn WgpuBackend::submitted_triangles(self : WgpuBackend) -> Int32 {
  self.submitted_tri_count
}

///|
/// Return the last deferred GPU error captured during `flush` or draw queueing, if any.
pub fn WgpuBackend::last_error(self : WgpuBackend) -> @core.Refused? {
  self.error_state
}

///|
fn WgpuBackend::active_scissor(self : WgpuBackend) -> ScissorBox {
  if self.clip_stack.is_empty() {
    { x: 0, y: 0, w: self.width, h: self.height, }
  } else {
    self.clip_stack[self.clip_stack.length() - 1]
  }
}

///|
fn WgpuBackend::upload_texture_bind_group(
  self : WgpuBackend,
  tex_w : Int32,
  tex_h : Int32,
  rgba : Bytes,
) -> @moonwgpu.BindGroup raise @core.Refused {
  let w = if tex_w < 1 { 1 } else { tex_w }
  let h = if tex_h < 1 { 1 } else { tex_h }
  let texture = self.device.create_texture(
    descriptor=@types.TextureDescriptor::new(
      size=@types.Extent3d::new(width=w, height=h),
      format=@types.TextureFormat::Rgba8unorm,
      usage=@types.TextureUsages::copy_dst() |
        @types.TextureUsages::texture_binding(),
    ),
  )
  self.device
  .queue()
  .write_texture(
    destination=@types.TexelCopyTextureInfo::new(texture=texture.id()),
    data=rgba,
    layout=@types.TexelCopyBufferLayout::new(
      offset=0,
      bytes_per_row=w * 4,
      rows_per_image=h,
    ),
  )
  let view = texture.create_view()
  self.device.create_bind_group(
    descriptor=@types.BindGroupDescriptor::new(layout=self.glyph_bgl.id(), entries=[
      @types.BindGroupEntry::new(
        binding=0,
        resource=@types.BindingResource::TextureView(view.id()),
      ),
      @types.BindGroupEntry::new(
        binding=1,
        resource=@types.BindingResource::Sampler(self.sampler.id()),
      ),
    ]),
  )
}

///|
fn WgpuBackend::queue_textured_quad(
  self : WgpuBackend,
  quad : @moongfx.Quad,
  source : @moongfx.Bounds,
  tex_w : Int32,
  tex_h : Int32,
  rgba : Bytes,
  tint : (Float, Float, Float, Float),
) -> Unit {
  let bg = self.upload_texture_bind_group(tex_w, tex_h, rgba) catch {
    err => {
      self.error_state = Some(err)
      return
    }
  }
  let tw = if tex_w <= 0 { 1.0F } else { Float::from_int(tex_w) }
  let th = if tex_h <= 0 { 1.0F } else { Float::from_int(tex_h) }
  let u0 = source.min_x / tw
  let v0 = source.min_y / th
  let u1 = source.max_x / tw
  let v1 = source.max_y / th
  let (r, g, b, a) = tint
  let bytes : Array[Byte] = Array(capacity=6 * 32)
  let push_v = fn(pt : @moonmath.Vec2, u : Float, v : Float) {
    append_glyph_vertex(
      bytes,
      to_ndc_x(pt.x, self.width),
      to_ndc_y(pt.y, self.height),
      u,
      v,
      r,
      g,
      b,
      a,
    )
  }
  push_v(quad.top_left, u0, v0)
  push_v(quad.top_right, u1, v0)
  push_v(quad.bottom_right, u1, v1)
  push_v(quad.top_left, u0, v0)
  push_v(quad.bottom_right, u1, v1)
  push_v(quad.bottom_left, u0, v1)
  self.draws.push(
    Textured(
      vertices=Bytes::from_array(bytes),
      bind_group=bg,
      scissor=self.active_scissor(),
    ),
  )
}

///|
/// Read back the rendered target texture as tightly packed `width * height * 4` RGBA bytes.
pub fn WgpuBackend::readback_rgba(
  self : WgpuBackend,
) -> Array[Byte] raise @core.Refused {
  let row_bytes = self.width * 4
  let aligned_row = (row_bytes + 255) / 256 * 256
  let buf_size = aligned_row * self.height
  let readback = self.device.create_buffer(
    descriptor=@types.BufferDescriptor::new(
      size=buf_size,
      usage=@types.BufferUsages::copy_dst() | @types.BufferUsages::map_read(),
    ),
  )
  let encoder = self.device.create_command_encoder(label="moongfx-readback")
  encoder.copy_texture_to_buffer(
    source=@types.TexelCopyTextureInfo::new(texture=self.target.id()),
    destination=@types.TexelCopyBufferInfo::new(
      buffer=readback.id(),
      layout=@types.TexelCopyBufferLayout::new(
        offset=0,
        bytes_per_row=aligned_row,
        rows_per_image=self.height,
      ),
    ),
    copy_size=@types.Extent3d::new(width=self.width, height=self.height),
  )
  self.device.queue().submit(command_buffers=[encoder.finish()])
  readback.map_read()
  let mapped = readback.get_mapped_range()
  readback.unmap()
  let out : Array[Byte] = Array(capacity=row_bytes * self.height)
  for y in 0..<self.height {
    let base = y * aligned_row
    for x in 0..<row_bytes {
      out.push(mapped[base + x])
    }
  }
  out
}
