import { height, blocks, radius } from './land.js'

const { min, max, sqrt, abs, sin, cos, hypot, atan2 } = Math
export const dist = (a, b) => hypot(a.x - b.x, a.z - b.z)
export const facing = (a, b) => atan2(b.x - a.x, b.z - a.z)
export const turn = (a, b, t) => a + atan2(sin(b - a), cos(b - a)) * min(1, t)
export const ground = (a) => height(a.x, a.z)
export const move = (a, yaw, d) => {
  a.x += sin(yaw) * d
  a.z += cos(yaw) * d
}
export function constrain(a) {
  for (const b of blocks) {
    const r = a.r + b.r,
      dx = a.x - b.x,
      dz = a.z - b.z
    if (abs(dx) > r || abs(dz) > r) continue
    const d = hypot(dx, dz)
    if (d < r) move(a, facing(b, a), r - d)
  }
  const d = hypot(a.x, a.z)
  if (d > radius) {
    a.x *= radius / d
    a.z *= radius / d
  }
}
export function clearShot(a, b, padding = 0) {
  const vx = b.x - a.x,
    vz = b.z - a.z,
    l = vx * vx + vz * vz
  for (const o of blocks) {
    const x = o.x - a.x,
      z = o.z - a.z,
      f = x * vx + z * vz
    if (f > 0 && f < l && (x * vz - z * vx) ** 2 < (o.r + padding) ** 2 * l) return false
  }
  return true
}

// Stop the dash or ray at the first trunk, pillar or rock, including the attack's width.
export function reach(a, yaw, distance, pad) {
  const dx = sin(yaw),
    dz = cos(yaw)
  for (const o of blocks) {
    const x = o.x - a.x,
      z = o.z - a.z
    const front = x * dx + z * dz
    if (front <= 0 || front > distance + o.r + pad) continue
    const overlap = (o.r + pad) ** 2 - (x * dz - z * dx) ** 2
    if (overlap > 0) distance = min(distance, max(0, front - sqrt(overlap)))
  }
  const proj = a.x * dx + a.z * dz
  return min(distance, max(0, sqrt(max(0, proj ** 2 + radius ** 2 - a.x ** 2 - a.z ** 2)) - proj))
}
