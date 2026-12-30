// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn extract_attr(tag : String, name : String) -> String? {
  let chars = tag.to_array()
  let kchars = name.to_array()
  let n = chars.length()
  let kn = kchars.length()
  if kn == 0 || n < kn + 3 {
    return None
  }
  for i = 0; i <= n - kn - 2; i = i + 1 {
    if i > 0 &&
      chars[i - 1] != ' ' &&
      chars[i - 1] != '\t' &&
      chars[i - 1] != '\n' &&
      chars[i - 1] != '\r' {
      continue
    }
    let mut matched = true
    for j = 0; j < kn; j = j + 1 {
      if chars[i + j] != kchars[j] {
        matched = false
        break
      }
    }
    if !matched {
      continue
    }
    let eq = i + kn
    if eq + 1 >= n || chars[eq] != '=' {
      continue
    }
    let q = chars[eq + 1]
    if q != '"' && q != '\'' {
      continue
    }
    let sb = StringBuilder()
    let mut p = eq + 2
    while p < n && chars[p] != q {
      sb.write_char(chars[p])
      p += 1
    }
    return Some(sb.to_string())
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
  if t.has_prefix("rgb(") {
    let nums = parse_nums(t)
    if nums.length() >= 3 {
      return Some((nums[0] / 255.0F, nums[1] / 255.0F, nums[2] / 255.0F, 1.0F))
    }
  }
  match t {
    "black" => Some((0.0F, 0.0F, 0.0F, 1.0F))
    "white" => Some((1.0F, 1.0F, 1.0F, 1.0F))
    "red" => Some((1.0F, 0.0F, 0.0F, 1.0F))
    "green" => Some((0.0F, 0.5F, 0.0F, 1.0F))
    "blue" => Some((0.0F, 0.0F, 1.0F, 1.0F))
    "yellow" => Some((1.0F, 1.0F, 0.0F, 1.0F))
    "cyan" => Some((0.0F, 1.0F, 1.0F, 1.0F))
    "magenta" => Some((1.0F, 0.0F, 1.0F, 1.0F))
    "gray" | "grey" => Some((0.5F, 0.5F, 0.5F, 1.0F))
    _ => Some((0.0F, 0.0F, 0.0F, 1.0F))
  }
}

///|
fn attr_f32(tag : String, name : String, fallback : Float) -> Float {
  match extract_attr(tag, name) {
    Some(v) => parse_float_slice(v)
    None => fallback
  }
}

///|
fn tag_name(raw : String) -> String {
  let chars = raw.to_array()
  let sb = StringBuilder()
  for c in chars {
    if c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '/' {
      break
    }
    sb.write_char(c)
  }
  sb.to_string()
}

///|
fn parse_transform(tr : String) -> @moonmath.Affine2 {
  let mut xf = @moonmath.Affine2::identity()
  let chars = tr.to_array()
  let n = chars.length()
  let mut i = 0
  while i < n {
    while i < n && (chars[i] == ' ' || chars[i] == ',' || chars[i] == '\t') {
      i += 1
    }
    let name_sb = StringBuilder()
    while i < n && chars[i] != '(' && chars[i] != ' ' {
      name_sb.write_char(chars[i])
      i += 1
    }
    let fn_name = name_sb.to_string()
    while i < n && chars[i] != '(' {
      i += 1
    }
    if i >= n {
      break
    }
    i += 1
    let args_sb = StringBuilder()
    while i < n && chars[i] != ')' {
      args_sb.write_char(chars[i])
      i += 1
    }
    if i < n {
      i += 1
    }
    let nums = parse_nums(args_sb.to_string())
    match fn_name {
      "translate" =>
        if nums.length() >= 1 {
          let ty = if nums.length() >= 2 { nums[1] } else { 0.0F }
          xf = xf *
            @moonmath.Affine2::from_translation(
              @moonmath.Vec2::new(nums[0], ty),
            )
        }
      "scale" =>
        if nums.length() >= 1 {
          let sy = if nums.length() >= 2 { nums[1] } else { nums[0] }
          xf = xf *
            @moonmath.Affine2::from_scale(@moonmath.Vec2::new(nums[0], sy))
        }
      "rotate" =>
        if nums.length() >= 1 {
          let rad = nums[0] * 0.017453292519943295F
          xf = xf * @moonmath.Affine2::from_angle(rad)
        }
      "matrix" =>
        if nums.length() >= 6 {
          let lin = @moonmath.Mat2::from_cols(
            @moonmath.Vec2::new(nums[0], nums[1]),
            @moonmath.Vec2::new(nums[2], nums[3]),
          )
          xf = xf *
            @moonmath.Affine2::new(lin, @moonmath.Vec2::new(nums[4], nums[5]))
        }
      _ => ()
    }
  }
  xf
}
