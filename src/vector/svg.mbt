// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A single parsed SVG vector shape with optional fill and stroke styling.
pub(all) struct SvgShape {
  path : @moongfx.Path
  fill : (Float, Float, Float, Float)?
  stroke : (Float, Float, Float, Float)?
  stroke_width : Float
  opacity : Float
  transform : @moonmath.Affine2
}

///|
/// A parsed static SVG scene containing its viewport dimensions and shapes.
pub(all) struct SvgScene {
  width : Float
  height : Float
  shapes : Array[SvgShape]
}

///|
/// Number of shapes inside the SVG scene.
pub fn SvgScene::shape_count(self : SvgScene) -> Int32 {
  self.shapes.length()
}

///|
/// Combined bounding box of all shapes in the scene, if non-empty.
pub fn SvgScene::bounds(self : SvgScene) -> @moongfx.Bounds? {
  let n = self.shapes.length()
  if n == 0 {
    return None
  }
  let b0 = self.shapes[0].path.bounds()
  let mut min_x = b0.min_x
  let mut min_y = b0.min_y
  let mut max_x = b0.max_x
  let mut max_y = b0.max_y
  for i = 1; i < n; i = i + 1 {
    let b = self.shapes[i].path.bounds()
    if b.min_x < min_x {
      min_x = b.min_x
    }
    if b.min_y < min_y {
      min_y = b.min_y
    }
    if b.max_x > max_x {
      max_x = b.max_x
    }
    if b.max_y > max_y {
      max_y = b.max_y
    }
  }
  Some({ min_x, min_y, max_x, max_y, })
}

///|
/// Gradient stop definition parsed from `<stop>` inside `<defs>`.
pub(all) struct SvgStop {
  offset : Float
  color : (Float, Float, Float, Float)
}

///|
/// Linear or radial gradient definition parsed from SVG `<defs>`.
pub(all) struct SvgGradient {
  id : String
  radial : Bool
  stops : Array[SvgStop]
}

///|
/// Clip path definition parsed from `<clipPath>`.
pub(all) struct SvgClip {
  id : String
  paths : Array[@moongfx.Path]
}

///|
/// Text element parsed from `<text>`.
pub(all) struct SvgText {
  x : Float
  y : Float
  text : String
  fill : (Float, Float, Float, Float)?
  font_size : Float
  transform : @moonmath.Affine2
}

///|
/// Full SVG 2.0 static document containing shapes, gradients, clip paths, and text.
pub(all) struct SvgDoc {
  width : Float
  height : Float
  shapes : Array[SvgShape]
  gradients : Array[SvgGradient]
  clips : Array[SvgClip]
  texts : Array[SvgText]
}

///|
/// Project an `SvgDoc` down to its geometry-only `SvgScene`.
pub fn SvgDoc::to_scene(self : SvgDoc) -> SvgScene {
  { width: self.width, height: self.height, shapes: self.shapes, }
}

///|
fn build_shape_path(name : String, raw : String) -> @moongfx.Path? {
  match name {
    "path" => extract_attr(raw, "d").map(parse_svg_path)
    "rect" => {
      let x = attr_f32(raw, "x", 0.0F)
      let y = attr_f32(raw, "y", 0.0F)
      let w = attr_f32(raw, "width", 0.0F)
      let h = attr_f32(raw, "height", 0.0F)
      let rx = attr_f32(raw, "rx", 0.0F)
      let bounds : @moongfx.Bounds = {
        min_x: x,
        min_y: y,
        max_x: x + w,
        max_y: y + h,
      }
      if rx > 0.0F {
        Some(
          @moongfx.Path::builder()
          .rounded_rect(bounds, @moongfx.Corners::same(rx))
          .build(),
        )
      } else {
        Some(@moongfx.Path::builder().rect(bounds).build())
      }
    }
    "circle" => {
      let cx = attr_f32(raw, "cx", 0.0F)
      let cy = attr_f32(raw, "cy", 0.0F)
      let r = attr_f32(raw, "r", 0.0F)
      Some(
        @moongfx.Path::builder().circle(@moonmath.Vec2::new(cx, cy), r).build(),
      )
    }
    "ellipse" => {
      let cx = attr_f32(raw, "cx", 0.0F)
      let cy = attr_f32(raw, "cy", 0.0F)
      let rx = attr_f32(raw, "rx", 0.0F)
      let ry = attr_f32(raw, "ry", 0.0F)
      Some(
        @moongfx.Path::builder()
        .ellipse(@moonmath.Vec2::new(cx, cy), rx, ry)
        .build(),
      )
    }
    "line" => {
      let x1 = attr_f32(raw, "x1", 0.0F)
      let y1 = attr_f32(raw, "y1", 0.0F)
      let x2 = attr_f32(raw, "x2", 0.0F)
      let y2 = attr_f32(raw, "y2", 0.0F)
      Some(
        @moongfx.Path::builder()
        .move_to(@moonmath.Vec2::new(x1, y1))
        .line_to(@moonmath.Vec2::new(x2, y2))
        .build(),
      )
    }
    "polyline" | "polygon" =>
      match extract_attr(raw, "points") {
        Some(ps) => {
          let nums = parse_nums(ps)
          let pts : Array[@moonmath.Vec2] = []
          let mut j = 0
          while j + 1 < nums.length() {
            pts.push(@moonmath.Vec2::new(nums[j], nums[j + 1]))
            j += 2
          }
          if pts.length() >= 2 {
            Some(
              @moongfx.Path::builder()
              .polyline(pts, closed=name == "polygon")
              .build(),
            )
          } else {
            None
          }
        }
        None => None
      }
    _ => None
  }
}

///|
/// Parse a static SVG 2.0 document including shapes, `<g>` transforms,
/// `<linearGradient>`/`<radialGradient>`, `<clipPath>`, and `<text>`.
pub fn parse_svg_doc(src : String) -> SvgDoc {
  let chars = src.to_array()
  let n = chars.length()
  let shapes : Array[SvgShape] = []
  let gradients : Array[SvgGradient] = []
  let clips : Array[SvgClip] = []
  let texts : Array[SvgText] = []
  let stack : Array[@moonmath.Affine2] = [@moonmath.Affine2::identity()]
  let mut width = 100.0F
  let mut height = 100.0F
  let mut in_clip : SvgClip? = None
  let mut in_grad : SvgGradient? = None
  let mut i = 0
  while i < n {
    while i < n && chars[i] != '<' {
      i += 1
    }
    if i >= n {
      break
    }
    let sb = StringBuilder()
    i += 1
    while i < n && chars[i] != '>' {
      sb.write_char(chars[i])
      i += 1
    }
    if i < n {
      i += 1
    }
    let raw = trim_ws(sb.to_string())
    if raw == "" || raw.has_prefix("?") || raw.has_prefix("!") {
      continue
    }
    if raw.has_prefix("/") {
      let closing = tag_name(raw[1:].to_owned())
      if closing == "g" && stack.length() > 1 {
        ignore(stack.pop())
      } else if closing == "clipPath" {
        if in_clip is Some(c) {
          clips.push(c)
          in_clip = None
        }
      } else if closing == "linearGradient" || closing == "radialGradient" {
        if in_grad is Some(g) {
          gradients.push(g)
          in_grad = None
        }
      }
      continue
    }
    let name = tag_name(raw)
    let top = stack[stack.length() - 1]
    match name {
      "svg" => {
        if extract_attr(raw, "viewBox") is Some(vb) {
          let nums = parse_nums(vb)
          if nums.length() == 4 {
            width = nums[2]
            height = nums[3]
          }
        }
        if extract_attr(raw, "width") is Some(w) {
          width = parse_float_slice(w)
        }
        if extract_attr(raw, "height") is Some(h) {
          height = parse_float_slice(h)
        }
      }
      "g" => {
        let xf = match extract_attr(raw, "transform") {
          Some(tr) => top * parse_transform(tr)
          None => top
        }
        if !raw.has_suffix("/") {
          stack.push(xf)
        }
      }
      "linearGradient" | "radialGradient" => {
        let id = extract_attr(raw, "id").unwrap_or("")
        let g : SvgGradient = {
          id,
          radial: name == "radialGradient",
          stops: [],
        }
        if raw.has_suffix("/") {
          gradients.push(g)
        } else {
          in_grad = Some(g)
        }
      }
      "stop" =>
        if in_grad is Some(g) {
          let offset = attr_f32(raw, "offset", 0.0F)
          let color = match extract_attr(raw, "stop-color") {
            Some(v) => parse_svg_color(v).unwrap_or((0.0F, 0.0F, 0.0F, 1.0F))
            None => (0.0F, 0.0F, 0.0F, 1.0F)
          }
          g.stops.push({ offset, color, })
        }
      "clipPath" => {
        let id = extract_attr(raw, "id").unwrap_or("")
        if !raw.has_suffix("/") {
          in_clip = Some({ id, paths: [], })
        }
      }
      "text" => {
        let x = attr_f32(raw, "x", 0.0F)
        let y = attr_f32(raw, "y", 0.0F)
        let font_size = attr_f32(raw, "font-size", 16.0F)
        let fill = match extract_attr(raw, "fill") {
          Some(v) => parse_svg_color(v)
          None => Some((0.0F, 0.0F, 0.0F, 1.0F))
        }
        let xf = match extract_attr(raw, "transform") {
          Some(tr) => top * parse_transform(tr)
          None => top
        }
        let txt = StringBuilder()
        while i < n && chars[i] != '<' {
          txt.write_char(chars[i])
          i += 1
        }
        texts.push({
          x,
          y,
          text: trim_ws(txt.to_string()),
          fill,
          font_size,
          transform: xf,
        })
      }
      _ =>
        if build_shape_path(name, raw) is Some(path) {
          match in_clip {
            Some(c) => c.paths.push(path)
            None => {
              let xf = match extract_attr(raw, "transform") {
                Some(tr) => top * parse_transform(tr)
                None => top
              }
              let fill = match extract_attr(raw, "fill") {
                Some(v) => parse_svg_color(v)
                None => Some((0.0F, 0.0F, 0.0F, 1.0F))
              }
              let stroke = match extract_attr(raw, "stroke") {
                Some(v) => parse_svg_color(v)
                None => None
              }
              let stroke_width = attr_f32(raw, "stroke-width", 1.0F)
              let opacity = attr_f32(raw, "opacity", 1.0F)
              shapes.push({
                path,
                fill,
                stroke,
                stroke_width,
                opacity,
                transform: xf,
              })
            }
          }
        }
    }
  }
  { width, height, shapes, gradients, clips, texts, }
}

///|
/// Parse a static SVG document subset without filesystem I/O.
pub fn parse_svg(src : String) -> SvgScene {
  parse_svg_doc(src).to_scene()
}
