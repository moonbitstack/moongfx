// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Advance a shelf atlas cursor by `item_w` within `[cursor, atlas_w]`.
pub fn atlas_shelf_fit(
  cursor : Int32,
  item_w : Int32,
  atlas_w : Int32,
) -> Int32 where {
  proof_require: atlas_w >= 0 &&
  cursor >= 0 &&
  item_w >= 0 &&
  cursor <= atlas_w &&
  item_w <= atlas_w - cursor,
  proof_ensure: r => r >= cursor && r <= atlas_w,
} {
  cursor + item_w
}

///|
/// Compute a verified RGBA pixel byte offset inside `[0, total_bytes]`.
pub fn pixel_buffer_offset(
  row_base : Int32,
  col_bytes : Int32,
  total_bytes : Int32,
) -> Int32 where {
  proof_require: total_bytes >= 0 &&
  row_base >= 0 &&
  col_bytes >= 0 &&
  row_base <= total_bytes &&
  col_bytes <= total_bytes - row_base,
  proof_ensure: r => r >= 0 && r <= total_bytes,
} {
  row_base + col_bytes
}

///|
/// Clamp an 8-bit coverage sample into `[0, 255]`.
pub fn clamp_coverage(
  v : Int32,
) -> Int32 where {
  proof_ensure: r => r >= 0 && r <= 255,
} {
  if v < 0 {
    0
  } else if v > 255 {
    255
  } else {
    v
  }
}

///|
/// Clip `[start, start + span)` to `[0, limit]`, returning the clipped span length.
pub fn clip_interval_len(
  start : Int32,
  span : Int32,
  limit : Int32,
) -> Int32 where {
  proof_require: start >= 0 &&
  span >= 0 &&
  limit >= 0 &&
  start <= 1073741823 &&
  span <= 1073741823,
  proof_ensure: r => r >= 0 && r <= limit,
} {
  if start >= limit {
    0
  } else {
    let avail = limit - start
    if span <= avail {
      span
    } else {
      avail
    }
  }
}
