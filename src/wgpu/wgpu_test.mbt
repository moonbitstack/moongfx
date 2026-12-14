// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "WgpuBackend executes Canvas clear, shapes, text, and clip on memory HAL" {
  let mem = @memory.Backend::new()
  let device = @moonwgpu.Instance::new(backend=mem)
    .request_adapter()
    .request_device()
  let backend = try! @wgpu.WgpuBackend::new(device, 64, 48)
  let canvas = @moongfx.Canvas::new(backend)
  canvas.clear(@moonrgba.Color::rgb(12, 16, 24))
  canvas.fill_rect(
    { min_x: 4.0F, min_y: 4.0F, max_x: 28.0F, max_y: 20.0F, },
    @moongfx.solid(@moonrgba.Color::rgb(220, 60, 40)),
  )
  canvas.fill_circle(
    @moonmath.Vec2::new(48.0F, 24.0F),
    8.0F,
    @moongfx.solid(@moonrgba.Color::rgb(60, 180, 120)),
  )
  let cache = @moongfx.GlyphCache::new(@moongfx.DemoFace::new())
  ignore(
    canvas.fill_text(
      @moonmath.Vec2::new(4.0F, 40.0F),
      "HI",
      12.0F,
      @moongfx.solid(@moonrgba.Color::rgb(255, 255, 255)),
      cache,
    ),
  )
  canvas.save()
  canvas.clip(
    @moongfx.Path::builder()
    .rect({ min_x: 0.0F, min_y: 0.0F, max_x: 32.0F, max_y: 32.0F, })
    .build(),
  )
  canvas.fill_rect(
    { min_x: 0.0F, min_y: 0.0F, max_x: 64.0F, max_y: 48.0F, },
    @moongfx.solid(@moonrgba.Color::rgb(0, 0, 255, alpha=0.25)),
  )
  canvas.restore()
  canvas.flush()
  assert_true(backend.last_error() is None)
  assert_true(backend.submitted_draws() >= 4)
  assert_true(backend.submitted_triangles() >= 6)
  let rgba = try! backend.readback_rgba()
  assert_eq(rgba.length(), 64 * 48 * 4)

  // Verify WGSL modules parse and validate cleanly on Memory HAL.
  let path_mod = device.create_shader_module(
    descriptor=@types.ShaderModuleDescriptor::wgsl(
      label="wgsl-path-check",
      source=@wgpu.path_wgsl,
    ),
  )
  assert_eq(path_mod.get_compilation_info().messages.length(), 0)
  let glyph_mod = device.create_shader_module(
    descriptor=@types.ShaderModuleDescriptor::wgsl(
      label="wgsl-glyph-check",
      source=@wgpu.glyph_wgsl,
    ),
  )
  assert_eq(glyph_mod.get_compilation_info().messages.length(), 0)
}
