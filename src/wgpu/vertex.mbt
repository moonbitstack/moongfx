// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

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
