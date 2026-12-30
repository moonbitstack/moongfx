// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "particle system deterministic step, bounds, and reap" {
  let a = ParticleSystem::with_capacity(8, seed=42U)
  let b = ParticleSystem::with_capacity(8, seed=42U)
  a.spawn(0.0F, 0.0F, 10.0F, 0.0F, 1.0F)
  b.spawn(0.0F, 0.0F, 10.0F, 0.0F, 1.0F)
  let g = Gravity::new(0.0F, 9.8F)
  let curl = CurlNoise::new(0.1F, 2.0F)
  a.step_n(0.25F, 2, affectors=[g, curl])
  b.step_n(0.25F, 2, affectors=[g, curl])
  assert_eq(a.len(), 1)
  assert_eq(a.px[0], b.px[0])
  assert_eq(a.py[0], b.py[0])
  assert_true((a.age_ratio(0) - 0.5F).abs() < 1.0e-5F)
  assert_true(a.bounds() is Some(_))
  assert_eq(a.next_f32(), b.next_f32())
  a.step(0.6F)
  assert_eq(a.len(), 0)
  assert_true(a.bounds() is None)
}

///|
test "emitters, burst, affectors, oklab color ramp, and ribbon trail" {
  let s1 = ParticleSystem::new(seed=7U)
  let s2 = ParticleSystem::new(seed=7U)
  let e1 = Emitter::new(Ring(50.0F, 50.0F, 10.0F), 10.0F, 20.0F, 2.0F)
  let e2 = Emitter::new(Ring(50.0F, 50.0F, 10.0F), 10.0F, 20.0F, 2.0F)
  let n1 = e1.emit(s1, 0.5F)
  let n2 = e2.emit(s2, 0.5F)
  assert_eq(n1, 5)
  assert_eq(n2, 5)
  assert_eq(e1.burst(s1, 3), 3)
  assert_eq(e2.burst(s2, 3), 3)
  assert_eq(s1.len(), 8)
  let drag = Drag::new(0.2F)
  let vortex = Vortex::new(50.0F, 50.0F, 5.0F)
  s1.step(0.25F, affectors=[drag, vortex])
  s2.step(0.25F, affectors=[drag, vortex])
  assert_eq(s1.px[0], s2.px[0])
  assert_eq(s1.py[0], s2.py[0])
  assert_eq(sample_size(2.0F, 10.0F, 0.5F), 6.0F)
  let ramp = ColorRamp::two((0.0F, 0.0F, 1.0F, 1.0F), (1.0F, 1.0F, 0.0F, 0.5F))
  let mid = ramp.sample_oklab(0.5F)
  assert_true(mid.0 > 0.2F && mid.1 > 0.2F && mid.2 > 0.2F)
  assert_true((mid.3 - 0.75F).abs() < 1.0e-4F)
  let col = sample_color(
    (0.0F, 0.0F, 0.0F, 1.0F),
    (1.0F, 0.5F, 0.0F, 0.0F),
    0.5F,
  )
  assert_eq(col.0, 0.5F)
  assert_eq(col.3, 0.5F)
  let trail = Trail::new(1.0F)
  trail.push(0.0F, 0.0F, 10.0F)
  trail.push(10.0F, 0.0F, 10.0F)
  trail.push(20.0F, 0.0F, 10.0F)
  assert_true((trail.length_world() - 20.0F).abs() < 1.0e-4F)
  trail.step(0.5F)
  let uv = trail.sample_uv()
  assert_eq(uv.length(), 3)
  assert_true((uv[0].0.alpha - 0.5F).abs() < 1.0e-5F)
  assert_true((uv[2].1 - 1.0F).abs() < 1.0e-5F)
  trail.trim_to(2)
  assert_eq(trail.len(), 2)
  trail.step(0.6F)
  assert_eq(trail.len(), 0)
}
