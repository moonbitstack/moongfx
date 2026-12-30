// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A scalar Lottie keyframe with normalized cubic-bezier easing handles.
#derive(Debug)
pub(all) struct Keyframe {
  frame : Float
  value : Float
  out_x : Float
  out_y : Float
  in_x : Float
  in_y : Float
}

///|
/// Parsed Lottie animation metadata and keyframed layers.
pub(all) struct LottieAnim {
  width : Float
  height : Float
  fps : Float
  in_point : Float
  out_point : Float
  layers : Array[LottieLayer]
}

///|
/// Build a deterministic `Player` covering `[in_point, out_point]` of the animation.
pub fn LottieAnim::to_player(self : LottieAnim) -> Player {
  let fps = if self.fps > 0.0F { self.fps } else { 30.0F }
  let span = self.out_point - self.in_point
  let dur = if span > 0.0F { span / fps } else { 0.0F }
  Player::new(dur, fps, self.layers)
}

///|
fn eval_cubic(t : Float, p1 : Float, p2 : Float) -> Float {
  let inv = 1.0F - t
  3.0F * inv * inv * t * p1 + 3.0F * inv * t * t * p2 + t * t * t
}

///|
/// Evaluate a cubic bezier easing curve at normalized progress `u` in `[0, 1]`.
pub fn ease_cubic(
  u : Float,
  x1 : Float,
  y1 : Float,
  x2 : Float,
  y2 : Float,
) -> Float {
  if u <= 0.0F {
    return 0.0F
  }
  if u >= 1.0F {
    return 1.0F
  }
  let mut lo = 0.0F
  let mut hi = 1.0F
  for _ in 0..<12 {
    let mid = (lo + hi) * 0.5F
    if eval_cubic(mid, x1, x2) < u {
      lo = mid
    } else {
      hi = mid
    }
  }
  eval_cubic((lo + hi) * 0.5F, y1, y2)
}

///|
/// Sample a sorted array of Lottie keyframes at frame time `t`.
pub fn sample_keyframes(keys : Array[Keyframe], t : Float) -> Float {
  let n = keys.length()
  if n == 0 {
    return 0.0F
  }
  if t <= keys[0].frame || n == 1 {
    return keys[0].value
  }
  if t >= keys[n - 1].frame {
    return keys[n - 1].value
  }
  for i = 1; i < n; i = i + 1 {
    let k1 = keys[i]
    if t <= k1.frame {
      let k0 = keys[i - 1]
      let span = k1.frame - k0.frame
      if span <= 1.0e-6F {
        return k0.value
      }
      let u = (t - k0.frame) / span
      let e = ease_cubic(u, k0.out_x, k0.out_y, k1.in_x, k1.in_y)
      return k0.value + (k1.value - k0.value) * e
    }
  }
  keys[n - 1].value
}

///|
priv enum JVal {
  JNull
  JBool(Bool)
  JNum(Float)
  JStr(String)
  JArr(Array[JVal])
  JObj(Array[(String, JVal)])
}

///|
fn jobj_get(obj : JVal, key : String) -> JVal? {
  match obj {
    JObj(pairs) => {
      for p in pairs {
        if p.0 == key {
          return Some(p.1)
        }
      }
      None
    }
    _ => None
  }
}

///|
fn jnum(v : JVal?, fallback : Float) -> Float {
  match v {
    Some(JNum(x)) => x
    Some(JNull) | None => fallback
    _ => fallback
  }
}

///|
fn jbool(v : JVal?) -> Bool {
  match v {
    Some(JBool(b)) => b
    _ => false
  }
}

///|
fn parse_json_value(chars : Array[Char], pos : Ref[Int32]) -> JVal? {
  let n = chars.length()
  let skip = fn() {
    while pos.val < n &&
          (
            chars[pos.val] == ' ' ||
            chars[pos.val] == '\t' ||
            chars[pos.val] == '\n' ||
            chars[pos.val] == '\r'
          ) {
      pos.val += 1
    }
  }
  skip()
  if pos.val >= n {
    return None
  }
  let c = chars[pos.val]
  if c == '"' {
    pos.val += 1
    let sb = StringBuilder()
    while pos.val < n && chars[pos.val] != '"' {
      if chars[pos.val] == '\\' && pos.val + 1 < n {
        pos.val += 1
        sb.write_char(chars[pos.val])
      } else {
        sb.write_char(chars[pos.val])
      }
      pos.val += 1
    }
    if pos.val < n {
      pos.val += 1
    }
    Some(JStr(sb.to_string()))
  } else if c == '[' {
    pos.val += 1
    let arr : Array[JVal] = []
    skip()
    if pos.val < n && chars[pos.val] == ']' {
      pos.val += 1
      return Some(JArr(arr))
    }
    while pos.val < n {
      match parse_json_value(chars, pos) {
        Some(v) => arr.push(v)
        None => return None
      }
      skip()
      if pos.val < n && chars[pos.val] == ',' {
        pos.val += 1
      } else if pos.val < n && chars[pos.val] == ']' {
        pos.val += 1
        return Some(JArr(arr))
      } else {
        return None
      }
    }
    None
  } else if c == '{' {
    pos.val += 1
    let pairs : Array[(String, JVal)] = []
    skip()
    if pos.val < n && chars[pos.val] == '}' {
      pos.val += 1
      return Some(JObj(pairs))
    }
    while pos.val < n {
      let key = match parse_json_value(chars, pos) {
        Some(JStr(s)) => s
        _ => return None
      }
      skip()
      if pos.val >= n || chars[pos.val] != ':' {
        return None
      }
      pos.val += 1
      match parse_json_value(chars, pos) {
        Some(v) => pairs.push((key, v))
        None => return None
      }
      skip()
      if pos.val < n && chars[pos.val] == ',' {
        pos.val += 1
      } else if pos.val < n && chars[pos.val] == '}' {
        pos.val += 1
        return Some(JObj(pairs))
      } else {
        return None
      }
    }
    None
  } else if c == 't' && pos.val + 3 < n {
    pos.val += 4
    Some(JBool(true))
  } else if c == 'f' && pos.val + 4 < n {
    pos.val += 5
    Some(JBool(false))
  } else if c == 'n' && pos.val + 3 < n {
    pos.val += 4
    Some(JNull)
  } else if is_num_char(c) {
    let sb = StringBuilder()
    while pos.val < n && is_num_char(chars[pos.val]) {
      sb.write_char(chars[pos.val])
      pos.val += 1
    }
    Some(JNum(parse_float_slice(sb.to_string())))
  } else {
    None
  }
}

///|
fn extract_handle(obj : JVal, key : String, idx : Int32, def : Float) -> Float {
  match jobj_get(obj, key) {
    Some(JObj(_) as h) =>
      match jobj_get(h, "x") {
        Some(JNum(v)) => if idx == 0 { v } else { jnum(jobj_get(h, "y"), def) }
        Some(JArr(xs)) =>
          if idx == 0 && xs.length() > 0 {
            jnum(Some(xs[0]), def)
          } else {
            match jobj_get(h, "y") {
              Some(JArr(ys)) =>
                if ys.length() > 0 {
                  jnum(Some(ys[0]), def)
                } else {
                  def
                }
              Some(JNum(y)) => y
              _ => def
            }
          }
        _ => def
      }
    _ => def
  }
}

///|
fn parse_lottie_scalar(
  prop : JVal?,
  comp : Int32,
  scale_div : Float,
) -> Array[Keyframe] {
  let out : Array[Keyframe] = []
  let p = match prop {
    Some(v) => v
    None => return out
  }
  let animated = jnum(jobj_get(p, "a"), 0.0F) != 0.0F
  match jobj_get(p, "k") {
    Some(JNum(v)) =>
      out.push({
        frame: 0.0F,
        value: v / scale_div,
        out_x: 0.0F,
        out_y: 0.0F,
        in_x: 1.0F,
        in_y: 1.0F,
      })
    Some(JArr(items)) =>
      if !animated {
        if comp < items.length() {
          out.push({
            frame: 0.0F,
            value: jnum(Some(items[comp]), 0.0F) / scale_div,
            out_x: 0.0F,
            out_y: 0.0F,
            in_x: 1.0F,
            in_y: 1.0F,
          })
        }
      } else {
        for item in items {
          let frame = jnum(jobj_get(item, "t"), 0.0F)
          let val = match jobj_get(item, "s") {
            Some(JArr(vs)) =>
              if comp < vs.length() {
                jnum(Some(vs[comp]), 0.0F) / scale_div
              } else {
                0.0F
              }
            Some(JNum(v)) => v / scale_div
            _ => 0.0F
          }
          let ox = extract_handle(item, "o", 0, 0.0F)
          let oy = extract_handle(item, "o", 1, 0.0F)
          let ix = extract_handle(item, "i", 0, 1.0F)
          let iy = extract_handle(item, "i", 1, 1.0F)
          out.push({
            frame,
            value: val,
            out_x: ox,
            out_y: oy,
            in_x: ix,
            in_y: iy,
          })
        }
      }
    _ => ()
  }
  out
}

///|
/// Parse a Sans-I/O Lottie JSON animation string into a `LottieAnim`.
pub fn parse_lottie(src : String) -> LottieAnim? {
  let chars = src.to_array()
  let pos : Ref[Int32] = { val: 0, }
  let root = match parse_json_value(chars, pos) {
    Some(JObj(_) as o) => o
    _ => return None
  }
  let width = jnum(jobj_get(root, "w"), 100.0F)
  let height = jnum(jobj_get(root, "h"), 100.0F)
  let fps = jnum(jobj_get(root, "fr"), 30.0F)
  let in_point = jnum(jobj_get(root, "ip"), 0.0F)
  let out_point = jnum(jobj_get(root, "op"), 60.0F)
  let layers : Array[LottieLayer] = []
  match jobj_get(root, "layers") {
    Some(JArr(items)) =>
      for item in items {
        if jbool(jobj_get(item, "hd")) {
          continue
        }
        let ks = jobj_get(item, "ks")
        let (tx, ty, scale, opacity) = match ks {
          Some(k) =>
            (
              parse_lottie_scalar(jobj_get(k, "p"), 0, 1.0F),
              parse_lottie_scalar(jobj_get(k, "p"), 1, 1.0F),
              parse_lottie_scalar(jobj_get(k, "s"), 0, 100.0F),
              parse_lottie_scalar(jobj_get(k, "o"), 0, 100.0F),
            )
          None => ([], [], [], [])
        }
        let mut trim_start : Array[Keyframe] = []
        let mut trim_end : Array[Keyframe] = []
        match jobj_get(item, "shapes") {
          Some(JArr(shs)) =>
            for sh in shs {
              match jobj_get(sh, "ty") {
                Some(JStr("tm")) => {
                  trim_start = parse_lottie_scalar(jobj_get(sh, "s"), 0, 100.0F)
                  trim_end = parse_lottie_scalar(jobj_get(sh, "e"), 0, 100.0F)
                }
                _ => ()
              }
            }
          _ => ()
        }
        layers.push({ tx, ty, scale, opacity, trim_start, trim_end, })
      }
    _ => ()
  }
  Some({ width, height, fps, in_point, out_point, layers, })
}
