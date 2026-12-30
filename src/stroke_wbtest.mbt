// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "stroke from_config maps @spec.StrokeConfig cleanly" {
  let cfg = @spec.resolve_stroke_config(
    @spec.StrokeConfig::default(),
    config={
      ..@spec.StrokeOverrides::empty(),
      width: Some(4.0F),
      join: Some(Bevel),
    },
    flat={ ..@spec.StrokeOverrides::empty(), cap: Some(Round), },
  )
  let s = Stroke::from_config(cfg)
  assert_eq(s.width, 4.0F)
  assert_eq(s.join, Bevel)
  assert_eq(s.cap, Round)
}
