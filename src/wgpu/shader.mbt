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
