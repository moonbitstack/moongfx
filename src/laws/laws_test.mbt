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
  assert_true(@laws.rects_disjoint_horiz(4, 12, 17))
  assert_true(@laws.rects_disjoint_vert(10, 20, 30))
  assert_eq(@laws.premul_channel_bound(255, 128), 128)
  assert_eq(@laws.premul_channel_bound(0, 200), 0)
  assert_eq(@laws.porter_duff_over_alpha(128, 128), 192)
  assert_eq(@laws.porter_duff_over_alpha(255, 100), 255)
  assert_eq(@laws.tile_prefix_bound(16, 8, 64), 24)
  assert_eq(@laws.tile_index_bound(16, 3, 8, 64), 19)
  assert_eq(@laws.evenodd_parity_toggle(0), 1)
  assert_eq(@laws.evenodd_parity_toggle(1), 0)
  assert_eq(@laws.pdf_xref_monotonic(15, 42), 57)
}
