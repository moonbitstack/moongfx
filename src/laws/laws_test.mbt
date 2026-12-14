// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "moongfx formal laws hold at runtime" {
  assert_eq(@laws.atlas_shelf_fit(12, 8, 64), 20)
  assert_eq(@laws.pixel_buffer_offset(64, 16, 256), 80)
  assert_eq(@laws.clamp_coverage(-4), 0)
  assert_eq(@laws.clamp_coverage(300), 255)
  assert_eq(@laws.clip_interval_len(10, 50, 40), 30)
  assert_eq(@laws.clip_interval_len(45, 10, 40), 0)
}
