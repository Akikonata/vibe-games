import { dist, facing, turn, ground, move, constrain, clearShot } from './space.js'
import { blocks, radius } from './land.js'
import { huntEffects } from './hunt-fx.js'

const { sin, cos, min, max, abs, sqrt, PI } = Math
const clamp = (t) => min(1, max(0, t))
const point = (a, yaw = 0, d = 0) => ({ x: a.x + d * sin(yaw), z: a.z + d * cos(yaw) })
function along(m, start, end, u) {
  m.x = start.x + (end.x - start.x) * u
  m.z = start.z + (end.z - start.z) * u
}

// Stop the dash or ray at the first trunk, pillar or rock, including the attack's width.
function reach(a, yaw, distance, pad) {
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

export function createHunt(scene, g, fx, sfx, ui, damage) {
  const { p, mobs } = g
  const art = huntEffects(scene)
  const fields = []
  // Projectiles and ground effects may outlive their cast. The owning monster's
  // death or a retry ends them immediately, including their visual resources.
  function field(owner, view, duration, tick) {
    fields.push({ owner, view, duration, tick, time: 0 })
  }
  function dispose(i) {
    fields[i].view.remove()
    fields.splice(i, 1)
  }
  function step(dt) {
    for (let i = fields.length - 1; i >= 0; --i) {
      const f = fields[i]
      f.time += dt
      const u = clamp(f.time / f.duration)
      const done = f.tick(u, dt, f.time)
      f.view.update(u)
      if (done || u >= 1) dispose(i)
    }
  }
  function finish(m) {
    m.action?.warning?.remove()
    m.action?.trail?.remove()
    m.lift = 0
    m.phasing = false
    m.action = null
  }
  function cancel(m) {
    finish(m)
    for (let i = fields.length - 1; i >= 0; i--) if (fields[i].owner === m) dispose(i)
  }
  function reset() {
    for (const m of mobs)
      if (m.skill) {
        cancel(m)
        m.round = 0
        m.rest = 0
      }
  }
  function burst(a, color, r, shake = 0.12) {
    sfx('slash')
    fx.ring(a, r, color, 0.37)
    fx.bits(a.x, ground(a) + 0.26, a.z, color, 25, 1.3)
    fx.flash(a.x, ground(a) + 0.64, a.z, color, 4)
    if (dist(a, p) < 8) g.shake = max(g.shake, shake)
  }

  function charge(m) {
    const start = point(m),
      len = reach(m, m.yaw, 11, m.r)
    const end = point(m, m.yaw, len)
    let hit = false,
      stopped = false
    return {
      impact: 0.86,
      duration: 1.98,
      warning: art.lane(start, end, 2.28, m.color),
      tick(t, dt, fire) {
        if (fire) {
          m.phasing = true
          m.model.play('run')
          sfx('dash')
        }
        if (t < 0.86 || stopped) return
        const u = clamp(((t - 0.86) * 19) / max(0.05, len))
        along(m, start, end, u)
        fx.bits(m.x, ground(m), m.z, m.color, 2, 0.75)
        if (!hit && dist(m, p) < 1.14 && clearShot(m, p)) {
          hit = true
          if (damage(m.attack, m)) move(p, m.yaw, 0.88)
        }
        if (u === 1) {
          stopped = true
          m.phasing = false
          m.model.play('hit', 0.55, ++m.count)
          burst(m, m.color, 1.55)
        }
      }
    }
  }
  function volley(m) {
    return {
      impact: 0.68,
      duration: 1.19,
      tick(t, dt, fire) {
        if (!fire) return
        sfx('dash')
        for (let i = -2; i <= 2; i++) {
          const b = point(m),
            angle = m.yaw + i * 0.265
          const speed = 8.5,
            life = reach(b, angle, 15, 0.1) / speed
          if (!life) continue
          field(m, art.bolt(b, m.color), life, (u, dt) => {
            move(b, angle, dt * speed)
            const hit = dist(b, p) < 0.62 && p.jumpY < 1.16
            if (hit) damage(m.attack, b)
            if (hit || u >= 1) fx.bits(b.x, ground(b) + 1, b.z, m.color, 8)
            return hit
          })
        }
      }
    }
  }
  function shockwave(m) {
    const origin = point(m)
    return {
      impact: 0.92,
      duration: 1.64,
      warning: art.circle(origin, 1.76, m.color),
      tick(t, dt, fire) {
        if (!fire) return
        burst(origin, m.color, 1.8)
        let touched = false
        field(m, art.wave(origin, 10, m.color), 1.28, (u) => {
          if (!touched && abs(dist(p, origin) - u * 10) < 0.58 && p.jumpY < 0.68 && clearShot(origin, p)) {
            touched = true
            damage(m.attack, origin)
          }
        })
      }
    }
  }
  function spores(m) {
    const spot = point(p),
      r = 3.05
    return {
      impact: 0.84,
      duration: 1.24,
      warning: art.circle(spot, r, m.color),
      tick(t, dt, fire) {
        if (!fire) return
        let next = 0
        burst(spot, m.color, r, 0)
        field(m, art.cloud(spot, r, m.color), 4, (u, dt, age) => {
          if (age >= next && dist(p, spot) <= r && p.jumpY < 1.15 && clearShot(spot, p)) {
            next = age + 0.88
            damage(m.attack, spot)
          }
        })
      }
    }
  }
  function pounce(m) {
    const start = point(m),
      end = { ...point(p), r: m.r }
    constrain(end)
    return {
      impact: 1.05,
      duration: 1.5,
      warning: art.circle(end, 2.45, m.color),
      tick(t, dt, fire) {
        if (t < 0.27 || (t > 1.05 && !fire)) return
        const u = clamp((t - 0.27) / 0.78)
        m.phasing = !fire
        along(m, start, end, u)
        m.lift = 3.36 * 4 * u * (1 - u)
        if (fire) {
          m.lift = 0
          burst(end, m.color, 2.45, 0.22)
          if (dist(end, p) <= 2.45 && p.jumpY < 0.88 && clearShot(end, p)) damage(m.attack, start)
        }
      }
    }
  }
  function flurry(m) {
    let n = 0
    const beats = [0.43, 0.86, 1.42]
    return {
      impact: beats[0],
      duration: 1.99,
      tick(t, dt) {
        if (n === 3) return
        const left = beats[n] - t
        // Commit to the last punch early so stepping around it is a viable counter.
        if (n < 2 && left > 0.13) m.yaw = turn(m.yaw, facing(m, p), dt * 7)
        if (left < 0.21 && dist(m, p) > 1.15) {
          move(m, m.yaw, 3.4 * dt)
          constrain(m)
        }
        if (left > 0) return
        const last = n === 2,
          r = last ? 3.05 : 2.55
        fx.arc(m, r, m.color, n === 1 ? -0.31 : 0.32, n === 1 ? -1 : 1)
        sfx('slash')
        if (dist(m, p) < r && cos(m.yaw - facing(m, p)) > 0.33 && clearShot(m, p) && p.jumpY < 1.18)
          damage(m.attack + (last ? 6 : 0), m)
        n++
      }
    }
  }
  function patient(m) {
    return mobs
      .filter((a) => a !== m && !a.boss && a.hp > 0 && a.hp < a.maxHp && dist(a, m) <= 11 && clearShot(a, m))
      .sort((a, b) => a.hp / a.maxHp - b.hp / b.maxHp)[0]
  }
  function siphon(m) {
    const ally = patient(m)
    const target = ally || p,
      tint = ally ? m.color : 0xf468ae
    m.yaw = facing(m, target)
    return {
      move: ally ? 'heal' : 'cast',
      label: ally ? '续命 · 可打断' : '汲魂 · 可打断',
      interruptible: true,
      impact: 1.27,
      duration: 1.66,
      warning: art.ray(m, target, tint),
      tick(t, dt, fire) {
        if (!fire || !target.hp || dist(m, target) > 11 || !clearShot(m, target)) return
        const recipient = ally || m
        if (!ally && !damage(m.attack, m)) return
        const amount = min(ally ? 37 : 19, recipient.maxHp - recipient.hp)
        if (amount <= 0) return
        recipient.hp += amount
        ui.number(recipient, '+' + amount, 'heal')
        fx.bits(recipient.x, ground(recipient), recipient.z, m.color, 32, 1, true)
        sfx('heal')
      }
    }
  }
  function rain(m) {
    let marks = 0
    return {
      impact: 0.45,
      duration: 2.05,
      tick(t) {
        if (marks >= 3 || t < 0.45 + marks * 0.65) return
        marks++
        const aim = point(p)
        field(m, art.meteor(aim, 1.96, m.color), 0.89, (u) => {
          if (u < 1) return
          burst(aim, m.color, 2.08, 0.18)
          if (dist(p, aim) < 1.96 && clearShot(aim, p)) damage(m.attack, aim)
        })
      }
    }
  }
  function ambush(m) {
    const target = point(p),
      back = { ...point(p, p.yaw, -1.66), r: m.r }
    constrain(back)
    let warped = false
    return {
      impact: 1.04,
      duration: 1.56,
      warning: art.circle(target, 1.55, m.color),
      tick(t, dt, fire) {
        if (!warped && t >= 0.38) {
          warped = true
          sfx('dash')
          fx.bits(m.x, ground(m) + 0.63, m.z, m.color, 32)
          m.x = back.x
          m.z = back.z
          m.yaw = facing(m, target)
          fx.flash(m.x, ground(m) + 1.1, m.z, m.color)
          fx.bits(m.x, ground(m) + 0.63, m.z, m.color, 30)
          m.model.play('stab', 1.12, ++m.count)
        }
        if (fire) {
          fx.arc(m, 2.35, m.color, -0.8)
          sfx('slash')
          if (dist(p, target) <= 1.55 && dist(m, p) < 3.25 && clearShot(m, p)) damage(m.attack, m)
        }
      }
    }
  }
  function sweep(m) {
    const sign = m.round % 2 ? 1 : -1
    const start = m.yaw - sign * 0.82
    const b = point(m, start, reach(m, start, 13, 0))
    let struck = false
    m.yaw = start
    return {
      impact: 0.81,
      duration: 2.66,
      warning: art.lane(m, b, 1.02, m.color),
      tick(t, dt, fire, a) {
        if (fire) {
          a.trail = art.ray(m, b, m.color)
          sfx('skill')
        }
        if (!a.trail) return
        const u = clamp((t - 0.81) / 1.49)
        m.yaw = start + sign * u * 1.64
        const length = reach(m, m.yaw, 13, 0)
        Object.assign(b, point(m, m.yaw, length))
        a.trail.update(u)
        const dx = p.x - m.x,
          dz = p.z - m.z
        const depth = dx * sin(m.yaw) + dz * cos(m.yaw)
        if (
          !struck &&
          depth > 0 &&
          depth < length &&
          abs(dx * cos(m.yaw) - dz * sin(m.yaw)) < 0.57 &&
          p.jumpY < 1.3
        ) {
          struck = true
          damage(m.attack, m)
        }
        if (u >= 1) {
          a.trail.remove()
          a.trail = null
        }
      }
    }
  }
  const attacks = {
    bull: charge,
    wing: volley,
    frost: shockwave,
    spore: spores,
    frog: pounce,
    brawl: flurry,
    hex: siphon,
    ember: rain,
    shade: ambush,
    prism: sweep
  }

  function begin(m) {
    m.yaw = facing(m, p)
    m.round = (m.round || 0) + 1
    const a = (m.action = { move: m.move, label: m.skill, time: 0, fired: false, ...attacks[m.key](m) })
    m.model.play(a.move, a.duration, ++m.count)
    sfx('warning')
  }
  function advance(m, dt) {
    const a = m.action
    a.time += dt
    const fire = !a.fired && a.time >= a.impact
    if (fire) {
      a.fired = true
      a.warning?.remove()
      a.warning = null
    }
    a.warning?.update(a.time / a.impact)
    a.tick?.(a.time, dt, fire, a)
    if (a.time >= a.duration) {
      if (a.move !== 'hit') {
        m.cd = m.cooldown
        m.rest = m.key === 'frog' || m.key === 'bull' ? 0.56 : 0.16
      }
      finish(m)
    }
    return null
  }
  // Try small detours around trunks instead of walking in place at the edge of a tree.
  function travel(m, yaw, dt, speed = 1, look = yaw) {
    const ds = m.speed * speed * (m.chill ? 0.45 : 1) * dt
    m.yaw = turn(m.yaw, look, dt * 8)
    const start = point(m)
    move(m, yaw, ds)
    constrain(m)
    if (dist(start, m) < ds * 0.38) {
      move(m, yaw + (m.id % 2 ? 1 : -1) * PI * 0.47, ds)
      constrain(m)
    }
    return speed * m.speed > 3.2 ? 'run' : 'walk'
  }
  function tactics(m, d, dt, visible) {
    const aim = facing(m, p),
      side = (m.round || 0) % 2 ? 1 : -1
    const via = (offset, speed = 1) => travel(m, aim + offset, dt, speed, aim)
    if (m.rest > 0) return 'guard'
    if (!visible) return via(0)
    switch (m.key) {
      case 'bull':
        // Turn in place after a miss, then make space for a second run.
        if (d < 5 && m.cd > 0.25) return via(PI, 0.75)
        break
      case 'wing':
        return via(side * (d < 6 ? 2.42 : d < 9 ? 1.54 : 0.54))
      case 'spore':
        if (d < 5) return via(PI + side * 0.34, 0.72)
        break
      case 'frog':
        if (d < 4 && m.cd > 0) return via(PI * 0.78 * side)
        break
      case 'brawl':
        return via(d > 3 ? 0 : side * 1.6, d > 3 ? 1 : 0.64)
      case 'hex': {
        const ally = patient(m)
        if (ally && dist(ally, m) > 6) return travel(m, facing(m, ally), dt)
        if (d < 5.5) return via(PI)
        break
      }
      case 'ember':
        if (d < 6) return via(side * 2.32)
        if (d < 9) return via(side * 1.57, 0.72)
        break
      case 'shade':
        return via(side * (d < 5 ? 1.94 : 0.89), 1.1)
      case 'frost':
        if (d > 2.4) return via(0)
        break
      case 'prism':
        if (d < 5) return via(PI, 0.78)
        break
    }
    if (d > m.reach * 0.82) return via(0)
    m.yaw = turn(m.yaw, aim, dt * 6)
    return 'guard'
  }

  function enemy(m, dt, d) {
    m.cd -= dt
    m.rest = max(0, (m.rest || 0) - dt)
    if (m.action) return advance(m, dt)
    const home = dist(m, m.home)
    if (m.aggro && (d > 19 || home > 18)) m.aggro = false
    const visible = d <= 19 && clearShot(m, p)
    if (g.started && d < m.alert && home < 16 && visible) m.aggro = true
    if (!m.aggro) {
      if (home > 0.36) return travel(m, facing(m, m.home), dt, 0.84)
      m.yaw = turn(m.yaw, sin(g.time * 0.63 + m.id) * 0.94 + facing(m, { x: 0, z: 26 }), dt * 2.1)
      return m.key === 'shade' || m.key === 'brawl' ? 'guard' : 'idle'
    }
    if (visible && !m.chill && m.cd <= 0 && d <= m.reach) {
      begin(m)
      return null
    }
    return tactics(m, d, dt, visible)
  }
  return { enemy, step, reset, cancel }
}
