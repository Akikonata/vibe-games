import { height, blocks, radius } from './land.js'

const { min, abs, sin, cos, hypot, atan2 } = Math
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
