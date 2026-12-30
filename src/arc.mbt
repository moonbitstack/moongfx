// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// An elliptical arc in the endpoint form SVG's `A` command uses.
///
/// `rx` and `ry` are the radii before rotation, `rotation` turns the ellipse in
/// radians, and `large_arc` and `sweep_flag` pick which of the four arcs through
/// the two end points is meant. A zero radius draws a straight line, as the
/// specification says. The arc reaches the end point already given, so the
/// builder does not add one.
pub fn PathBuilder::arc_to(
  self : PathBuilder,
  rx : Float,
  ry : Float,
  rotation : Float,
  large_arc : Bool,
  sweep_flag : Bool,
  p : Vec2,
) -> PathBuilder {
  if rx == 0.0 || ry == 0.0 {
    return self.line_to(p)
  }
  let from = self.current
  let rx = rx.abs().to_double()
  let ry = ry.abs().to_double()
  let (x1, y1) = (from.x.to_double(), from.y.to_double())
  let (x2, y2) = (p.x.to_double(), p.y.to_double())
  let phi = rotation.to_double()
  let cos_phi = @math.cos(phi)
  let sin_phi = @math.sin(phi)
  let dx = (x1 - x2) / 2.0
  let dy = (y1 - y2) / 2.0
  let x1p = cos_phi * dx + sin_phi * dy
  let y1p = -sin_phi * dx + cos_phi * dy
  let lambda = x1p * x1p / (rx * rx) + y1p * y1p / (ry * ry)
  let (rx, ry) = if lambda > 1.0 {
    let grow = lambda.sqrt()
    (rx * grow, ry * grow)
  } else {
    (rx, ry)
  }
  let numerator = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p
  let denominator = rx * rx * y1p * y1p + ry * ry * x1p * x1p
  let ratio = if denominator == 0.0 { 0.0 } else { numerator / denominator }
  let ratio = if ratio < 0.0 { 0.0 } else { ratio }
  let sign = if large_arc == sweep_flag { -1.0 } else { 1.0 }
  let coefficient = sign * ratio.sqrt()
  let cxp = coefficient * rx * y1p / ry
  let cyp = -coefficient * ry * x1p / rx
  let cx = cos_phi * cxp - sin_phi * cyp + (x1 + x2) / 2.0
  let cy = sin_phi * cxp + cos_phi * cyp + (y1 + y2) / 2.0
  let start_angle = @math.atan2((y1p - cyp) / ry, (x1p - cxp) / rx)
  let end_angle = @math.atan2((-y1p - cyp) / ry, (-x1p - cxp) / rx)
  let mut sweep = end_angle - start_angle
  if !sweep_flag && sweep > 0.0 {
    sweep = sweep - 2.0 * @math.PI
  }
  if sweep_flag && sweep < 0.0 {
    sweep = sweep + 2.0 * @math.PI
  }
  let steps = quarter_turn_count(as_f32(sweep))
  let delta : Double = sweep / Int32::to_double(steps)
  let k = 4.0 / 3.0 * @math.tan(delta / 4.0)
  for i in 0..<steps {
    let a0 = start_angle + delta * i.to_double()
    let a1 = a0 + delta
    let p0 = ellipse_point(cx, cy, rx, ry, cos_phi, sin_phi, a0)
    let p1 = ellipse_point(cx, cy, rx, ry, cos_phi, sin_phi, a1)
    let d0 = ellipse_tangent(rx, ry, cos_phi, sin_phi, a0)
    let d1 = ellipse_tangent(rx, ry, cos_phi, sin_phi, a1)
    self.els.push(
      CubicTo(
        to_vec(p0.0 + d0.0 * k, p0.1 + d0.1 * k),
        to_vec(p1.0 - d1.0 * k, p1.1 - d1.1 * k),
        to_vec(p1.0, p1.1),
      ),
    )
  }
  self.els.push(LineTo(p))
  self.current = p
  self
}

///|
fn to_vec(x : Double, y : Double) -> Vec2 {
  Vec2::new(as_f32(x), as_f32(y))
}

///|
fn ellipse_point(
  cx : Double,
  cy : Double,
  rx : Double,
  ry : Double,
  cos_phi : Double,
  sin_phi : Double,
  angle : Double,
) -> (Double, Double) {
  let x = rx * @math.cos(angle)
  let y = ry * @math.sin(angle)
  (cx + cos_phi * x - sin_phi * y, cy + sin_phi * x + cos_phi * y)
}

///|
fn ellipse_tangent(
  rx : Double,
  ry : Double,
  cos_phi : Double,
  sin_phi : Double,
  angle : Double,
) -> (Double, Double) {
  let dx = -rx * @math.sin(angle)
  let dy = ry * @math.cos(angle)
  (cos_phi * dx - sin_phi * dy, sin_phi * dx + cos_phi * dy)
}
