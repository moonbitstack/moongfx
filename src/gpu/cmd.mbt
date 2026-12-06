// GPU colored vertex, draw command, pipeline descriptor, and batch encoder.

///|
/// 2D colored/textured vertex `(x, y, u, v, r, g, b, a)` for GPU upload.
#derive(Eq)
pub(all) struct ColorVertex {
  x : Float
  y : Float
  u : Float
  v : Float
  r : Float
  g : Float
  b : Float
  a : Float
}

///|
/// Pipeline blend/topology descriptor for a draw command.
#derive(Eq)
pub(all) struct PipelineDesc {
  textured : Bool
  blend_alpha : Bool
}

///|
/// Indexed draw command referencing `[first_index, first_index + index_count)`.
#derive(Eq)
pub(all) struct DrawCmd {
  first_index : Int32
  index_count : Int32
  clip : @moongfx.Bounds?
  pipeline : PipelineDesc
}

///|
/// Encoded GPU vertex/index/command buffer ready for `moonwgpu`.
pub struct Encode {
  vertices : Array[ColorVertex]
  indices : Array[Int32]
  cmds : Array[DrawCmd]
}

///|
pub fn Encode::new() -> Encode {
  { vertices: [], indices: [], cmds: [], }
}

///|
/// Append `tris` with solid `color` and optional `clip` into a `DrawCmd`.
pub fn Encode::push_triangles(
  self : Encode,
  tris : Array[@moongfx.Triangle],
  color : @moonrgba.Color,
  clip~ : @moongfx.Bounds? = None,
) -> Unit {
  let first_index = self.indices.length()
  let base_v = self.vertices.length()
  let (r0, g0, b0) = color.to_srgb().components()
  let r = Float::from_double(r0)
  let g = Float::from_double(g0)
  let b = Float::from_double(b0)
  let a = Float::from_double(color.alpha)
  let mut k = 0
  for t in tris {
    self.vertices.push({ x: t.a.x, y: t.a.y, u: 0.0F, v: 0.0F, r, g, b, a, })
    self.vertices.push({ x: t.b.x, y: t.b.y, u: 0.0F, v: 0.0F, r, g, b, a, })
    self.vertices.push({ x: t.c.x, y: t.c.y, u: 0.0F, v: 0.0F, r, g, b, a, })
    self.indices.push(base_v + k)
    self.indices.push(base_v + k + 1)
    self.indices.push(base_v + k + 2)
    k += 3
  }
  self.cmds.push({
    first_index,
    index_count: self.indices.length() - first_index,
    clip,
    pipeline: { textured: false, blend_alpha: true, },
  })
}
