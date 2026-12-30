// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "picture record and diff_dirty_tiles reports only changed region" {
  let make = fn(cursor_x : Float) {
    @moongfx.Picture::record(256, 256, fn(c) {
      c.clear(@moonrgba.Color::rgb(255, 255, 255))
      c.fill_rect(
        { min_x: 0.0F, min_y: 0.0F, max_x: 200.0F, max_y: 200.0F, },
        @moongfx.solid(@moonrgba.Color::rgb(200, 200, 200)),
      )
      c.fill_rect(
        { min_x: cursor_x, min_y: 20.0F, max_x: cursor_x + 4.0F, max_y: 32.0F, },
        @moongfx.solid(@moonrgba.Color::rgb(0, 0, 0)),
      )
    })
  }
  let a = make(10.0F)
  let b = make(10.0F)
  assert_eq(a.op_count(), 3)
  assert_eq(a.diff_dirty_tiles(b).length(), 0)
  let c = make(40.0F)
  let dirty = a.diff_dirty_tiles(c, tile_size=16)
  // Total grid is 16x16 = 256 tiles; localized cursor move touches far less than 5%.
  assert_true(dirty.length() > 0 && dirty.length() * 20 < 256)
}
