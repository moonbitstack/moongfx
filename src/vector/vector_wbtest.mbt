// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "parse svg path d attribute" {
  let p = parse_svg_path("M 0 0 L 10 0 V 10 H 0 Z")
  assert_true(p.bounds().width() == 10.0F)
  assert_true(p.bounds().height() == 10.0F)
}

///|
test "lottie keyframe cubic easing" {
  let keys : Array[Keyframe] = [
    {
      frame: 0.0F,
      value: 0.0F,
      out_x: 0.42F,
      out_y: 0.0F,
      in_x: 1.0F,
      in_y: 1.0F,
    },
    {
      frame: 10.0F,
      value: 100.0F,
      out_x: 0.0F,
      out_y: 0.0F,
      in_x: 0.58F,
      in_y: 1.0F,
    },
  ]
  assert_eq(sample_keyframes(keys, 0.0F), 0.0F)
  assert_eq(sample_keyframes(keys, 10.0F), 100.0F)
  let mid = sample_keyframes(keys, 5.0F)
  assert_true(mid > 40.0F && mid < 60.0F)
}

///|
test "parse svg document with viewBox, group transform, and shapes" {
  let doc =
    #|<svg viewBox="0 0 200 100">
    #|  <g transform="translate(10 20)">
    #|    <rect x="0" y="0" width="40" height="30" fill="#ff0000" />
    #|    <circle cx="50" cy="50" r="10" fill="none" stroke="blue" stroke-width="2" />
    #|    <path d="M 0 0 L 20 0 L 20 20 Z" fill="green" />
    #|  </g>
    #|</svg>
  let scene = parse_svg(doc)
  assert_eq(scene.width, 200.0F)
  assert_eq(scene.height, 100.0F)
  assert_eq(scene.shape_count(), 3)
  assert_true(scene.shapes[0].fill is Some(_))
  assert_true(scene.shapes[1].fill is None)
  assert_true(scene.shapes[1].stroke is Some(_))
  assert_eq(scene.shapes[1].stroke_width, 2.0F)
}

///|
test "trim_contour and deterministic lottie player" {
  let pts : Array[@moonmath.Vec2] = [
    @moonmath.Vec2::new(0.0F, 0.0F),
    @moonmath.Vec2::new(100.0F, 0.0F),
  ]
  let sub = trim_contour(pts, 0.25F, 0.75F)
  assert_eq(sub.length(), 2)
  assert_true((sub[0].x - 25.0F).abs() < 1.0e-3F)
  assert_true((sub[1].x - 75.0F).abs() < 1.0e-3F)
  let layer : LottieLayer = {
    tx: [
      {
        frame: 0.0F,
        value: 0.0F,
        out_x: 0.0F,
        out_y: 0.0F,
        in_x: 1.0F,
        in_y: 1.0F,
      },
      {
        frame: 30.0F,
        value: 60.0F,
        out_x: 0.0F,
        out_y: 0.0F,
        in_x: 1.0F,
        in_y: 1.0F,
      },
    ],
    ty: [],
    scale: [],
    opacity: [],
    trim_start: [],
    trim_end: [],
  }
  let p = Player::new(1.0F, 30.0F, [layer])
  p.advance(0.5F)
  let st = p.sample()
  assert_eq(st.length(), 1)
  assert_true((st[0].tx - 30.0F).abs() < 0.5F)
  assert_eq(st[0].scale, 1.0F)
  assert_eq(st[0].trim_end, 1.0F)
}
