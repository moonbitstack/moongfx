// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "WgpuBackend renders rect and DemoFace text live on Vulkan lavapipe" {
  let live = @env.get_env_var("MOONGFX_VULKAN_LIVE") is Some(_)
  let vk = @vulkan.open()
  if !vk.available() {
    if live {
      abort(
        "MOONGFX_VULKAN_LIVE is set but Vulkan is unavailable: " + vk.reason(),
      )
    }
    return
  }
  let device = @moonwgpu.Instance::new(backend=vk)
    .request_adapter()
    .request_device()
  let backend = try! @wgpu.WgpuBackend::new(device, 64, 48)
  let canvas = @moongfx.Canvas::new(backend)
  canvas.clear(@moonrgba.Color::rgb(10, 20, 30))
  canvas.fill_rect(
    { min_x: 4.0F, min_y: 4.0F, max_x: 24.0F, max_y: 20.0F, },
    @moongfx.solid(@moonrgba.Color::rgb(240, 20, 20)),
  )
  let cache = @moongfx.GlyphCache::new(@moongfx.DemoFace::new())
  ignore(
    canvas.fill_text(
      @moonmath.Vec2::new(6.0F, 40.0F),
      "M",
      14.0F,
      @moongfx.solid(@moonrgba.Color::rgb(255, 255, 255)),
      cache,
    ),
  )
  canvas.flush()
  assert_true(backend.last_error() is None)
  let rgba = try! backend.readback_rgba()
  assert_eq(rgba.length(), 64 * 48 * 4)

  // Inside red rect at (12, 12)
  let inside = (12 * 64 + 12) * 4
  assert_true(rgba[inside].to_int() > 200)
  assert_true(rgba[inside + 1].to_int() < 40)
  assert_eq(rgba[inside + 3].to_int(), 255)

  // Outside rect at (58, 4) -> clear color (10, 20, 30)
  let bg = (4 * 64 + 58) * 4
  assert_true(rgba[bg].to_int() < 25)
  assert_true(rgba[bg + 2].to_int() > rgba[bg].to_int())

  // At least one bright pixel in glyph band y=24..44
  let mut lit = 0
  for y in 24..<44 {
    for x in 4..<24 {
      let at = (y * 64 + x) * 4
      if rgba[at].to_int() > 128 && rgba[at + 1].to_int() > 128 {
        lit = lit + 1
      }
    }
  }
  assert_true(lit > 0)
  vk.close()
}
