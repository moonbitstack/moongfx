// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "parse svg path d attribute with curves and arc" {
  let p = parse_svg_path("M 0 0 L 10 0 V 10 H 0 Z")
  assert_true(p.bounds().width() == 10.0F)
  assert_true(p.bounds().height() == 10.0F)
  let s = parse_svg_path("M 0 0 C 0 10 10 10 10 0 S 20 -10 20 0")
  assert_true(s.bounds().width() > 19.0F)
  let t = parse_svg_path("M 0 0 Q 5 10 10 0 T 20 0")
  assert_true(t.bounds().width() > 19.0F)
  let a = parse_svg_path("M 0 0 A 10 10 0 0 1 20 0")
  assert_true(a.bounds().width() > 19.0F)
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
test "parse svg document with defs, gradients, clipPath, text, and shapes" {
  let doc =
    #|<svg viewBox="0 0 200 100">
    #|  <defs>
    #|    <linearGradient id="g1">
    #|      <stop offset="0" stop-color="#ff0000" />
    #|      <stop offset="1" stop-color="#0000ff" />
    #|    </linearGradient>
    #|    <clipPath id="c1">
    #|      <rect x="0" y="0" width="50" height="50" />
    #|    </clipPath>
    #|  </defs>
    #|  <g transform="translate(10 20) scale(2)">
    #|    <rect x="0" y="0" width="40" height="30" rx="4" fill="#ff0000" />
    #|    <circle cx="50" cy="50" r="10" fill="none" stroke="blue" stroke-width="2" />
    #|    <ellipse cx="20" cy="20" rx="10" ry="5" fill="rgb(10, 20, 30)" />
    #|    <polygon points="0,0 10,0 5,10" fill="green" />
    #|    <path d="M 0 0 L 20 0 L 20 20 Z" fill="green" />
    #|  </g>
    #|  <text x="5" y="15" font-size="12" fill="black">Hi</text>
    #|</svg>
  let parsed = parse_svg_doc(doc)
  assert_eq(parsed.width, 200.0F)
  assert_eq(parsed.height, 100.0F)
  assert_eq(parsed.gradients.length(), 1)
  assert_eq(parsed.gradients[0].stops.length(), 2)
  assert_eq(parsed.clips.length(), 1)
  assert_eq(parsed.clips[0].paths.length(), 1)
  assert_eq(parsed.texts.length(), 1)
  assert_eq(parsed.texts[0].text, "Hi")
  let scene = parsed.to_scene()
  assert_eq(scene.shape_count(), 5)
  assert_true(scene.bounds() is Some(_))
  assert_true(scene.shapes[0].fill is Some(_))
  assert_true(scene.shapes[1].fill is None)
  assert_true(scene.shapes[1].stroke is Some(_))
  assert_eq(scene.shapes[1].stroke_width, 2.0F)
}

///|
test "parse_lottie json and deterministic player" {
  let json =
    #|{"w":120,"h":80,"fr":30,"ip":0,"op":60,"layers":[{"ks":{"p":{"a":1,"k":[{"t":0,"s":[0,0],"o":{"x":0,"y":0},"i":{"x":1,"y":1}},{"t":30,"s":[90,60],"o":{"x":0,"y":0},"i":{"x":1,"y":1}}]},"s":{"a":0,"k":[100,100]},"o":{"a":0,"k":50}},"shapes":[{"ty":"tm","s":{"a":0,"k":25},"e":{"a":0,"k":75}}]}]}
  let anim = match parse_lottie(json) {
    Some(a) => a
    None => fail("lottie json parse failed")
  }
  assert_eq(anim.width, 120.0F)
  assert_eq(anim.fps, 30.0F)
  let p = anim.to_player()
  p.advance(0.5F)
  assert_true((p.frame() - 15.0F).abs() < 1.0e-3F)
  assert_true((p.progress() - 0.25F).abs() < 1.0e-3F)
  let st = p.sample()
  assert_eq(st.length(), 1)
  assert_true((st[0].tx - 45.0F).abs() < 1.0F)
  assert_true((st[0].opacity - 0.5F).abs() < 1.0e-3F)
  let trimmed = p.trim_path(
    [@moonmath.Vec2::new(0.0F, 0.0F), @moonmath.Vec2::new(100.0F, 0.0F)],
    0,
  )
  assert_eq(trimmed.length(), 2)
  assert_true((trimmed[0].x - 25.0F).abs() < 1.0e-3F)
  assert_true((trimmed[1].x - 75.0F).abs() < 1.0e-3F)
  let at0 = p.sample_at(0.0F)
  assert_true(at0[0].tx.abs() < 1.0e-3F)
  p.reset()
  assert_eq(p.frame(), 0.0F)
}

///|
test "trim_contour basic range" {
  let pts : Array[@moonmath.Vec2] = [
    @moonmath.Vec2::new(0.0F, 0.0F),
    @moonmath.Vec2::new(100.0F, 0.0F),
  ]
  let sub = trim_contour(pts, 0.25F, 0.75F)
  assert_eq(sub.length(), 2)
  assert_true((sub[0].x - 25.0F).abs() < 1.0e-3F)
  assert_true((sub[1].x - 75.0F).abs() < 1.0e-3F)
}
