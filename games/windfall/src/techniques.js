import { dist, facing, ground, constrain, move, clearShot } from './space.js'
import { heroEffects } from './hero-fx.js'
import { blocks } from './land.js'

const { max, min, cos } = Math
const point = (o) => ({ x: o.x, z: o.z })
const NOVA = 4.3
const arrows = [
  { move: 'shooting_arrow', range: 18, duration: 0.68, impact: 0.435, dmg: 33, pace: 4.25 },
  { move: 'bow_overdraw', range: 22, duration: 1.08, impact: 0.8, dmg: 104, pace: 2.3, power: true }
]
const magic = [
  { move: 'fireball', range: 14, duration: 0.87, impact: 0.52, dmg: 39, pace: 1.9 },
  { move: 'magic_2h_blast', range: 15, duration: 1.19, impact: 0.61, dmg: 40, pace: 0, power: true }
]
const knives = [
  { move: 'thrust_slash', duration: 0.34, impact: 0.11, dmg: 19 },
  { move: 'backhand', duration: 0.32, impact: 0.135, dmg: 17 },
  { move: 'stab', duration: 0.45, impact: 0.19, dmg: 32 }
]
const ambush = { move: 'stab', duration: 0.59, impact: 0.25, dmg: 52, power: true }

export function technique(key, power, combo) {
  if (key === 'archer') return arrows[Number(power)]
  if (key === 'mage') return magic[Number(power)]
  if (key === 'rogue') return power ? ambush : knives[combo]
  return null
}

// Outgoing attacks retain their base damage, color and caster at
// release, including those still in flight when a different hero tags in.
export function techniques(scene, g, fx, sfx, hit, targetable) {
  const { p, mobs } = g
  const art = heroEffects(scene),
    active = []
  function remove(i) {
    active[i].view.remove()
    active.splice(i, 1)
  }
  function reset() {
    while (active.length) remove(active.length - 1)
  }
  function step(dt) {
    art.step(dt)
    for (let i = active.length - 1; i >= 0; i--) {
      if (active[i].tick(dt)) remove(i)
    }
  }

  function explode(center, a, radius, color, heavy) {
    sfx(heavy ? 'nova' : 'ignite')
    fx.ring(center, radius, color, 0.36)
    fx.bits(center.x, ground(center) + 0.5, center.z, color, 26, 1.22)
    fx.flash(center.x, ground(center) + 1, center.z, color, 5)
    for (const m of mobs) {
      if (!targetable(m) || m.lift > 1.35 || dist(m, center) > radius + m.r || !clearShot(center, m)) continue
      hit(m, a.dmg, color, heavy, center)
    }
  }
  function stars(a) {
    const center = point(p)
    const range = a.target?.hp ? min(a.range, dist(p, a.target)) : 6.5
    // Empty-space casts stop before the first obstacle as well.
    for (let i = 0; i < range; i += 0.2) {
      const next = point(center)
      move(next, p.yaw, min(range - i, 0.2))
      if (blocks.some((o) => dist(next, o) < o.r)) break
      Object.assign(center, next)
    }
    const view = art.stars(center, NOVA)
    let age = 0,
      pulse = 0
    active.push({
      view,
      tick(dt) {
        const u = min(1, (age += dt) / 1.8)
        view.update(u)
        if (pulse < 3 && u >= 0.2 + 0.31 * pulse) {
          pulse++
          explode(center, a, NOVA, a.color, true)
        }
        return u >= 1
      }
    })
  }

  function shoot(a) {
    const flame = a.key === 'mage'
    const speed = flame ? 15.8 : a.power ? 36 : 26
    const pierce = !flame && a.power
    const view = flame ? art.fireball() : art.arrow(pierce)
    const origin = point(p),
      shot = point(p),
      muzzle = p.model.muzzle()
    const yaw = p.yaw,
      struck = new Set()
    const tint = flame ? 0xff9637 : a.color
    sfx(flame ? 'flame' : pierce ? 'pierce' : 'bow')
    fx.flash(muzzle.x, muzzle.y, muzzle.z, tint, pierce ? 3.8 : 1.74)
    let age = 0
    active.push({
      view,
      tick(dt) {
        age += dt
        // Sweep from the player, even if the bow or staff tip extends past a
        // close target. The rendered shot starts at the animated weapon tip.
        let done = false
        const steps = Math.ceil((speed * dt) / 0.16)
        for (let i = 0; i < steps && !done; i++) {
          const prev = point(shot)
          move(shot, yaw, (speed * dt) / steps)
          if (blocks.some((o) => dist(o, shot) < o.r)) {
            Object.assign(shot, prev)
            done = true
            break
          }
          for (const m of mobs) {
            if (!targetable(m) || struck.has(m) || m.lift > 1.35) continue
            if (dist(m, shot) > m.r + (flame ? 0.43 : pierce ? 0.59 : 0.24)) continue
            if (!clearShot(prev, m)) continue
            struck.add(m)
            if (!flame) hit(m, a.dmg, tint, pierce, origin)
            if (!pierce) {
              done = true
              break
            }
          }
          if (speed * age >= a.range) done = true
        }
        const mix = max(0, 1 - age / 0.14)
        const y = ground(shot) + 1.02
        view.update(
          shot.x + (muzzle.x - origin.x) * mix,
          y + (muzzle.y - y) * mix,
          shot.z + (muzzle.z - origin.z) * mix,
          yaw,
          age
        )
        if (done && flame) explode(shot, a, 2.65, tint, false)
        if (done && !flame) fx.bits(shot.x, y, shot.z, tint, 8)
        return done
      }
    })
  }
  function blink(a) {
    const m = a.target,
      start = point(p)
    const end = { ...point(p), r: p.r }
    if (m && targetable(m) && dist(m, p) <= 8.7 && clearShot(m, p)) {
      Object.assign(end, point(m))
      move(end, m.yaw, -(m.r + 0.74))
      constrain(end)
    } else move(end, p.yaw, 4.75)
    // Travel only through clear space, even when the desired backstab point
    // lies on the opposite side of an archway or column.
    const angle = facing(p, end),
      len = min(10, dist(p, end))
    for (let d = 0; d < len; d += 0.15) {
      const next = point(p)
      move(next, angle, min(0.15, len - d))
      if (blocks.some((o) => dist(o, next) < o.r + p.r - 0.002)) break
      Object.assign(p, next)
    }
    constrain(p)
    if (m?.hp) p.yaw = facing(p, m)
    art.blink(start, point(p), p.model)
    sfx('blink')
  }
  function cut(a) {
    if (a.power) blink(a)
    const r = a.power ? 2.95 : 2.09
    fx.arc(p, r, a.color, -0.56, -1)
    if (a.power || a.move === 'stab') fx.arc(p, r, 0xffdeeb, 0.57)
    sfx('slash')
    for (const m of mobs) {
      if (!targetable(m) || m.lift > 1.25 || dist(p, m) > r + m.r || !clearShot(p, m)) continue
      if (cos(p.yaw - facing(p, m)) < 0.12) continue
      const back = cos(m.yaw - facing(m, p)) < -0.42
      if (back) fx.flash(m.x, ground(m) + 1.2, m.z, 0xff57be, 4.9)
      hit(m, a.dmg * (back ? 2 : 1), a.color, back || a.power, p)
    }
  }
  function release(a) {
    if (a.key === 'rogue') cut(a)
    else if (a.key === 'mage' && a.power) stars(a)
    else shoot(a)
  }
  return { release, reset, step }
}
