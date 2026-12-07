///|
fn v2(x : Float, y : Float) -> @moonmath.Vec2 {
  @moonmath.Vec2::new(x, y)
}

///|
fn build_scene_path(preset : String) -> (@moongfx.Path, Bool) {
  match preset {
    "star" => {
      // Self-intersecting pentagram to contrast EvenOdd vs NonZero fill rules
      let p = @moongfx.Path::builder()
        .move_to(v2(32.0, 4.0))
        .line_to(v2(43.0, 36.0))
        .line_to(v2(10.0, 16.0))
        .line_to(v2(54.0, 16.0))
        .line_to(v2(21.0, 36.0))
        .close()
        .build()
      (p, false)
    }
    "stroke" => {
      let p = @moongfx.Path::builder()
        .move_to(v2(8.0, 32.0))
        .cubic_to(v2(18.0, 4.0), v2(46.0, 36.0), v2(56.0, 8.0))
        .build()
      (p, true)
    }
    _ => {
      // Silky cubic crescent + inner cutout
      let p = @moongfx.Path::builder()
        .move_to(v2(48.0, 7.0))
        .cubic_to(v2(20.0, 4.0), v2(8.0, 20.0), v2(12.0, 31.0))
        .cubic_to(v2(16.0, 38.0), v2(38.0, 38.0), v2(52.0, 29.0))
        .cubic_to(v2(34.0, 33.0), v2(24.0, 25.0), v2(27.0, 16.0))
        .cubic_to(v2(30.0, 10.0), v2(39.0, 8.0), v2(48.0, 7.0))
        .close()
        .build()
      (p, false)
    }
  }
}

///|
#export_name("raster_proof")
pub fn raster_proof(
  preset : String,
  even_odd : Bool,
  lx : Int32,
  ly : Int32,
  dark : Bool,
) -> String {
  let w = 72
  let h = 45
  let surface = @soft.Surface::new(w, h)
  let canvas = @moongfx.Canvas::new(surface)
  let bg = if dark {
    @moonrgba.Color::rgb(10, 11, 13)
  } else {
    @moonrgba.Color::rgb(239, 234, 224)
  }
  canvas.clear(bg)

  // The scenes are authored on a 64x40 grid; the plate renders 72x45 so that a
  // 12x cell is an exact integer, hence the 1.125 scale on the path itself.
  let (authored, as_stroke) = build_scene_path(preset)
  let path = authored.transform(
    @moonmath.Affine2::from_scale(@moonmath.Vec2::new(1.125, 1.125)),
  )
  let rule = if even_odd {
    @moongfx.FillRule::EvenOdd
  } else {
    @moongfx.FillRule::NonZero
  }
  let ramp = if dark {
    @moongfx.Gradient::two(
      @moonrgba.Color::rgb(255, 106, 74),
      @moonrgba.Color::rgb(232, 174, 74),
    )
  } else {
    @moongfx.Gradient::two(
      @moonrgba.Color::rgb(201, 69, 46),
      @moonrgba.Color::rgb(226, 158, 66),
    )
  }
  let paint = @moongfx.linear(v2(9.0, 6.75), v2(63.0, 38.25), ramp)

  let tris = if as_stroke {
    let st = @moongfx.Stroke::new(6.2).with_join(@moongfx.Join::Round)
    canvas.stroke_path(path, st, paint)
    @moongfx.stroke(path, st)
  } else {
    canvas.fill(path, paint, rule~)
    @moongfx.fill(path, rule~)
  }
  let mask = @moongfx.rasterize(tris, w, h)

  // Pack RGB bytes as flat JSON numbers for the 72x45 plate
  let rgba_arr : Array[Json] = []
  let mut y = 0
  while y < h {
    let mut x = 0
    while x < w {
      let (r, g, b, _) = surface.pixel(x, y)
      rgba_arr.push(Json::number((r.to_double() * 255.0).round()))
      rgba_arr.push(Json::number((g.to_double() * 255.0).round()))
      rgba_arr.push(Json::number((b.to_double() * 255.0).round()))
      x = x + 1
    }
    y = y + 1
  }

  // Extract 9x9 subpixel coverage loupe clamped to [0..w-9, 0..h-9]
  let cx0 = if lx < 4 { 0 } else if lx > w - 5 { w - 9 } else { lx - 4 }
  let cy0 = if ly < 4 { 0 } else if ly > h - 5 { h - 9 } else { ly - 4 }
  let loupe : Array[Json] = []
  let mut dy = 0
  while dy < 9 {
    let mut dx = 0
    while dx < 9 {
      let px = cx0 + dx
      let py = cy0 + dy
      let cov = mask.coverage(px, py).to_double()
      let (pr, pg, pb, _) = surface.pixel(px, py)
      loupe.push({
        "x": Json::number(px.to_double()),
        "y": Json::number(py.to_double()),
        "cov": Json::number((cov * 100.0).round() / 100.0),
        "r": Json::number((pr.to_double() * 255.0).round()),
        "g": Json::number((pg.to_double() * 255.0).round()),
        "b": Json::number((pb.to_double() * 255.0).round()),
      })
      dx = dx + 1
    }
    dy = dy + 1
  }

  // Triangle wireframe coordinates (up to 120 triangles)
  let tri_json : Array[Json] = []
  let tlimit = if tris.length() < 120 { tris.length() } else { 120 }
  let mut ti = 0
  while ti < tlimit {
    let t = tris[ti]
    tri_json.push(
      Json::array([
        Json::number(t.a.x.to_double()),
        Json::number(t.a.y.to_double()),
        Json::number(t.b.x.to_double()),
        Json::number(t.b.y.to_double()),
        Json::number(t.c.x.to_double()),
        Json::number(t.c.y.to_double()),
      ]),
    )
    ti = ti + 1
  }

  // Coverage along the probe row, for the scanline profile under the plate.
  let all_cov : Array[Json] = []
  let row_cov : Array[Json] = []
  let ry = if ly < 0 { 0 } else if ly >= h { h - 1 } else { ly }
  let mut cx = 0
  let mut cy = 0
  while cy < h {
    cx = 0
    while cx < w {
      all_cov.push(Json::number(mask.coverage(cx, cy).to_double()))
      cx = cx + 1
    }
    cy = cy + 1
  }
  let mut rx = 0
  while rx < w {
    row_cov.push(Json::number(mask.coverage(rx, ry).to_double()))
    rx = rx + 1
  }

  let center_cov = mask.coverage(
    if lx < 0 {
      0
    } else if lx >= w {
      w - 1
    } else {
      lx
    },
    if ly < 0 {
      0
    } else if ly >= h {
      h - 1
    } else {
      ly
    },
  )
  let out : Json = {
    "w": Json::number(w.to_double()),
    "h": Json::number(h.to_double()),
    "rgb": Json::array(rgba_arr),
    "loupe": Json::array(loupe),
    "tris": Json::array(tri_json),
    "triCount": Json::number(tris.length().to_double()),
    "row": Json::array(row_cov),
    "cov": Json::array(all_cov),
    "centerCov": Json::number((center_cov.to_double() * 100.0).round() / 100.0),
  }
  out.stringify()
}
