// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn is_num_char(c : Char) -> Bool {
  (c >= '0' && c <= '9') ||
  c == '.' ||
  c == '-' ||
  c == '+' ||
  c == 'e' ||
  c == 'E'
}

///|
fn parse_float_slice(s : String) -> Float {
  let chars = s.to_array()
  let n = chars.length()
  if n == 0 {
    return 0.0F
  }
  let mut i = 0
  let mut neg = false
  if chars[i] == '-' {
    neg = true
    i += 1
  } else if chars[i] == '+' {
    i += 1
  }
  let mut val = 0.0
  while i < n && chars[i] >= '0' && chars[i] <= '9' {
    val = val * 10.0 + (chars[i].to_int() - 48).to_double()
    i += 1
  }
  if i < n && chars[i] == '.' {
    i += 1
    let mut scale = 0.1
    while i < n && chars[i] >= '0' && chars[i] <= '9' {
      val += (chars[i].to_int() - 48).to_double() * scale
      scale *= 0.1
      i += 1
    }
  }
  if i < n && (chars[i] == 'e' || chars[i] == 'E') {
    i += 1
    let mut eneg = false
    if i < n && chars[i] == '-' {
      eneg = true
      i += 1
    } else if i < n && chars[i] == '+' {
      i += 1
    }
    let mut exp = 0
    while i < n && chars[i] >= '0' && chars[i] <= '9' {
      exp = exp * 10 + (chars[i].to_int() - 48)
      i += 1
    }
    let mut pow = 1.0
    for _ in 0..<exp {
      pow *= 10.0
    }
    val = if eneg { val / pow } else { val * pow }
  }
  Float::from_double(if neg { -val } else { val })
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
/// Parse an SVG path `d` attribute string into a `@moongfx.Path`.
/// Supports `M/m`, `L/l`, `H/h`, `V/v`, `Q/q`, `T/t`, `C/c`, `S/s`, `A/a`, and `Z/z`.
pub fn parse_svg_path(d : String) -> @moongfx.Path {
  let chars = d.to_array()
  let n = chars.length()
  let b = @moongfx.Path::builder()
  let mut i = 0
  let mut cmd = ' '
  let mut prev = ' '
  let mut cx = 0.0F
  let mut cy = 0.0F
  let mut sx = 0.0F
  let mut sy = 0.0F
  let mut lcx = 0.0F
  let mut lcy = 0.0F
  let skip_ws = fn() {
    while i < n &&
          (
            chars[i] == ' ' ||
            chars[i] == ',' ||
            chars[i] == '\t' ||
            chars[i] == '\n' ||
            chars[i] == '\r'
          ) {
      i += 1
    }
  }
  let read_num = fn() -> Float? {
    skip_ws()
    if i >= n || !is_num_char(chars[i]) {
      return None
    }
    let sb = StringBuilder()
    let mut seen_dot = false
    let mut seen_exp = false
    let start = i
    while i < n {
      let ch = chars[i]
      if ch >= '0' && ch <= '9' {
        sb.write_char(ch)
        i += 1
      } else if ch == '.' && !seen_dot && !seen_exp {
        seen_dot = true
        sb.write_char(ch)
        i += 1
      } else if (ch == '-' || ch == '+') &&
        (i == start || chars[i - 1] == 'e' || chars[i - 1] == 'E') {
        sb.write_char(ch)
        i += 1
      } else if (ch == 'e' || ch == 'E') && !seen_exp {
        seen_exp = true
        sb.write_char(ch)
        i += 1
      } else {
        break
      }
    }
    Some(parse_float_slice(sb.to_string()))
  }
  while i < n {
    skip_ws()
    if i >= n {
      break
    }
    let ch = chars[i]
    if (ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') {
      cmd = ch
      i += 1
    }
    match cmd {
      'M' | 'm' =>
        match (read_num(), read_num()) {
          (Some(x), Some(y)) => {
            let nx = if cmd == 'm' { cx + x } else { x }
            let ny = if cmd == 'm' { cy + y } else { y }
            ignore(b.move_to(@moonmath.Vec2::new(nx, ny)))
            cx = nx
            cy = ny
            sx = nx
            sy = ny
            prev = cmd
            cmd = if cmd == 'm' { 'l' } else { 'L' }
          }
          _ => break
        }
      'L' | 'l' =>
        match (read_num(), read_num()) {
          (Some(x), Some(y)) => {
            let nx = if cmd == 'l' { cx + x } else { x }
            let ny = if cmd == 'l' { cy + y } else { y }
            ignore(b.line_to(@moonmath.Vec2::new(nx, ny)))
            cx = nx
            cy = ny
            prev = cmd
          }
          _ => break
        }
      'H' | 'h' =>
        match read_num() {
          Some(x) => {
            let nx = if cmd == 'h' { cx + x } else { x }
            ignore(b.line_to(@moonmath.Vec2::new(nx, cy)))
            cx = nx
            prev = cmd
          }
          None => break
        }
      'V' | 'v' =>
        match read_num() {
          Some(y) => {
            let ny = if cmd == 'v' { cy + y } else { y }
            ignore(b.line_to(@moonmath.Vec2::new(cx, ny)))
            cy = ny
            prev = cmd
          }
          None => break
        }
      'Q' | 'q' =>
        match (read_num(), read_num(), read_num(), read_num()) {
          (Some(x1), Some(y1), Some(x), Some(y)) => {
            let rel = cmd == 'q'
            let c1x = if rel { cx + x1 } else { x1 }
            let c1y = if rel { cy + y1 } else { y1 }
            let nx = if rel { cx + x } else { x }
            let ny = if rel { cy + y } else { y }
            ignore(
              b.quad_to(
                @moonmath.Vec2::new(c1x, c1y),
                @moonmath.Vec2::new(nx, ny),
              ),
            )
            lcx = c1x
            lcy = c1y
            cx = nx
            cy = ny
            prev = cmd
          }
          _ => break
        }
      'T' | 't' =>
        match (read_num(), read_num()) {
          (Some(x), Some(y)) => {
            let rel = cmd == 't'
            let (c1x, c1y) = if prev == 'Q' ||
              prev == 'q' ||
              prev == 'T' ||
              prev == 't' {
              (2.0F * cx - lcx, 2.0F * cy - lcy)
            } else {
              (cx, cy)
            }
            let nx = if rel { cx + x } else { x }
            let ny = if rel { cy + y } else { y }
            ignore(
              b.quad_to(
                @moonmath.Vec2::new(c1x, c1y),
                @moonmath.Vec2::new(nx, ny),
              ),
            )
            lcx = c1x
            lcy = c1y
            cx = nx
            cy = ny
            prev = cmd
          }
          _ => break
        }
      'C' | 'c' =>
        match
          (
            read_num(),
            read_num(),
            read_num(),
            read_num(),
            read_num(),
            read_num(),
          ) {
          (Some(x1), Some(y1), Some(x2), Some(y2), Some(x), Some(y)) => {
            let rel = cmd == 'c'
            let c1x = if rel { cx + x1 } else { x1 }
            let c1y = if rel { cy + y1 } else { y1 }
            let c2x = if rel { cx + x2 } else { x2 }
            let c2y = if rel { cy + y2 } else { y2 }
            let nx = if rel { cx + x } else { x }
            let ny = if rel { cy + y } else { y }
            ignore(
              b.cubic_to(
                @moonmath.Vec2::new(c1x, c1y),
                @moonmath.Vec2::new(c2x, c2y),
                @moonmath.Vec2::new(nx, ny),
              ),
            )
            lcx = c2x
            lcy = c2y
            cx = nx
            cy = ny
            prev = cmd
          }
          _ => break
        }
      'S' | 's' =>
        match (read_num(), read_num(), read_num(), read_num()) {
          (Some(x2), Some(y2), Some(x), Some(y)) => {
            let rel = cmd == 's'
            let (c1x, c1y) = if prev == 'C' ||
              prev == 'c' ||
              prev == 'S' ||
              prev == 's' {
              (2.0F * cx - lcx, 2.0F * cy - lcy)
            } else {
              (cx, cy)
            }
            let c2x = if rel { cx + x2 } else { x2 }
            let c2y = if rel { cy + y2 } else { y2 }
            let nx = if rel { cx + x } else { x }
            let ny = if rel { cy + y } else { y }
            ignore(
              b.cubic_to(
                @moonmath.Vec2::new(c1x, c1y),
                @moonmath.Vec2::new(c2x, c2y),
                @moonmath.Vec2::new(nx, ny),
              ),
            )
            lcx = c2x
            lcy = c2y
            cx = nx
            cy = ny
            prev = cmd
          }
          _ => break
        }
      'A' | 'a' =>
        match
          (
            read_num(),
            read_num(),
            read_num(),
            read_num(),
            read_num(),
            read_num(),
            read_num(),
          ) {
          (
            Some(rx),
            Some(ry),
            Some(rot),
            Some(large),
            Some(sweep),
            Some(x),
            Some(y),
          ) => {
            let rel = cmd == 'a'
            let nx = if rel { cx + x } else { x }
            let ny = if rel { cy + y } else { y }
            let rad = rot * 0.017453292519943295F
            ignore(
              b.arc_to(
                rx,
                ry,
                rad,
                large != 0.0F,
                sweep != 0.0F,
                @moonmath.Vec2::new(nx, ny),
              ),
            )
            cx = nx
            cy = ny
            prev = cmd
          }
          _ => break
        }
      'Z' | 'z' => {
        ignore(b.close())
        cx = sx
        cy = sy
        prev = cmd
      }
      _ => i += 1
    }
  }
  b.build()
}
