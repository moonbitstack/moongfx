// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// WGSL shader for solid and gradient-sampled 2D tessellated triangles.
pub let path_wgsl : String =
  #|struct PathOut {
  #|  @builtin(position) pos: vec4<f32>,
  #|  @location(0) color: vec4<f32>,
  #|}
  #|
  #|@vertex
  #|fn vs_main(
  #|  @location(0) pos: vec2<f32>,
  #|  @location(1) color: vec4<f32>,
  #|) -> PathOut {
  #|  var out: PathOut;
  #|  out.pos = vec4<f32>(pos.x, pos.y, 0.0, 1.0);
  #|  out.color = color;
  #|  return out;
  #|}
  #|
  #|@fragment
  #|fn fs_main(in: PathOut) -> @location(0) vec4<f32> {
  #|  return in.color;
  #|}

///|
/// WGSL shader for textured quads (glyph coverage masks and RGBA images).
pub let glyph_wgsl : String =
  #|struct GlyphOut {
  #|  @builtin(position) pos: vec4<f32>,
  #|  @location(0) uv: vec2<f32>,
  #|  @location(1) color: vec4<f32>,
  #|}
  #|
  #|@group(0) @binding(0) var atlas_tex: texture_2d<f32>;
  #|@group(0) @binding(1) var atlas_samp: sampler;
  #|
  #|@vertex
  #|fn vs_main(
  #|  @location(0) pos: vec2<f32>,
  #|  @location(1) uv: vec2<f32>,
  #|  @location(2) color: vec4<f32>,
  #|) -> GlyphOut {
  #|  var out: GlyphOut;
  #|  out.pos = vec4<f32>(pos.x, pos.y, 0.0, 1.0);
  #|  out.uv = uv;
  #|  out.color = color;
  #|  return out;
  #|}
  #|
  #|@fragment
  #|fn fs_main(in: GlyphOut) -> @location(0) vec4<f32> {
  #|  let texel = textureSample(atlas_tex, atlas_samp, in.uv);
  #|  return in.color * texel;
  #|}

///|
priv struct ScissorBox {
  x : Int32
  y : Int32
  w : Int32
  h : Int32
}

///|
priv enum QueuedDraw {
  Path(vertices~ : Bytes, vertex_count~ : Int32, scissor~ : ScissorBox)
  Textured(
    vertices~ : Bytes,
    bind_group~ : @moonwgpu.BindGroup,
    scissor~ : ScissorBox,
  )
}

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
fn push_f32_le(out : Array[Byte], value : Float) -> Unit {
  let bits = value.reinterpret_as_uint()
  for i in 0..<4 {
    out.push(((bits >> (i * 8)) & 0xFFU).to_byte())
  }
}

///|
fn append_path_vertex(
  out : Array[Byte],
  x : Float,
  y : Float,
  r : Float,
  g : Float,
  b : Float,
  a : Float,
) -> Unit {
  push_f32_le(out, x)
  push_f32_le(out, y)
  push_f32_le(out, r)
  push_f32_le(out, g)
  push_f32_le(out, b)
  push_f32_le(out, a)
}

///|
fn append_glyph_vertex(
  out : Array[Byte],
  x : Float,
  y : Float,
  u : Float,
  v : Float,
  r : Float,
  g : Float,
  b : Float,
  a : Float,
) -> Unit {
  push_f32_le(out, x)
  push_f32_le(out, y)
  push_f32_le(out, u)
  push_f32_le(out, v)
  push_f32_le(out, r)
  push_f32_le(out, g)
  push_f32_le(out, b)
  push_f32_le(out, a)
}

///|
fn to_ndc_x(x : Float, width : Int32) -> Float {
  let w = if width <= 0 { 1.0F } else { Float::from_int(width) }
  x / w * 2.0F - 1.0F
}

///|
fn to_ndc_y(y : Float, height : Int32) -> Float {
  let h = if height <= 0 { 1.0F } else { Float::from_int(height) }
  1.0F - y / h * 2.0F
}

///|
fn alpha_blend() -> @types.BlendState {
  @types.BlendState::new(
    color=@types.BlendComponent::new(
      operation=@types.BlendOperation::Add,
      src_factor=@types.BlendFactor::SrcAlpha,
      dst_factor=@types.BlendFactor::OneMinusSrcAlpha,
    ),
    alpha=@types.BlendComponent::new(
      operation=@types.BlendOperation::Add,
      src_factor=@types.BlendFactor::One,
      dst_factor=@types.BlendFactor::OneMinusSrcAlpha,
    ),
  )
}

///|
fn check_shader(shader : @moonwgpu.ShaderModule) -> Unit raise @core.Refused {
  let info = shader.get_compilation_info()
  for msg in info.messages {
    if msg.kind == @types.CompilationMessageType::Error {
      raise @core.invalid(
        @types.ErrorKind::InvalidShaderModule,
        "shader",
        "valid WGSL",
        msg.message,
      )
    }
  }
}

///|
#cfg(target="native")
fn create_stage_shaders(
  device : @moonwgpu.Device,
) -> (
  @moonwgpu.ShaderModule,
  @moonwgpu.ShaderModule,
  @moonwgpu.ShaderModule,
  @moonwgpu.ShaderModule,
  String,
  String,
) raise @core.Refused {
  let path_vs = device.create_shader_module(
    descriptor=@types.ShaderModuleDescriptor::spirv(
      label="moongfx-path-vs",
      words=path_vertex_spv,
    ),
  )
  check_shader(path_vs)
  let path_fs = device.create_shader_module(
    descriptor=@types.ShaderModuleDescriptor::spirv(
      label="moongfx-path-fs",
      words=path_fragment_spv,
    ),
  )
  check_shader(path_fs)
  let glyph_vs = device.create_shader_module(
    descriptor=@types.ShaderModuleDescriptor::spirv(
      label="moongfx-glyph-vs",
      words=glyph_vertex_spv,
    ),
  )
  check_shader(glyph_vs)
  let glyph_fs = device.create_shader_module(
    descriptor=@types.ShaderModuleDescriptor::spirv(
      label="moongfx-glyph-fs",
      words=glyph_fragment_spv,
    ),
  )
  check_shader(glyph_fs)
  (path_vs, path_fs, glyph_vs, glyph_fs, "main", "main")
}

///|
#cfg(not(target="native"))
fn create_stage_shaders(
  device : @moonwgpu.Device,
) -> (
  @moonwgpu.ShaderModule,
  @moonwgpu.ShaderModule,
  @moonwgpu.ShaderModule,
  @moonwgpu.ShaderModule,
  String,
  String,
) raise @core.Refused {
  let path_shader = device.create_shader_module(
    descriptor=@types.ShaderModuleDescriptor::wgsl(
      label="moongfx-path",
      source=path_wgsl,
    ),
  )
  check_shader(path_shader)
  let glyph_shader = device.create_shader_module(
    descriptor=@types.ShaderModuleDescriptor::wgsl(
      label="moongfx-glyph",
      source=glyph_wgsl,
    ),
  )
  check_shader(glyph_shader)
  (path_shader, path_shader, glyph_shader, glyph_shader, "vs_main", "fs_main")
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
