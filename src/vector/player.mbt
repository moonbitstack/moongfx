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
fn trim_ws(s : String) -> String {
  let chars = s.to_array()
  let mut lo = 0
  let mut hi = chars.length()
  while lo < hi &&
        (
          chars[lo] == ' ' ||
          chars[lo] == '\t' ||
          chars[lo] == '\n' ||
          chars[lo] == '\r'
        ) {
    lo += 1
  }
  while hi > lo &&
        (
          chars[hi - 1] == ' ' ||
          chars[hi - 1] == '\t' ||
          chars[hi - 1] == '\n' ||
          chars[hi - 1] == '\r'
        ) {
    hi -= 1
  }
  let sb = StringBuilder()
  for i = lo; i < hi; i = i + 1 {
    sb.write_char(chars[i])
  }
  sb.to_string()
}

///|
fn extract_attr(tag : String, name : String) -> String? {
  let key = name + "=\""
  let chars = tag.to_array()
  let kchars = key.to_array()
  let n = chars.length()
  let kn = kchars.length()
  if kn == 0 || n < kn {
    return None
  }
  for i = 0; i <= n - kn; i = i + 1 {
    let mut matched = true
    for j = 0; j < kn; j = j + 1 {
      if chars[i + j] != kchars[j] {
        matched = false
        break
      }
    }
    if matched && (i == 0 || chars[i - 1] == ' ' || chars[i - 1] == '\t') {
      let sb = StringBuilder()
      let mut p = i + kn
      while p < n && chars[p] != '"' {
        sb.write_char(chars[p])
        p += 1
      }
      return Some(sb.to_string())
    }
  }
  None
}

///|
fn hex_digit(c : Char) -> Int32 {
  if c >= '0' && c <= '9' {
    c.to_int() - 48
  } else if c >= 'a' && c <= 'f' {
    c.to_int() - 87
  } else if c >= 'A' && c <= 'F' {
    c.to_int() - 55
  } else {
    0
  }
}

///|
fn parse_svg_color(s : String) -> (Float, Float, Float, Float)? {
  let t = trim_ws(s)
  if t == "none" || t == "" {
    return None
  }
  let chars = t.to_array()
  if chars[0] == '#' {
    if chars.length() == 7 {
      let r = Float::from_int(hex_digit(chars[1]) * 16 + hex_digit(chars[2])) /
        255.0F
      let g = Float::from_int(hex_digit(chars[3]) * 16 + hex_digit(chars[4])) /
        255.0F
      let b = Float::from_int(hex_digit(chars[5]) * 16 + hex_digit(chars[6])) /
        255.0F
      return Some((r, g, b, 1.0F))
    } else if chars.length() == 4 {
      let r = Float::from_int(hex_digit(chars[1]) * 17) / 255.0F
      let g = Float::from_int(hex_digit(chars[2]) * 17) / 255.0F
      let b = Float::from_int(hex_digit(chars[3]) * 17) / 255.0F
      return Some((r, g, b, 1.0F))
    }
  }
  match t {
    "black" => Some((0.0F, 0.0F, 0.0F, 1.0F))
    "white" => Some((1.0F, 1.0F, 1.0F, 1.0F))
    "red" => Some((1.0F, 0.0F, 0.0F, 1.0F))
    "green" => Some((0.0F, 0.5F, 0.0F, 1.0F))
    "blue" => Some((0.0F, 0.0F, 1.0F, 1.0F))
    _ => Some((0.0F, 0.0F, 0.0F, 1.0F))
  }
}

///|
fn parse_nums(s : String) -> Array[Float] {
  let chars = s.to_array()
  let n = chars.length()
  let out : Array[Float] = []
  let mut i = 0
  while i < n {
    while i < n && !is_num_char(chars[i]) {
      i += 1
    }
    if i >= n {
      break
    }
    let sb = StringBuilder()
    while i < n && is_num_char(chars[i]) {
      sb.write_char(chars[i])
      i += 1
    }
    out.push(parse_float_slice(sb.to_string()))
  }
  out
}

///|
fn attr_f32(tag : String, name : String, fallback : Float) -> Float {
  match extract_attr(tag, name) {
    Some(v) => parse_float_slice(v)
    None => fallback
  }
}

///|
/// Parse a static SVG document subset (`<svg>`, `<g>`, `<path>`, `<rect>`,
/// `<circle>`, `<line>`) without filesystem I/O.
pub fn parse_svg(src : String) -> SvgScene {
  let chars = src.to_array()
  let n = chars.length()
  let shapes : Array[SvgShape] = []
  let stack : Array[@moonmath.Affine2] = [@moonmath.Affine2::identity()]
  let mut width = 100.0F
  let mut height = 100.0F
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
    if raw.has_prefix("/g") {
      if stack.length() > 1 {
        ignore(stack.pop())
      }
      continue
    }
    let top = stack[stack.length() - 1]
    if raw.has_prefix("svg") {
      match extract_attr(raw, "viewBox") {
        Some(vb) => {
          let nums = parse_nums(vb)
          if nums.length() == 4 {
            width = nums[2]
            height = nums[3]
          }
        }
        None => ()
      }
      match extract_attr(raw, "width") {
        Some(w) => width = parse_float_slice(w)
        None => ()
      }
      match extract_attr(raw, "height") {
        Some(h) => height = parse_float_slice(h)
        None => ()
      }
    } else if raw.has_prefix("g") {
      let mut xf = top
      match extract_attr(raw, "transform") {
        Some(tr) =>
          if tr.has_prefix("translate(") {
            let nums = parse_nums(tr)
            if nums.length() >= 2 {
              xf = xf *
                @moonmath.Affine2::from_translation(
                  @moonmath.Vec2::new(nums[0], nums[1]),
                )
            }
          }
        None => ()
      }
      if !raw.has_suffix("/") {
        stack.push(xf)
      }
    } else {
      let mut built : @moongfx.Path? = None
      if raw.has_prefix("path") {
        match extract_attr(raw, "d") {
          Some(d) => built = Some(parse_svg_path(d))
          None => ()
        }
      } else if raw.has_prefix("rect") {
        let x = attr_f32(raw, "x", 0.0F)
        let y = attr_f32(raw, "y", 0.0F)
        let w = attr_f32(raw, "width", 0.0F)
        let h = attr_f32(raw, "height", 0.0F)
        built = Some(
          @moongfx.Path::builder()
          .rect({ min_x: x, min_y: y, max_x: x + w, max_y: y + h, })
          .build(),
        )
      } else if raw.has_prefix("circle") {
        let cx = attr_f32(raw, "cx", 0.0F)
        let cy = attr_f32(raw, "cy", 0.0F)
        let r = attr_f32(raw, "r", 0.0F)
        built = Some(
          @moongfx.Path::builder()
          .circle(@moonmath.Vec2::new(cx, cy), r)
          .build(),
        )
      } else if raw.has_prefix("line") {
        let x1 = attr_f32(raw, "x1", 0.0F)
        let y1 = attr_f32(raw, "y1", 0.0F)
        let x2 = attr_f32(raw, "x2", 0.0F)
        let y2 = attr_f32(raw, "y2", 0.0F)
        built = Some(
          @moongfx.Path::builder()
          .move_to(@moonmath.Vec2::new(x1, y1))
          .line_to(@moonmath.Vec2::new(x2, y2))
          .build(),
        )
      }
      match built {
        Some(path) => {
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
            transform: top,
          })
        }
        None => ()
      }
    }
  }
  { width, height, shapes, }
}

///|
/// Slice a polyline contour to the normalized arc-length range `[start, end]`.
pub fn trim_contour(
  points : Array[@moonmath.Vec2],
  start : Float,
  end : Float,
) -> Array[@moonmath.Vec2] {
  let n = points.length()
  if n < 2 {
    return []
  }
  let s = if start < 0.0F { 0.0F } else if start > 1.0F { 1.0F } else { start }
  let e = if end < 0.0F { 0.0F } else if end > 1.0F { 1.0F } else { end }
  if e <= s {
    return []
  }
  let mut total = 0.0F
  let lens : Array[Float] = []
  for i = 0; i < n - 1; i = i + 1 {
    let l = points[i].distance(points[i + 1])
    lens.push(l)
    total += l
  }
  if total <= 1.0e-6F {
    return []
  }
  let d0 = s * total
  let d1 = e * total
  let out : Array[@moonmath.Vec2] = []
  let mut acc = 0.0F
  for i = 0; i < n - 1; i = i + 1 {
    let seg = lens[i]
    let next = acc + seg
    if next > d0 && acc < d1 && seg > 1.0e-6F {
      let a = if d0 > acc { d0 } else { acc }
      let b = if d1 < next { d1 } else { next }
      let ta = (a - acc) / seg
      let tb = (b - acc) / seg
      let p0 = points[i].lerp(points[i + 1], ta)
      let p1 = points[i].lerp(points[i + 1], tb)
      if out.length() == 0 {
        out.push(p0)
      }
      out.push(p1)
    }
    acc = next
  }
  out
}

///|
/// A keyframed Lottie vector layer evaluated deterministically at frame `t`.
pub(all) struct LottieLayer {
  tx : Array[Keyframe]
  ty : Array[Keyframe]
  scale : Array[Keyframe]
  opacity : Array[Keyframe]
  trim_start : Array[Keyframe]
  trim_end : Array[Keyframe]
}

///|
/// Sampled layer transform and trim state at a specific frame timestamp.
#derive(Debug)
pub(all) struct LayerState {
  tx : Float
  ty : Float
  scale : Float
  opacity : Float
  trim_start : Float
  trim_end : Float
}

///|
/// Deterministic animation player driven exclusively by explicit time `t`.
pub struct Player {
  duration : Float
  fps : Float
  mut time : Float
  layers : Array[LottieLayer]
}

///|
/// Create a deterministic `Player` starting at time `0.0`.
pub fn Player::new(
  duration : Float,
  fps : Float,
  layers : Array[LottieLayer],
) -> Player {
  { duration, fps, time: 0.0F, layers, }
}

///|
/// Advance the playback clock by `dt`, clamping at `duration`.
pub fn Player::advance(self : Player, dt : Float) -> Unit {
  if dt <= 0.0F {
    return
  }
  let next = self.time + dt
  self.time = if next > self.duration { self.duration } else { next }
}

///|
/// Seek directly to an explicit timestamp `t` in `[0, duration]`.
pub fn Player::seek(self : Player, t : Float) -> Unit {
  self.time = if t < 0.0F {
    0.0F
  } else if t > self.duration {
    self.duration
  } else {
    t
  }
}

///|
/// Evaluate every layer's keyframed state at the current playback time.
pub fn Player::sample(self : Player) -> Array[LayerState] {
  let frame = self.time * self.fps
  let out : Array[LayerState] = []
  for l in self.layers {
    out.push({
      tx: sample_keyframes(l.tx, frame),
      ty: sample_keyframes(l.ty, frame),
      scale: if l.scale.length() == 0 {
        1.0F
      } else {
        sample_keyframes(l.scale, frame)
      },
      opacity: if l.opacity.length() == 0 {
        1.0F
      } else {
        sample_keyframes(l.opacity, frame)
      },
      trim_start: sample_keyframes(l.trim_start, frame),
      trim_end: if l.trim_end.length() == 0 {
        1.0F
      } else {
        sample_keyframes(l.trim_end, frame)
      },
    })
  }
  out
}
