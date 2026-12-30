// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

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
/// Reset playback time back to `0.0`.
pub fn Player::reset(self : Player) -> Unit {
  self.time = 0.0F
}

///|
/// Current frame number (`time * fps`).
pub fn Player::frame(self : Player) -> Float {
  self.time * self.fps
}

///|
/// Normalized playback progress in `[0, 1]`.
pub fn Player::progress(self : Player) -> Float {
  if self.duration <= 0.0F {
    0.0F
  } else {
    let p = self.time / self.duration
    if p < 0.0F {
      0.0F
    } else if p > 1.0F {
      1.0F
    } else {
      p
    }
  }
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
/// Evaluate every layer's keyframed state at an explicit timestamp `t` without mutating the player clock.
pub fn Player::sample_at(self : Player, t : Float) -> Array[LayerState] {
  let clamped = if t < 0.0F {
    0.0F
  } else if t > self.duration {
    self.duration
  } else {
    t
  }
  let frame = clamped * self.fps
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

///|
/// Evaluate every layer's keyframed state at the current playback time.
pub fn Player::sample(self : Player) -> Array[LayerState] {
  self.sample_at(self.time)
}

///|
/// Apply the specified layer's current trim range to a polyline contour.
pub fn Player::trim_path(
  self : Player,
  points : Array[@moonmath.Vec2],
  layer_index : Int32,
) -> Array[@moonmath.Vec2] {
  if layer_index < 0 || layer_index >= self.layers.length() {
    return points
  }
  let l = self.layers[layer_index]
  let f = self.frame()
  let start = sample_keyframes(l.trim_start, f)
  let end = if l.trim_end.length() == 0 {
    1.0F
  } else {
    sample_keyframes(l.trim_end, f)
  }
  trim_contour(points, start, end)
}
