// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Anti-aliasing quality level for vector rasterisation.
#derive(Eq, @debug.Debug)
pub(all) enum AaLevel {
  None
  Fast
  Analytic
  Supersampled
}

///|
/// Colour space used when interpolating gradient stops.
#derive(Eq, @debug.Debug)
pub(all) enum GradSpace {
  Srgb
  LinearSrgb
  Oklab
  Oklch
}

///|
/// Hardware rendering pipeline tier for the WebGPU backend.
#derive(Eq, @debug.Debug)
pub(all) enum GpuTier {
  Auto
  Instanced
  Compute
}

///|
/// Output conformance profile for the PDF vector backend.
#derive(Eq, @debug.Debug)
pub(all) enum PdfProfile {
  Pdf17
  PdfA2b
}

///|
/// Join style setting for `@moonknob`-managed stroke configuration.
#derive(Eq, @debug.Debug)
pub(all) enum JoinMode {
  Miter
  Bevel
  Round
}

///|
/// Cap style setting for `@moonknob`-managed stroke configuration.
#derive(Eq, @debug.Debug)
pub(all) enum CapMode {
  Butt
  Round
  Square
}

///|
/// Renderer configuration resolved through `@moonknob.Merge`.
#derive(Eq, @debug.Debug)
pub(all) struct RenderConfig {
  aa : AaLevel
  tolerance : Float
  atlas_max_pages : Int32
  atlas_page_size : Int32
  grad_space : GradSpace
  gpu_tier : GpuTier
  pdf_profile : PdfProfile
  tile_size : Int32
}

///|
/// Default balanced configuration for interactive rendering.
pub fn RenderConfig::default() -> RenderConfig {
  {
    aa: Analytic,
    tolerance: 0.25F,
    atlas_max_pages: 4,
    atlas_page_size: 1024,
    grad_space: Oklab,
    gpu_tier: Auto,
    pdf_profile: Pdf17,
    tile_size: 16,
  }
}

///|
/// Fast preview preset trading curve smoothness for throughput.
pub fn RenderConfig::preview() -> RenderConfig {
  {
    ..RenderConfig::default(),
    aa: Fast,
    tolerance: 0.5F,
    atlas_max_pages: 2,
    grad_space: LinearSrgb,
    gpu_tier: Instanced,
  }
}

///|
/// Print and archival preset favouring fine curves and PDF/A-2b output.
pub fn RenderConfig::print() -> RenderConfig {
  {
    ..RenderConfig::default(),
    aa: Supersampled,
    tolerance: 0.05F,
    atlas_max_pages: 8,
    grad_space: Oklab,
    gpu_tier: Compute,
    pdf_profile: PdfA2b,
  }
}

///|
/// Partial overrides layered onto a `RenderConfig` during three-layer resolution.
#derive(Eq, @debug.Debug)
pub(all) struct RenderOverrides {
  aa : AaLevel?
  tolerance : Float?
  atlas_max_pages : Int32?
  atlas_page_size : Int32?
  grad_space : GradSpace?
  gpu_tier : GpuTier?
  pdf_profile : PdfProfile?
  tile_size : Int32?
}

///|
/// Empty override record leaving every field at its base value.
pub fn RenderOverrides::empty() -> RenderOverrides {
  {
    aa: None,
    tolerance: None,
    atlas_max_pages: None,
    atlas_page_size: None,
    grad_space: None,
    gpu_tier: None,
    pdf_profile: None,
    tile_size: None,
  }
}

///|
/// Merge two complete `RenderConfig` values using `@moonknob.Merge`.
pub impl @moonknob.Mergeable for RenderConfig with fn merge_into(
  self,
  extra,
  m,
  prefix,
) {
  let k = fn(name : String) { @moonknob.Merge::scoped_name(prefix, name) }
  {
    aa: m.pick(k("aa"), self.aa, Some(extra.aa)),
    tolerance: m.pick(k("tolerance"), self.tolerance, Some(extra.tolerance)),
    atlas_max_pages: m.pick(
      k("atlas_max_pages"),
      self.atlas_max_pages,
      Some(extra.atlas_max_pages),
    ),
    atlas_page_size: m.pick(
      k("atlas_page_size"),
      self.atlas_page_size,
      Some(extra.atlas_page_size),
    ),
    grad_space: m.pick(k("grad_space"), self.grad_space, Some(extra.grad_space)),
    gpu_tier: m.pick(k("gpu_tier"), self.gpu_tier, Some(extra.gpu_tier)),
    pdf_profile: m.pick(
      k("pdf_profile"),
      self.pdf_profile,
      Some(extra.pdf_profile),
    ),
    tile_size: m.pick(k("tile_size"), self.tile_size, Some(extra.tile_size)),
  }
}

///|
/// Apply partial overrides onto `base` with `@moonknob.Merge`.
pub fn RenderConfig::apply(
  self : RenderConfig,
  over : RenderOverrides,
  m : @moonknob.Merge,
  prefix~ : String = "render",
) -> RenderConfig {
  let k = fn(name : String) { @moonknob.Merge::scoped_name(prefix, name) }
  {
    aa: m.pick(k("aa"), self.aa, over.aa),
    tolerance: m.pick(k("tolerance"), self.tolerance, over.tolerance),
    atlas_max_pages: m.pick(
      k("atlas_max_pages"),
      self.atlas_max_pages,
      over.atlas_max_pages,
    ),
    atlas_page_size: m.pick(
      k("atlas_page_size"),
      self.atlas_page_size,
      over.atlas_page_size,
    ),
    grad_space: m.pick(k("grad_space"), self.grad_space, over.grad_space),
    gpu_tier: m.pick(k("gpu_tier"), self.gpu_tier, over.gpu_tier),
    pdf_profile: m.pick(k("pdf_profile"), self.pdf_profile, over.pdf_profile),
    tile_size: m.pick(k("tile_size"), self.tile_size, over.tile_size),
  }
}

///|
/// Resolve `RenderConfig` across `Preset < Config < Flat` layers via `@moonknob.Merge`.
pub fn resolve_render_config(
  preset : RenderConfig,
  config? : RenderOverrides,
  flat? : RenderOverrides,
  wins~ : @moonknob.Wins = Extra,
) -> RenderConfig {
  let m = @moonknob.Merge::new(wins)
  let after_cfg = match config {
    Some(over) => preset.apply(over, m)
    None => preset
  }
  match flat {
    Some(over) => after_cfg.apply(over, m)
    None => after_cfg
  }
}

///|
/// Stroke configuration resolved through `@moonknob.Merge`.
#derive(Eq, @debug.Debug)
pub(all) struct StrokeConfig {
  width : Float
  join : JoinMode
  cap : CapMode
  miter_limit : Float
  dash_offset : Float
  tolerance : Float
}

///|
/// Default stroke settings matching SVG painting defaults.
pub fn StrokeConfig::default() -> StrokeConfig {
  {
    width: 1.0F,
    join: Miter,
    cap: Butt,
    miter_limit: 4.0F,
    dash_offset: 0.0F,
    tolerance: 0.25F,
  }
}

///|
/// Partial overrides layered onto a `StrokeConfig`.
#derive(Eq, @debug.Debug)
pub(all) struct StrokeOverrides {
  width : Float?
  join : JoinMode?
  cap : CapMode?
  miter_limit : Float?
  dash_offset : Float?
  tolerance : Float?
}

///|
/// Empty stroke override record.
pub fn StrokeOverrides::empty() -> StrokeOverrides {
  {
    width: None,
    join: None,
    cap: None,
    miter_limit: None,
    dash_offset: None,
    tolerance: None,
  }
}

///|
/// Merge two complete `StrokeConfig` values using `@moonknob.Merge`.
pub impl @moonknob.Mergeable for StrokeConfig with fn merge_into(
  self,
  extra,
  m,
  prefix,
) {
  let k = fn(name : String) { @moonknob.Merge::scoped_name(prefix, name) }
  {
    width: m.pick(k("width"), self.width, Some(extra.width)),
    join: m.pick(k("join"), self.join, Some(extra.join)),
    cap: m.pick(k("cap"), self.cap, Some(extra.cap)),
    miter_limit: m.pick(
      k("miter_limit"),
      self.miter_limit,
      Some(extra.miter_limit),
    ),
    dash_offset: m.pick(
      k("dash_offset"),
      self.dash_offset,
      Some(extra.dash_offset),
    ),
    tolerance: m.pick(k("tolerance"), self.tolerance, Some(extra.tolerance)),
  }
}

///|
/// Apply partial overrides onto `self` with `@moonknob.Merge`.
pub fn StrokeConfig::apply(
  self : StrokeConfig,
  over : StrokeOverrides,
  m : @moonknob.Merge,
  prefix~ : String = "stroke",
) -> StrokeConfig {
  let k = fn(name : String) { @moonknob.Merge::scoped_name(prefix, name) }
  {
    width: m.pick(k("width"), self.width, over.width),
    join: m.pick(k("join"), self.join, over.join),
    cap: m.pick(k("cap"), self.cap, over.cap),
    miter_limit: m.pick(k("miter_limit"), self.miter_limit, over.miter_limit),
    dash_offset: m.pick(k("dash_offset"), self.dash_offset, over.dash_offset),
    tolerance: m.pick(k("tolerance"), self.tolerance, over.tolerance),
  }
}

///|
/// Resolve `StrokeConfig` across `Preset < Config < Flat` layers.
pub fn resolve_stroke_config(
  preset : StrokeConfig,
  config? : StrokeOverrides,
  flat? : StrokeOverrides,
  wins~ : @moonknob.Wins = Extra,
) -> StrokeConfig {
  let m = @moonknob.Merge::new(wins)
  let after_cfg = match config {
    Some(over) => preset.apply(over, m)
    None => preset
  }
  match flat {
    Some(over) => after_cfg.apply(over, m)
    None => after_cfg
  }
}

///|
/// PDF export settings resolved through `@moonknob.Merge`.
#derive(Eq, @debug.Debug)
pub(all) struct PdfConfig {
  profile : PdfProfile
  compress : Bool
  subset_fonts : Bool
  embed_tounicode : Bool
}

///|
/// Default PDF 1.7 settings with stream compression and font subsetting enabled.
pub fn PdfConfig::default() -> PdfConfig {
  { profile: Pdf17, compress: true, subset_fonts: true, embed_tounicode: true, }
}

///|
/// Merge two `PdfConfig` values using `@moonknob.Merge`.
pub impl @moonknob.Mergeable for PdfConfig with fn merge_into(
  self,
  extra,
  m,
  prefix,
) {
  let k = fn(name : String) { @moonknob.Merge::scoped_name(prefix, name) }
  {
    profile: m.pick(k("profile"), self.profile, Some(extra.profile)),
    compress: m.pick(k("compress"), self.compress, Some(extra.compress)),
    subset_fonts: m.pick(
      k("subset_fonts"),
      self.subset_fonts,
      Some(extra.subset_fonts),
    ),
    embed_tounicode: m.pick(
      k("embed_tounicode"),
      self.embed_tounicode,
      Some(extra.embed_tounicode),
    ),
  }
}
