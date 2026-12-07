///|
fn field(json : Json, key : String) -> Json {
  match json {
    Object(fields) => fields[key]
    _ => abort("raster_proof did not return an object")
  }
}

///|
fn numbers(json : Json) -> Array[Json] {
  match json {
    Array(items) => items
    _ => abort("raster_proof did not return an array")
  }
}

///|
fn number(json : Json, what : String) -> Double {
  match json {
    Number(value, ..) => value
    _ => abort("raster_proof: " + what + " is not a number")
  }
}

///|
fn plate(preset : String, even_odd : Bool, dark : Bool) -> Json {
  @json.parse(@browser.raster_proof(preset, even_odd, 36, 22, dark)) catch {
    _ => abort("raster_proof returned invalid JSON")
  }
}

///|
test "the plate reports one cell per pixel and one entry per channel" {
  let p = plate("crescent", false, false)
  assert_eq(number(field(p, "w"), "w"), 72.0)
  assert_eq(number(field(p, "h"), "h"), 45.0)
  assert_eq(numbers(field(p, "rgb")).length(), 72 * 45 * 3)
  assert_eq(numbers(field(p, "cov")).length(), 72 * 45)
  assert_eq(numbers(field(p, "row")).length(), 72)
  assert_eq(numbers(field(p, "loupe")).length(), 81)
}

///|
test "the wireframe and the coverage mask agree on the shape" {
  let p = plate("crescent", false, false)
  let tris = numbers(field(p, "tris"))
  let count = number(field(p, "triCount"), "triCount")
  assert_eq(count > 0.0, true)
  assert_eq(
    tris.length().to_double(),
    if count > 120.0 {
      120.0
    } else {
      count
    },
  )
  let cov = numbers(field(p, "cov"))
  let mut inked = 0
  for c in cov {
    if number(c, "coverage") > 0.99 {
      inked = inked + 1
    }
  }
  assert_eq(inked > 200, true)
}

///|
test "the two winding rules disagree on a self-intersecting path" {
  let nonzero = plate("star", false, false)
  let evenodd = plate("star", true, false)
  assert_eq(
    number(field(nonzero, "triCount"), "triCount") >
    number(field(evenodd, "triCount"), "triCount"),
    true,
  )
}

///|
test "the surface is cleared to the theme's paper" {
  let light = numbers(field(plate("crescent", false, false), "rgb"))
  let dark = numbers(field(plate("crescent", false, true), "rgb"))
  assert_eq(number(light[0], "red") > 200.0, true)
  assert_eq(number(dark[0], "red") < 40.0, true)
}

///|
test "the loupe is clipped to the probe and reports its centre" {
  let p = plate("stroke", false, false)
  let loupe = numbers(field(p, "loupe"))
  let centre = loupe[4 * 9 + 4]
  assert_eq(number(field(centre, "x"), "x"), 36.0)
  assert_eq(number(field(centre, "y"), "y"), 22.0)
  assert_eq(
    (number(field(centre, "cov"), "coverage") -
    number(field(p, "centerCov"), "centerCov")).abs() <
    0.011,
    true,
  )
}

///|
test "the scanline profile is the mask's own row" {
  let p = plate("crescent", false, false)
  let row = numbers(field(p, "row"))
  let cov = numbers(field(p, "cov"))
  let mut x = 0
  while x < 72 {
    assert_eq(number(row[x], "row") == number(cov[22 * 72 + x], "cov"), true)
    x = x + 1
  }
}
