import { blocks, sites } from './land.js'
import { clearShot, dist, facing } from './space.js'

const FIELD = 12
const TEMPLE = 16
const sealCount = (g) => g.active.slice(0, 3).filter(Boolean).length
export function missingSeals(g) {
  return sites
    .slice(0, 3)
    .filter((s, i) => !g.active[i])
    .map((s) => s.name)
    .join('、')
}

// The prompt and the sentries use the same zone. A patrol pulled out of the
// ruins by a long-range attack should still call its remaining guards to help.
export function sentries(g) {
  const groups = sites.map((site, i) => g.mobs.filter((m) => m.site === i))
  function rally() {
    for (const [i, squad] of groups.entries()) {
      const boss = i === 3
      if (g.active[i] || (boss && sealCount(g) < 3)) continue
      const range = dist(g.p, sites[i])
      const near = range <= (boss ? TEMPLE : FIELD)
      const members = squad.filter((m) => m.hp > 0)
      const noticed = near || members.some((m) => dist(g.p, m) <= (boss ? 15 : 10))
      const engaged = range <= 24 && members.some((m) => m.aggro)
      for (const m of members) {
        m.aggro = near || engaged || (noticed && range <= 24)
      }
    }
  }
  function nearby() {
    return sites.find((s, j) => dist(s, g.p) <= (j === 3 ? TEMPLE : FIELD))
  }
  function describe() {
    const nearest = nearby()
    const warden = g.focus?.warden ? g.focus : null
    const i = nearest ? sites.indexOf(nearest) : (warden?.site ?? -1)
    if (i < 0) return null
    const name = sites[i].name
    if (g.active[i])
      return {
        kind: 'clear',
        title: name,
        detail: i === 3 ? '巨像已击败 · 可继续探索' : '风印已亮 · 此处已清除',
        count: ''
      }
    if (warden?.site === i)
      return {
        kind: 'warden',
        title: name + ' · ' + warden.name,
        detail: warden.immune ? warden.action.hint : '击败首领，点亮风印',
        count: ''
      }
    if (i === 3 && sealCount(g) < 3)
      return {
        kind: 'sealed',
        title: name + ' · 巨像封印中',
        detail: '先点亮' + missingSeals(g),
        count: sealCount(g) + ' / 3'
      }
    return {
      kind: 'fight',
      title: name + (i === 3 ? ' · 巨像苏醒' : ' · 守卫迎战'),
      detail: '按住 J 或攻击键反击 · E 施放技能',
      count: i === 3 ? '' : groups[i].filter((m) => !m.hp).length + ' / ' + groups[i].length
    }
  }
  return { rally, describe, nearby }
}

// Local flood fill is only needed when a pillar or wall blocks the direct
// approach. Cache a waypoint instead of searching every simulation tick.
export function approach(m, goal, time) {
  const pad = m.r * 0.96
  if (clearShot(m, goal, pad)) {
    m.waypoint = null
    return facing(m, goal)
  }
  if (m.waypoint && m.routeUntil > time && dist(m, m.waypoint) > 0.35) return facing(m, m.waypoint)
  const size = 65,
    mid = 32,
    unit = 0.8,
    root = mid * size + mid
  const prev = new Int16Array(size * size).fill(-1)
  const queue = new Int16Array(size * size)
  const at = (k) => ({ x: m.x + ((k % size) - mid) * unit, z: m.z + (Math.floor(k / size) - mid) * unit })
  for (const b of blocks) {
    const r = (b.r + m.r + 0.06) / unit
    const x = mid + (b.x - m.x) / unit,
      z = mid + (b.z - m.z) / unit
    if (x + r < 0 || z + r < 0 || x - r >= size || z - r >= size) continue
    for (let j = Math.max(0, Math.ceil(z - r)); j <= Math.min(size - 1, z + r); j++)
      for (let i = Math.max(0, Math.ceil(x - r)); i <= Math.min(size - 1, x + r); i++)
        if ((x - i) ** 2 + (z - j) ** 2 < r * r) prev[j * size + i] = -2
  }
  let head = 0,
    tail = 1,
    best = root,
    distance = dist(m, goal)
  queue[0] = prev[root] = root
  while (head < tail && distance > unit * 0.8) {
    const k = queue[head++]
    if (k % size === 0 || k % size === size - 1 || k < size || k >= size * (size - 1)) continue
    for (const delta of [-size, size, -1, 1]) {
      const n = k + delta
      if (prev[n] !== -1) continue
      prev[n] = k
      queue[tail++] = n
      const d = dist(at(n), goal)
      if (d < distance) {
        best = n
        distance = d
      }
    }
  }
  while (prev[best] !== root && !clearShot(m, at(best), pad)) best = prev[best]
  m.waypoint = best === root ? goal : at(best)
  m.routeUntil = time + 0.65
  return facing(m, m.waypoint)
}
