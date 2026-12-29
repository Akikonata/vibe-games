import { wardens } from './wardens.js'
import { approach } from './guards.js'
import { sites } from './land.js'
import { dist, ground, facing, turn, move, constrain, clearShot, reach } from './space.js'
import { huntEffects } from './hunt-fx.js'
import { wardenFX } from './warden-fx.js'

const { min, max, abs, cos, sin, PI } = Math
const point = ({ x, z }) => ({ x, z })
const specs = Object.keys(wardens)

// Each fight owns its hazards. A phase change, a retreat, or a kill clears
// that fight's warnings, projectiles and queued follow-ups together.
export function createDuels(scene, g, fx, sfx, ui, damage, monster) {
  const { p } = g
  const art = wardenFX(scene, fx)
  const { circle } = huntEffects(scene)
  const bySite = []
  function field(m, view, duration, tick) {
    m.fields.push({ view, duration, tick, time: 0 })
  }
  function advance(m, dt) {
    for (let i = m.fields.length - 1; i >= 0; i--) {
      const f = m.fields[i]
      const u = min(1, (f.time += dt) / f.duration)
      const done = f.tick?.(u, dt)
      f.view.update(u)
      if (done || u >= 1) {
        f.view.remove()
        m.fields.splice(i, 1)
      }
    }
  }
  function cancel(m) {
    for (const f of m.fields) f.view.remove()
    m.fields.length = 0
    m.action?.warning?.remove()
    m.aura?.remove()
    m.aura = m.action = m.waypoint = null
    m.immune = m.phasing = false
    m.round = 0
    m.cd = 0.35
    m.model.group.scale.setScalar(m.scale)
  }
  function reset() {
    for (const m of bySite) {
      if (!m?.hp) continue
      cancel(m)
      m.stage = 1
    }
  }
  function begin(m, kind, label, hint, move, impact, duration, spec = {}) {
    m.action = { kind, label, hint, move, time: 0, impact, duration, fired: false, ...spec }
    m.model.play(move, duration, ++m.count)
    if (impact) sfx('warning')
  }
  function awaken(m, stage) {
    cancel(m)
    m.stage = stage
    m.immune = m.aggro = true
    m.yaw = facing(m, p)
    m.aura = art.aura(m)
    const arrival = stage === 1
    const duration = arrival ? 1.15 : 1.1
    const label = arrival ? '首领现身' : '二阶段觉醒'
    begin(
      m,
      arrival ? 'spawn' : 'shift',
      label,
      '暂时无敌 · 拉开距离',
      arrival ? 'awaken' : 'roar',
      0,
      duration
    )
    field(m, art.summon(m), duration)
    fx.bits(m.x, ground(m), m.z, m.tint, 44, 1.9, true)
    fx.ring(m, 5, m.tint, 0.83)
    sfx('awaken')
    ui.notice(m.name + ' · ' + (arrival ? '击败首领，点亮风印' : '二阶段觉醒'))
  }
  function spawn(i, restored = false) {
    if (bySite[i]) return
    const { x, z } = sites[i]
    const m = monster(specs[i], x, z - 2.35, i)
    m.warden = true
    m.fields = []
    bySite[i] = m
    if (restored) {
      m.stage = 1
      m.round = 0
    } else awaken(m, 1)
  }
  function burst(m, at, radius, sound) {
    fx.flash(at.x, ground(at) + 0.65, at.z, m.tint, 3.9)
    fx.bits(at.x, ground(at) + 0.35, at.z, m.tint, 25, 1.12)
    fx.ring(at, radius, m.tint, 0.34)
    if (dist(at, p) < 8) g.shake = max(g.shake, 0.15)
    sfx(sound)
  }
  function fan(m) {
    const count = m.stage === 2 ? 4 : 2
    const angle = m.yaw,
      start = point(m)
    begin(m, 'fan', count === 2 ? '霜羽散射' : '霜羽齐射', '起跳或从冰羽间穿过', 'frostCast', 0.77, 1.26, {
      fire() {
        burst(m, m, 2.45, 'icicle')
        for (let i = -count; i <= count; i++) {
          const yaw = angle + i * (count === 2 ? 0.32 : 0.24)
          const pos = point(m),
            length = reach(m, yaw, 21, 0.16)
          const speed = count === 2 ? 9.2 : 11.1
          field(m, art.shard(pos, yaw), max(0.01, length / speed), (u) => {
            pos.x = start.x + sin(yaw) * length * u
            pos.z = start.z + cos(yaw) * length * u
            if (dist(p, pos) < 0.62 && p.jumpY < 1.15 && clearShot(pos, p)) {
              damage(16, pos)
              return true
            }
          })
        }
      }
    })
  }

  // Each follow-up snapshots a new position. Circles never chase the player
  // after they appear, and stepping out is always possible at walking speed.
  function spikes(m, ice) {
    const r = ice ? 2.42 : 2.15
    const delay = ice ? 0.91 : 0.81
    const count = ice ? 2 : 3
    function mark() {
      const at = point(p)
      field(m, circle(at, r, ice ? 0x299dff : 0xff8727), delay, (u) => {
        if (u < 1) return
        field(m, ice ? art.ice(at, r) : art.roots(at, r), 0.79)
        burst(m, at, r, ice ? 'icicle' : 'quake')
        if (dist(at, p) < r && clearShot(at, p)) damage(ice ? 21 : 17, at)
      })
    }
    let made = 1
    mark()
    begin(
      m,
      ice ? 'ice' : 'roots',
      ice ? '追霜冰狱' : '棘林追猎',
      ice ? '连续走出两个蓝圈' : '不停移动 · 躲开三次藤刺',
      ice ? 'blizzard' : 'uproot',
      delay,
      delay + (count - 1) * 0.78 + 0.26,
      {
        tick(t) {
          if (made < count && t >= made * 0.78) {
            made++
            mark()
          }
        }
      }
    )
  }
  function wave(m) {
    const at = point(m),
      twice = m.stage === 2
    function send() {
      const range = 13
      let crossed = false
      burst(m, at, 3, 'quake')
      field(m, art.wave(at, range), 1.58, (u) => {
        if (!crossed && abs(dist(p, at) - range * u) < 0.5) {
          crossed = true
          if (p.jumpY < 0.69 && clearShot(at, p)) damage(21, at)
        }
      })
    }
    let follow = twice
    begin(
      m,
      'wave',
      twice ? '双生年轮' : '震地年轮',
      twice ? '连续起跳两次' : '迎着地波起跳',
      'slam',
      0.92,
      twice ? 2.38 : 1.51,
      {
        warning: circle(at, 2.6, 0xc9ef41),
        fire: send,
        tick(t) {
          if (follow && t >= 1.98) {
            follow = false
            send()
          }
        }
      }
    )
  }
  function charge(m, back) {
    const at = point(m),
      yaw = m.yaw
    const len = reach(m, yaw, min(14.5, dist(p, m) + 3.1), m.r)
    if (len < 0.65) return slice(m)
    const impact = back ? 0.62 : 0.91
    const travel = len / (back ? 22 : 18)
    let struck = false
    begin(
      m,
      back ? 'return' : 'dash',
      back ? '回风追斩' : '裂风突进',
      back ? '再次侧闪' : '横移离开冲锋线',
      'guard',
      impact,
      impact + travel + 0.24,
      {
        warning: art.lane(at, yaw, len, 2.56),
        fire() {
          m.phasing = true
          m.model.play('sprint')
          sfx('gust')
        },
        tick(t) {
          if (!m.phasing) return
          const u = min(1, (t - impact) / travel)
          m.x = at.x + sin(yaw) * len * u
          m.z = at.z + cos(yaw) * len * u
          fx.bits(m.x, ground(m) + 0.49, m.z, m.tint, 3)
          if (!struck && dist(m, p) < 1.28 && clearShot(m, p)) {
            struck = true
            damage(back ? 22 : 18, m)
          }
          if (u === 1) {
            m.phasing = false
            m.model.play('guard')
            burst(m, m, 1.3, 'dash')
          }
        }
      }
    )
  }
  function slice(m) {
    const at = point(m),
      r = m.stage === 1 ? 3.75 : 5.15
    begin(m, 'slice', '风刃旋涡', '离开紫圈或翻滚', 'cyclone', 0.81, 1.39, {
      warning: circle(at, r, 0xc079ff),
      fire() {
        field(m, art.slice(at, r), 0.58)
        burst(m, at, r, 'gust')
        if (dist(at, p) < r && clearShot(at, p)) damage(23, m)
      }
    })
  }

  function attack(m, d) {
    const second = m.stage === 2,
      n = m.round++
    m.yaw = facing(m, p)
    if (m.key === 'rime') {
      if (second && n % 2 === 0) spikes(m, true)
      else fan(m)
    } else if (m.key === 'root') {
      if (second && n % 2 === 0) spikes(m, false)
      else wave(m)
    } else if (second) {
      if (n % 3 === 2) slice(m)
      else charge(m, n % 3 === 1)
    } else if (n % 2 && d < 4.6) slice(m)
    else charge(m, false)
  }

  function enemy(m, dt, d) {
    const range = dist(p, sites[m.site])
    if (range > 26) {
      if (m.aggro) {
        cancel(m)
        Object.assign(m, m.home, { aggro: false })
      }
      return 'lurk'
    }
    if (!m.aggro && range > 16 && d > 14) return 'lurk'
    m.aggro = true
    if (!m.aura) m.aura = art.aura(m)
    advance(m, dt)
    const a = m.action
    let idle = null
    if (a) {
      a.time += dt
      if (a.kind === 'spawn') m.model.group.scale.setScalar(m.scale * min(1, 0.16 + a.time * 1.56))
      if (a.impact && !a.fired) {
        a.warning?.update(min(1, a.time / a.impact))
        if (a.time >= a.impact) {
          a.fired = true
          a.warning?.remove()
          a.warning = null
          a.fire?.()
        }
      }
      a.tick?.(a.time)
      if (a.time >= a.duration) {
        m.immune = false
        m.action = null
        m.cd = a.kind === 'dash' && m.stage === 2 ? 0.07 : a.impact ? 0.44 : 0.08
      }
    } else {
      m.cd -= dt
      const inSight = clearShot(m, p, m.key === 'gale' ? m.r * 0.95 : 0)
      const reach = m.key === 'root' ? 11.5 : m.key === 'rime' ? 16 : 11
      if (d < reach && inSight && m.cd <= 0) attack(m, d)
      else {
        const yaw = approach(m, p, g.time)
        m.yaw = turn(m.yaw, facing(m, p), dt * 8)
        if (!inSight || d >= reach || (m.key !== 'rime' && d > 3.25)) {
          m.yaw = turn(m.yaw, yaw, dt * 16)
          move(m, yaw, dt * m.speed)
          constrain(m)
          idle = 'walk'
        } else if (m.key === 'rime' && !m.immune && d < 5.9) {
          move(m, m.yaw + PI, dt * 2.45)
          constrain(m)
          idle = 'magic_idle'
        } else idle = 'guard'
      }
    }
    m.aura.update((g.time % 4) / 4)
    return idle
  }
  function focus() {
    let nearest = null
    for (const m of bySite) if (m?.aggro && m.hp && (!nearest || dist(p, m) < dist(p, nearest))) nearest = m
    return nearest
  }
  return { spawn, awaken, enemy, cancel, reset, focus }
}
