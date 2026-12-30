name = "moonbitstack/moongfx"

version = "0.4.2"

readme = "README.md"

repository = "https://github.com/moonbitstack/moongfx"

license = "Apache-2.0"

keywords = [
  "2d",
  "graphics",
  "canvas",
  "path",
  "tessellation",
  "triangulation",
  "stroke",
  "fill",
  "bezier",
  "arc",
  "antialiasing",
  "rasterizer",
  "software-renderer",
  "glyph",
  "atlas",
  "text",
  "gradient",
  "clipping",
  "gpu",
  "renderer",
  "tiny-skia",
  "raqote",
  "vello",
]

description = "Two-dimensional drawing for MoonBit: paths, fill and stroke tessellation, glyph atlas and a software rasteriser."

source = "src"

import {
  "moonbitstack/moonfont@0.4.0",
  "moonbitstack/moonimage@0.5.0",
  "moonbitstack/moonknob@0.5.0",
  "moonbitstack/moonmath@0.6.0",
  "moonbitstack/moonrgba@0.4.0",
  "moonbitstack/moonsurf@0.3.0",
  "moonbitstack/moonwgpu@0.4.0",
}
