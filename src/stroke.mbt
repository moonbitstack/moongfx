// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// How the outer side of a corner is filled in.
#derive(Debug, Eq)
pub(all) enum Join {
  /// Carry both edges on to where they meet; a corner sharper than
  /// `miter_limit` falls back to `Bevel` rather than shooting off the page.
  Miter
  /// Cut the corner off with a straight edge.
  Bevel
  /// Turn the corner with an arc of the stroke's own radius.
  Round
}

///|
/// How an open end of a stroke finishes.
#derive(Debug, Eq)
pub(all) enum Cap {
  /// Stop at the last point.
  Butt
  /// Turn the end with a half circle.
  Round
  /// Carry the stroke half a width past the last point and cut it square.
  Square
}

///|
/// Everything about how a path is stroked: the width, what happens at corners
/// and ends, the miter limit that stops a sharp corner running away, and an
/// optional dash pattern.
#derive(Debug)
pub(all) struct Stroke {
  width : Float
  join : Join
  cap : Cap
  miter_limit : Float
  /// Lengths alternating on and off, starting with on. Empty means a solid line.
  dash : Array[Float]
  /// How far into the pattern the first point sits.
  dash_offset : Float
  /// How far a flattened curve may sit from the curve, in drawing units.
  tolerance : Float
}

///|
/// A solid stroke of `width`, miter joins limited to four, butt caps.
pub fn Stroke::new(width : Float) -> Stroke {
  {
    width,
    join: Miter,
    cap: Butt,
    miter_limit: 4.0,
    dash: [],
    dash_offset: 0.0,
    tolerance: 0.25,
  }
}

///|
/// The same stroke with a different corner.
pub fn Stroke::with_join(self : Stroke, join : Join) -> Stroke {
  { ..self, join, }
}

///|
/// The same stroke with a different end.
pub fn Stroke::with_cap(self : Stroke, cap : Cap) -> Stroke {
  { ..self, cap, }
}

///|
/// The same stroke with a different miter limit.
pub fn Stroke::with_miter_limit(self : Stroke, limit : Float) -> Stroke {
  { ..self, miter_limit: limit, }
}

///|
/// The same stroke, dashed.
pub fn Stroke::with_dashes(
  self : Stroke,
  pattern : Array[Float],
  offset~ : Float = 0.0,
) -> Stroke {
  { ..self, dash: pattern, dash_offset: offset, }
}

///|
/// The same stroke, flattening its curves to `flatten`'s tolerance.
pub fn Stroke::with_tolerance(self : Stroke, flatten : Flatten) -> Stroke {
  { ..self, tolerance: flatten.tolerance, }
}

///|
/// Construct a `Stroke` from a `@moonknob`-resolved `@spec.StrokeConfig`.
pub fn Stroke::from_config(cfg : @spec.StrokeConfig) -> Stroke {
  let join : Join = match cfg.join {
    Miter => Miter
    Bevel => Bevel
    Round => Round
  }
  let cap : Cap = match cfg.cap {
    Butt => Butt
    Round => Round
    Square => Square
  }
  {
    width: cfg.width,
    join,
    cap,
    miter_limit: cfg.miter_limit,
    dash: [],
    dash_offset: cfg.dash_offset,
    tolerance: cfg.tolerance,
  }
}

///|
/// The stroke drawn along `path`, as triangles covering exactly the inked area.
pub fn stroke(
  path : Path,
  style : Stroke,
  flatten~ : Flatten = standard,
) -> Array[Triangle] {
  if style.width <= 0.0 {
    return []
  }
  let tolerance : Flatten = if style.tolerance < flatten.tolerance {
    Flatten::new(style.tolerance)
  } else {
    flatten
  }
  let contours = path.flatten(flatten=tolerance)
  let outlines_out : Array[Contour] = []
  for contour in contours {
    let points = clean_points(contour.points, contour.closed)
    if points.length() < 2 {
      continue
    }
    if style.dash.length() > 0 {
      for
        run in dash_runs(points, contour.closed, style.dash, style.dash_offset) {
        outlines(run, false, style, outlines_out)
      }
    } else {
      outlines(points, contour.closed, style, outlines_out)
    }
  }
  fill_contours(outlines_out, NonZero)
}
