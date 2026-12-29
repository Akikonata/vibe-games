import { party } from './party.js'
import { constrain } from './space.js'

const prefix = 'windfall:hero:'
const storageKey = (index) => prefix + party[index].key
const number = (n, min, max) => Number.isFinite(n) && n >= min && n <= max
const int = (n, min, max) => Number.isInteger(n) && number(n, min, max)

// Durable IDs come from original spawn positions, not array indices. The order
// of the three dynamically spawned wardens depends on the route the player took.
export function snapshot(g) {
  const { p, cam } = g
  const lost = !p.hp
  return {
    version: 1,
    key: party[p.index].key,
    updatedAt: Date.now(),
    level: p.level,
    xp: p.xp,
    hp: lost ? p.maxHp : p.hp,
    potions: lost ? Math.max(p.potions, 2) : p.potions,
    x: lost ? 0 : p.x,
    z: lost ? 32 : p.z,
    yaw: lost ? Math.PI : p.yaw,
    camera: lost ? [0, 0.134] : [cam.yaw, cam.pitch],
    elapsed: g.elapsed,
    active: [...g.active],
    defeated: g.mobs.filter((m) => !m.hp).map((m) => m.saveId),
    opened: g.caches.flatMap((c, i) => (c.open ? [i] : []))
  }
}
function valid(s, index) {
  return (
    !!s &&
    s.version === 1 &&
    s.key === party[index].key &&
    int(s.updatedAt, 0, 8640000000000000) &&
    int(s.level, 1, 99) &&
    int(s.xp, 0, 2 * s.level) &&
    int(s.hp, 1, 120 + 15 * (s.level - 1)) &&
    int(s.potions, 0, 999) &&
    number(s.x, -70, 70) &&
    number(s.z, -70, 70) &&
    Number.isFinite(s.yaw) &&
    number(s.elapsed, 0, 1e10) &&
    Array.isArray(s.camera) &&
    s.camera.length === 2 &&
    s.camera.every(Number.isFinite) &&
    Array.isArray(s.active) &&
    s.active.length === 4 &&
    s.active.every((v) => typeof v === 'boolean') &&
    (!s.active[3] || s.active.every(Boolean)) &&
    Array.isArray(s.defeated) &&
    s.defeated.length <= 256 &&
    s.defeated.every((id) => typeof id === 'string') &&
    Array.isArray(s.opened) &&
    s.opened.every((i) => int(i, 0, 5))
  )
}

// Rebuild persistent outcomes without replaying kills, rewards or effects.
// Live enemies restart without in-flight attacks. The player has a short grace period.
export function restore(g, save, duels) {
  const { p, mobs } = g
  if (!valid(save, p.index)) return
  const { level, xp, hp, potions, x, z, yaw, elapsed, camera } = save
  Object.assign(p, {
    level,
    xp,
    hp,
    potions,
    x,
    z,
    yaw,
    maxHp: 120 + 15 * (level - 1),
    xpGoal: 2 * level + 1,
    invul: 2
  })
  constrain(p)
  Object.assign(g.cam, { yaw: camera[0], pitch: camera[1] })
  g.elapsed = elapsed
  const dead = new Set(save.defeated)
  for (let i = 0; i < 3; i++) {
    if (mobs.some((m) => m.site === i && !dead.has(m.saveId))) continue
    duels.spawn(i, true)
  }
  for (const m of mobs) {
    if (!dead.has(m.saveId) || m.boss) continue
    m.hp = 0
    m.dead = 2
    m.model.group.visible = false
    if (m.warden) g.active[m.site] = true
  }
  const boss = mobs.find((m) => m.boss)
  if (g.active.slice(0, 3).every(Boolean) && dead.has(boss.saveId)) {
    boss.hp = 0
    boss.dead = 2
    boss.model.group.visible = false
    g.active[3] = g.won = true
  }
  g.kills = mobs.filter((m) => !m.hp).length
  g.caches.forEach((c, i) => {
    c.open = save.opened.includes(i)
    c.group.visible = !c.open
  })
}

// When storage is blocked, keep each slot playable for this tab's lifetime.
// A newer save from another tab (or an unreadable save) must never be silently replaced.
export function saveSlots(storage) {
  const known = new Map(),
    temporary = new Map()
  const local = () => storage ?? window.localStorage
  let message = ''
  function read(index) {
    const key = storageKey(index)
    let raw
    let blocked = false
    try {
      raw = local().getItem(key)
    } catch {
      blocked = true
      raw = known.get(key) ?? null
    }
    if (known.has(key) && raw !== known.get(key)) temporary.delete(key)
    known.set(key, raw)
    if (temporary.has(key)) return { save: temporary.get(key), temporary: true }
    if (raw === null) return { save: null, temporary: blocked }
    try {
      const save = JSON.parse(raw)
      if (valid(save, index)) return { save, temporary: blocked }
    } catch {}
    return { save: null, problem: '存档损坏或版本不兼容' }
  }
  function write(g) {
    const index = g.p.index,
      key = storageKey(index)
    if (!known.has(key) && read(index).problem) return false
    const data = snapshot(g)
    const raw = JSON.stringify(data)
    try {
      const before = local().getItem(key)
      if (before !== known.get(key)) {
        message = '另一标签页已更改此存档，本局未覆盖它'
        return false
      }
      if (before !== null && !temporary.has(key)) {
        let previous
        try {
          previous = JSON.parse(before)
        } catch {}
        if (!valid(previous, index)) {
          message = '旧存档无法读取，已停止自动保存'
          return false
        }
      }
      local().setItem(key, raw)
      known.set(key, raw)
      temporary.delete(key)
      message = ''
      return true
    } catch {
      temporary.set(key, data)
      message = '浏览器无法保存，进度仅保留到本页关闭或刷新'
      return false
    }
  }
  function remove(index) {
    const key = storageKey(index)
    try {
      if (local().getItem(key) !== known.get(key)) {
        message = '存档已变更，请重新确认'
        return false
      }
      local().removeItem(key)
    } catch {
      if (!temporary.has(key) || known.get(key) != null) {
        message = '浏览器拒绝重置存档'
        return false
      }
    }
    temporary.delete(key)
    known.set(key, null)
    message = ''
    return true
  }
  return {
    read,
    write,
    remove,
    get message() {
      return message
    }
  }
}
