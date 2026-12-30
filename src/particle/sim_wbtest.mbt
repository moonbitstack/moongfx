// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "particle system deterministic step and reap" {
  let a = ParticleSystem::new(seed=42U)
  let b = ParticleSystem::new(seed=42U)
  a.spawn(0.0F, 0.0F, 10.0F, 0.0F, 1.0F)
  b.spawn(0.0F, 0.0F, 10.0F, 0.0F, 1.0F)
  let g = Gravity::new(0.0F, 9.8F)
  a.step(0.5F, affectors=[g])
  b.step(0.5F, affectors=[g])
  assert_eq(a.len(), 1)
  assert_eq(a.px[0], b.px[0])
  assert_eq(a.py[0], b.py[0])
  assert_eq(a.next_f32(), b.next_f32())
  a.step(0.6F)
  assert_eq(a.len(), 0)
}
