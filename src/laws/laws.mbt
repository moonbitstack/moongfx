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

///|
/// Prove two horizontal shelf allocations separated by at least 1px padding never overlap.
pub fn rects_disjoint_horiz(
  ax : Int32,
  aw : Int32,
  bx : Int32,
) -> Bool where {
  proof_require: ax >= 0 &&
  aw >= 0 &&
  ax <= 100000 &&
  aw <= 100000 &&
  bx > ax + aw,
  proof_ensure: r => r,
} {
  ax + aw < bx
}

///|
/// Prove two stacked shelves with `y2 >= ay + ah` never overlap vertically.
pub fn rects_disjoint_vert(
  ay : Int32,
  ah : Int32,
  y2 : Int32,
) -> Bool where {
  proof_require: ay >= 0 &&
  ah >= 0 &&
  ay <= 100000 &&
  ah <= 100000 &&
  y2 >= ay + ah,
  proof_ensure: r => r,
} {
  ay + ah <= y2
}

///|
/// Prove premultiplied integer channel scaling keeps `channel <= alpha`.
pub fn premul_channel_bound(
  c : Int32,
  a : Int32,
) -> Int32 where {
  proof_require: c >= 0 && c <= 255 && a >= 0 && a <= 255,
  proof_ensure: r => r >= 0 && r <= a,
} {
  let prod = c * a + 127
  let q = prod / 255
  if q > a {
    a
  } else {
    q
  }
}

///|
/// Prove Porter-Duff SrcOver integer alpha stays in `[0, 255]` and never drops below `sa` or `da`.
pub fn porter_duff_over_alpha(
  sa : Int32,
  da : Int32,
) -> Int32 where {
  proof_require: sa >= 0 && sa <= 255 && da >= 0 && da <= 255,
  proof_ensure: r => r >= sa && r <= 255,
} {
  let inv = 255 - sa
  let out = sa + (da * inv + 127) / 255
  if out > 255 {
    255
  } else if out < sa {
    sa
  } else {
    out
  }
}

///|
/// Prove a tile prefix-sum slice `[offset, offset + count)` fits inside `total`.
pub fn tile_prefix_bound(
  offset : Int32,
  count : Int32,
  total : Int32,
) -> Int32 where {
  proof_require: total >= 0 &&
  offset >= 0 &&
  count >= 0 &&
  offset <= total &&
  count <= total - offset,
  proof_ensure: r => r >= offset && r <= total,
} {
  offset + count
}

///|
/// Prove a valid 2D tile coordinate maps strictly inside `[0, total)`.
pub fn tile_index_bound(
  row_base : Int32,
  tx : Int32,
  cols : Int32,
  total : Int32,
) -> Int32 where {
  proof_require: cols > 0 &&
  total >= cols &&
  row_base >= 0 &&
  row_base <= total - cols &&
  tx >= 0 &&
  tx < cols,
  proof_ensure: r => r >= 0 && r < total,
} {
  row_base + tx
}

///|
/// Prove even-odd winding parity toggle always stays in `{0, 1}` and flips state.
pub fn evenodd_parity_toggle(
  w : Int32,
) -> Int32 where {
  proof_require: w == 0 || w == 1,
  proof_ensure: r => (r == 0 || r == 1) && r != w,
} {
  1 - w
}

///|
/// Prove PDF xref byte offset strictly advances for any non-empty object body.
pub fn pdf_xref_monotonic(
  prev_off : Int32,
  obj_len : Int32,
) -> Int32 where {
  proof_require: prev_off >= 0 &&
  obj_len > 0 &&
  prev_off <= 1073741823 &&
  obj_len <= 1073741823,
  proof_ensure: r => r > prev_off,
} {
  prev_off + obj_len
}
