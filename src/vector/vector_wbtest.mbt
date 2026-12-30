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
