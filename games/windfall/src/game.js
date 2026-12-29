import { party } from './party.js'
import { technique, techniques } from './techniques.js'
import { actor } from './actors.js'
import { effects, makeCache } from './fx.js'
import { height, blocks, sites, radius } from './land.js'
import { dist, facing, turn, ground, move, constrain, clearShot } from './space.js'
import { beasts } from './bestiary.js'
import { createHunt } from './hunt.js'
import { sentries, approach, missingSeals } from './guards.js'
import { wardens } from './wardens.js'
import { createDuels } from './duels.js'

const { min, max, sin, cos, hypot, atan2, PI } = Math
const classes = {
  ...beasts,
  ...wardens,
  imp: { name: '荒原地精', hp: 66, r: 0.4, scale: 0.95, speed: 3.1, reach: 1.92, attack: 10 },
  elder: { name: '枯枝树灵', hp: 138, r: 0.57, scale: 1.45, speed: 2, reach: 2.45, attack: 15 },
  magma: { name: '焚日巨像', hp: 760, r: 1.1, scale: 2.43, speed: 2.6, reach: 3.75, attack: 24 }
}
const combo = [
  { move: 'slash', duration: 0.51, impact: 0.155, dmg: 25, angle: 0.33 },
  { move: 'backhand', duration: 0.53, impact: 0.237, dmg: 32, angle: -0.48 },
  { move: 'spin', duration: 0.75, impact: 0.426, dmg: 53, angle: 0.14, wide: true }
]
const power = { move: 'spin', duration: 0.84, impact: 0.39, dmg: 82, wide: true, power: true }
const idleInput = { x: 0, y: 0 }
export function createGame(scene, sound, ui) {
  const fx = effects(scene),
    mobs = [],
    bolts = []
  const heroes = party.map(({ key }) => actor(scene, key))
  const p = {
    x: 0,
    z: 32,
    yaw: PI,
    hp: 120,
    maxHp: 120,
    r: 0.38,
    level: 1,
    xp: 0,
    xpGoal: 3,
    potions: 3,
    stamina: 100,
    dash: 0,
    skill: 0,
    cooldowns: party.map(() => 0),
    hurt: 0,
    invul: 0,
    swap: 0,
    combat: 0,
    jumpY: 0,
    attack: 0,
    index: 0,
    model: heroes[0],
    seq: 0,
    combo: 0,
    chain: 0
  }
  for (const hero of heroes.slice(1)) hero.group.visible = false
  const g = {
    p,
    mobs,
    time: 0,
    elapsed: 0,
    kills: 0,
    started: false,
    won: false,
    active: [false, false, false, false],
    cam: { yaw: 0, pitch: 0.134, zoom: 4.76 },
    shake: 0,
    freeze: 0,
    phase: 'play',
    zone: '风眠原',
    focus: null,
    caches: [
      [-15, 34],
      [21, 23],
      [46, -7],
      [-33, -21],
      [-7, -53],
      [6, 49]
    ].map(([x, z]) => {
      const point = { x, z, r: 0.82 }
      constrain(point)
      return makeCache(scene, point.x, point.z)
    })
  }
  const sfx = (name) => sound.play(name)
  function monster(key, x, z, site = -1) {
    const base = classes[key],
      boss = key === 'magma'
    const m = {
      ...base,
      x,
      z,
      yaw: 0,
      key,
      site,
      boss,
      id: mobs.length,
      maxHp: base.hp,
      action: null,
      cd: 0.42,
      hit: 0,
      aggro: false,
      dead: 0,
      count: 0,
      model: actor(scene, key, base.scale)
    }
    constrain(m)
    m.home = { x: m.x, z: m.z }
    mobs.push(m)
    return m
  }
  monster('imp', -2.65, 22.5)
  monster('imp', 2.63, 20)
  for (let i = 0; i < 3; i++) {
    const { x, z } = sites[i]
    monster('elder', x, z + 1.7, i)
    monster('imp', x - 2.9, z + 3.4, i)
    monster('imp', x + 3.1, z - 1.6, i)
  }
  for (const [x, z] of [
    [-36, 30],
    [37, 27],
    [48, 7],
    [-39, -22],
    [-12, -24],
    [34, -31],
    [-7, 49],
    [27, 42]
  ]) {
    monster(z < -15 ? 'elder' : 'imp', x, z)
  }
  for (const [key, spec] of Object.entries(beasts)) monster(key, ...spec.spawn)
  const totalHunts = Object.keys(beasts).length
  const hunt = createHunt(scene, g, fx, sfx, ui, damage)
  const boss = monster('magma', 0, -38, 3)
  const guards = sentries(g)
  const duels = createDuels(scene, g, fx, sfx, ui, damage, monster)
  const unlocked = () => g.active.slice(0, 3).every(Boolean)
  const tint = () => party[p.index].color
  const targetable = (m) => m.hp > 0 && (!m.boss || unlocked())
  const arts = techniques(scene, g, fx, sfx, hit, targetable)
  let stepClock = 0,
    buffer = 0,
    ending = 0,
    border = 0
  function xp(n) {
    p.xp += n
    if (p.xp < p.xpGoal) return
    p.xp -= p.xpGoal
    p.xpGoal += 2
    p.level++
    p.maxHp += 15
    p.hp = min(p.maxHp, p.hp + 38)
    fx.bits(p.x, ground(p) + 0.15, p.z, 0x6dfff1, 30, 1, true)
    ui.notice('升至 ' + p.level + ' 级 · 伤害提升，生命恢复')
    sfx('heal')
  }
  function kill(m) {
    if (m.skill) hunt.cancel(m)
    if (m.warden) duels.cancel(m)
    m.mark?.remove()
    m.mark = null
    m.aggro = false
    m.dead = 0.001
    m.hp = 0
    m.action = null
    g.kills++
    sfx('kill')
    m.model.play('death', 1.03)
    fx.bits(m.x, ground(m) + 1, m.z, 0xffb326, 36, 1.15)
    xp(m.key === 'imp' ? 1 : 2)
    if (m.skill) {
      const count = mobs.filter((v) => v.skill && !v.hp).length
      if (count % 2 === 0) p.potions++
      ui.notice(
        (count === totalHunts ? '异兽狩猎完成' : m.name + ' 已击败') +
          ' · ' +
          count +
          ' / ' +
          totalHunts +
          (count % 2 ? '' : '　药剂 +1')
      )
    }
    if (m.site >= 0 && !m.warden && !m.boss && mobs.every((v) => v.site !== m.site || !v.hp)) {
      duels.spawn(m.site)
    }
    if (m.warden || m.boss) {
      g.active[m.site] = true
      const loc = sites[m.site]
      fx.ring(loc, 6, 0x72fff3, 1)
      fx.bits(loc.x, ground(loc) + 1, loc.z, 0x65fff1, 70, 1.5, true)
      if (m.boss) {
        g.won = true
        ending = 1.6
        p.invul = 4
        p.action = null
        sfx('victory')
        return
      }
      p.potions++
      p.hp = min(p.maxHp, p.hp + 24)
      ui.notice(unlocked() ? '三枚风印已亮 · 前往北方日轮圣殿' : loc.name + ' · 风印已点亮　药剂 +1')
      sfx('seal')
    }
  }
  function strike(a) {
    const big = a.power,
      r = big ? (p.index ? 6.6 : 5.7) : a.wide ? 3.22 : 2.76
    const color = tint()
    if (big) {
      fx.arc(p, r, color, 0.17, -1)
      fx.arc(p, r * 0.84, color, -0.18)
      fx.ring(p, r, color)
      fx.ring(p, r * 0.74, 0xfffbdd, 0.32)
      fx.bits(p.x, ground(p) + 0.7, p.z, color, 48, 1.4)
      g.shake = 0.21
    } else fx.arc(p, r * 0.95, color, a.angle, a.angle < 0 ? -1 : 1)
    sfx('slash')
    for (const m of mobs) {
      const d = dist(p, m)
      if (
        !m.hp ||
        m.lift > 1.25 ||
        d > r + m.r ||
        (!a.wide && cos(p.yaw - facing(p, m)) < -0.12) ||
        !clearShot(p, m)
      )
        continue
      if (m.boss && !unlocked()) {
        ui.notice('巨像被封印 · 先点亮' + missingSeals(g))
        continue
      }
      const frost = big && p.index === 1
      hit(m, a.dmg - (frost ? 8 : 0), color, a.wide || big, p, frost)
    }
  }
  function hit(m, base, color, heavy, origin, frost = false) {
    if (!targetable(m) || m.immune) return
    const raw = Math.round(base * (1 + 0.14 * (p.level - 1)))
    const dmg = m.warden && m.stage === 1 ? min(raw, m.hp - m.maxHp / 2) : raw
    m.hp = max(0, m.hp - dmg)
    m.hit = 0.18
    m.aggro = true
    g.shake = max(g.shake, heavy ? 0.19 : 0.105)
    g.freeze = heavy ? 0.055 : 0.034
    ui.number(m, dmg, heavy ? 'heavy' : 'hit')
    sfx('hit')
    fx.flash(m.x, ground(m) + 1.1, m.z, color)
    fx.bits(m.x, ground(m) + 1.15, m.z, color, 16)
    if (!m.hp) {
      kill(m)
      return
    }
    if (m.warden) {
      if (m.stage === 1 && m.hp <= m.maxHp / 2) duels.awaken(m, 2)
      return
    }
    if (m.action?.interruptible) {
      hunt.cancel(m)
      ui.notice(m.name + ' · 施法中断')
      m.cd = 1.4
    }
    if (!m.boss && !m.action) {
      m.action = { move: 'hit', duration: 0.28, time: 0 }
      m.model.play('hit', 0.28, ++m.count)
      move(m, facing(origin, m), m.key === 'imp' ? 0.34 : 0.13)
      constrain(m)
    }
    if (!m.boss && frost) m.chill = 2.5
  }
  function damage(n, from) {
    if (p.invul > 0 || p.hp <= 0) return
    p.hp = max(0, p.hp - n)
    p.invul = 0.69
    p.hurt = 0.35
    g.shake = 0.23
    fx.bits(p.x, ground(p) + 0.83, p.z, 0xff5522)
    sfx('hurt')
    ui.number(p, n, 'hurt')
    if (!p.action) move(p, facing(from, p), 0.21)
    if (!p.hp) {
      p.model.play('death', 0.96)
      ending = 1.1
      sfx('lost')
    }
    return true
  }
  function respawn() {
    if (g.phase !== 'lost') return
    ending = 0
    cancelInput()
    g.lock = null
    g.focus = g.encounter = null
    g.cam.duelSite = undefined
    p.combo = p.chain = 0
    Object.assign(p, {
      x: 0,
      z: 32,
      yaw: PI,
      hp: p.maxHp,
      potions: max(p.potions, 2),
      stamina: 100,
      invul: 2,
      action: null,
      combat: 0,
      hurt: 0,
      dash: 0,
      skill: 0,
      jumpY: 0
    })
    Object.assign(g.cam, { yaw: 0, pitch: 0.134, zoom: 4.76 })
    p.cooldowns.fill(0)
    arts.reset()
    hunt.reset()
    duels.reset()
    for (const b of bolts) fx.release(b.obj)
    bolts.length = 0
    for (const m of mobs)
      if (m.hp) {
        m.mark?.remove()
        Object.assign(m, {
          ...m.home,
          action: null,
          mark: null,
          aggro: false,
          cd: 0.5,
          hp: m.maxHp,
          waypoint: null,
          chill: 0,
          hit: 0
        })
      }
    g.phase = 'play'
    ui.notice('回到风眠原 · 已保留等级和风印')
  }
  function chooseTarget(range, ranged) {
    if (g.lock && targetable(g.lock) && dist(g.lock, p) <= range + g.lock.r && clearShot(p, g.lock))
      return g.lock
    let best = null,
      score = Infinity
    for (const m of mobs) {
      if (!targetable(m) || m.lift > 1.35) continue
      const d = dist(p, m)
      if (d > range + m.r || !clearShot(p, m)) continue
      const aim = cos(facing(p, m) - (ranged ? PI - g.cam.yaw : p.yaw))
      if (ranged && aim < 0.14 && d > 4.25) continue
      const s = d - (ranged ? 6.1 : 0.46) * aim - m.r * 0.7
      if (s < score) {
        score = s
        best = m
      }
    }
    return best
  }
  function act(a) {
    p.action = { ...a, time: 0 }
    p.model.play(a.move, a.duration, ++p.seq)
  }
  function startAttack(big = false) {
    const hero = party[p.index],
      key = hero.key
    const spec = technique(key, big, p.combo)
    const a = spec || (big ? power : combo[p.combo])
    const ranged = !!a.range
    const target = chooseTarget(a.range || (big && key === 'rogue' ? 8 : 4.65), ranged)
    if (target) p.yaw = facing(p, target)
    else if (ranged) p.yaw = PI - g.cam.yaw
    if (!target && !unlocked() && dist(p, boss) <= (a.range || 6))
      ui.notice('巨像封印中 · 先点亮' + missingSeals(g))
    p.combat = 3.2
    act({ ...a, key, target, color: hero.color, special: !!spec })
    buffer = 0
    if (big) {
      sfx('skill')
      p.skill = p.cooldowns[p.index] = hero.cooldown
      p.invul = max(p.invul, key === 'rogue' ? 0.55 : ranged ? 0.22 : 0.63)
      fx.flash(p.x, ground(p) + 1.1, p.z, tint())
    } else if (!ranged) {
      p.combo = (p.combo + 1) % 3
      p.chain = 1.15
    }
  }
  let queuedSkill = false,
    queuedHero = null,
    queuedJump = false
  function cancelInput() {
    buffer = 0
    queuedHero = null
    queuedSkill = queuedJump = false
  }
  function switchHero(index) {
    queuedHero = null
    if (index === p.index) return
    p.model.group.visible = false
    p.model = heroes[index]
    p.index = index
    p.model.group.visible = true
    p.model.group.position.set(p.x, ground(p), p.z)
    p.model.group.rotation.y = p.yaw
    p.swap = 0.22
    p.skill = p.cooldowns[index]
    p.chain = p.combo = 0
    const hero = party[index]
    fx.bits(p.x, ground(p), p.z, tint(), 28, 1, true)
    ui.notice(hero.name + ' · ' + hero.job + '　' + hero.skill + ' · ' + hero.hint)
    sfx('seal')
  }
  function updatePlayer(dt, input) {
    const before = queuedHero ?? p.index
    if (Number.isInteger(input.hero) && party[input.hero]) queuedHero = input.hero
    if (input.swap) queuedHero = ((queuedHero ?? p.index) + 1) % party.length
    if (before !== (queuedHero ?? p.index)) queuedSkill = false
    if (input.skill && p.cooldowns[queuedHero ?? p.index] < 0.16) queuedSkill = true
    if (input.jump && p.action?.move !== 'jump') queuedJump = true
    const moving = hypot(input.x, input.y) > 0.04
    const yaw = atan2(input.x, -input.y) - g.cam.yaw
    const pace = min(1, hypot(input.x, input.y))
    for (let i = 0; i < p.cooldowns.length; i++) p.cooldowns[i] = max(0, p.cooldowns[i] - dt)
    p.skill = p.cooldowns[p.index]
    for (const k of ['dash', 'hurt', 'invul', 'combat', 'chain', 'swap']) p[k] = max(0, p[k] - dt)
    if (!p.chain) p.combo = 0
    if (!p.dash) p.stamina = min(100, p.stamina + dt * 32)
    buffer = input.attack ? 0.22 : max(0, buffer - dt)
    if (input.heal) {
      if (p.hp === p.maxHp) ui.notice('生命已满')
      else if (!p.potions) ui.notice('药剂用完了 · 搜寻宝箱或点亮风印')
      else {
        p.potions--
        p.hp = min(p.maxHp, p.hp + 65)
        fx.bits(p.x, ground(p), p.z, 0x66ff95, 31, 1, true)
        sfx('heal')
      }
    }
    if (queuedHero !== null && !p.action && !p.swap) switchHero(queuedHero)
    if (input.dash && !p.dash && p.stamina >= 32 && p.action?.move !== 'jump') {
      cancelInput()
      p.dash = 0.68
      p.stamina -= 32
      p.invul = 0.56
      p.yaw = moving ? yaw : p.yaw
      act({ move: 'dash', duration: 0.52 })
      sfx('dash')
      fx.ring(p, 1.25, 0xffffde, 0.25)
    } else if (!p.action && queuedHero === null) {
      if (queuedSkill && !p.skill) {
        queuedSkill = false
        startAttack(true)
      } else if (queuedJump) {
        queuedJump = false
        act({ move: 'jump', duration: 0.74 })
        sfx('dash')
      } else if (buffer > 0) startAttack()
    }
    const a = p.action
    p.jumpY = 0
    if (a) {
      a.time += dt
      const f = min(1, a.time / a.duration)
      if (a.move === 'jump') {
        p.jumpY = 4 * f * (1 - f) * 1.55
        if (moving) {
          p.yaw = turn(p.yaw, yaw, dt * 18)
          move(p, yaw, dt * 6.8 * pace)
        }
      } else if (a.move === 'dash') move(p, p.yaw, dt * (4 + 7 * sin(PI * f)))
      else {
        if (a.range && moving) move(p, yaw, dt * a.pace * pace)
        if (!a.struck) {
          if (a.range && a.target?.hp && clearShot(p, a.target)) p.yaw = facing(p, a.target)
          if (!a.power && !a.range) move(p, p.yaw, dt * (a.key === 'rogue' ? 3.55 : 2.3))
          if (a.time >= a.impact) {
            a.struck = true
            if (a.special) arts.release(a)
            else strike(a)
          }
        }
        if (!a.range && moving && a.struck) move(p, yaw, dt * (a.key === 'rogue' ? 4.6 : 2.85) * pace)
      }
      if (f === 1) p.action = null
    } else {
      if (moving) {
        p.yaw = turn(p.yaw, yaw, dt * 19)
        move(p, yaw, dt * (party[p.index].key === 'rogue' ? 8.1 : 7.05) * pace)
        stepClock += dt
        if (stepClock > 0.255) {
          stepClock = 0
          sfx('step')
        }
      }
      const key = party[p.index].key
      const ready =
        key === 'mage'
          ? 'magic_idle'
          : key === 'rogue'
            ? 'ninja_idle'
            : key === 'archer'
              ? 'idle'
              : p.combat
                ? 'ready'
                : 'idle'
      p.model.play(moving ? (p.combat && p.index < 2 ? 'chase' : 'run') : ready)
    }
    if (hypot(p.x, p.z) > radius && g.time > border) {
      ui.notice('前方是断崖 · 沿古道返回遗迹')
      border = g.time + 4
    }
    constrain(p)
  }
  function fire(m) {
    const y = ground(m) + 1.32
    const aim = facing(m, p)
    for (const offset of m.boss ? [-0.38, 0, 0.38] : [0]) {
      const yaw = aim + offset
      bolts.push({ x: m.x, z: m.z, yaw, life: 2.6, damage: m.boss ? 18 : 12, obj: fx.orb(m.x, y, m.z) })
    }
  }
  function enemy(m, dt, d) {
    if (m.warden) return duels.enemy(m, dt, d)
    if (m.skill) return hunt.enemy(m, dt, d)
    if (m.boss && !unlocked()) return 'lurk'
    m.cd -= dt
    if (m.site < 0) {
      if (d < (m.key === 'imp' ? 8.5 : 11) && g.started) m.aggro = true
      if (d > 20 || dist(m.home, m) > 23) m.aggro = false
    }
    if (m.action) {
      const a = m.action
      a.time += dt
      m.mark?.update(a.time / a.duration)
      if (a.impact && a.time >= a.impact && !a.fired) {
        a.fired = true
        m.mark?.remove()
        m.mark = null
        if (a.move === 'cast') fire(m)
        else {
          const slam = a.move === 'slam'
          if (slam) {
            fx.ring(m, a.range, 0xff5223)
            fx.bits(m.x, ground(m) + 0.3, m.z, 0xfc5c2c, 30, 1.3)
            g.shake = 0.15
          } else fx.arc(m, a.range * 0.94, 0xff5e24, 0.18)
          if (d < a.range && clearShot(m, p) && p.jumpY < (slam ? 0.84 : 1.3)) damage(m.attack, m)
        }
        sfx('slash')
      }
      if (a.time >= a.duration) {
        m.action = null
        m.cd = m.boss ? 0.52 : 1.05
      }
      return null
    }
    if (!m.aggro && m.site < 0 && m.id > 1 && dist(m, m.home) < 3) {
      const phase = g.time * 0.48 + m.id * 1.45
      const x = m.home.x + 1.9 * cos(phase),
        z = m.home.z + 1.6 * sin(phase)
      m.yaw = turn(m.yaw, atan2(x - m.x, z - m.z), dt * 5)
      if (hypot(x - m.x, z - m.z) > 0.25) move(m, m.yaw, dt * 1.25)
      constrain(m)
      return 'walk'
    }
    if (!m.aggro && dist(m, m.home) < 0.42) {
      m.yaw = turn(m.yaw, sin(g.time * 0.51 + m.id) * 0.6, dt * 2)
      return 'lurk'
    }
    const goal = m.aggro ? p : m.home
    const angle = m.site >= 0 ? approach(m, goal, g.time) : facing(m, goal)
    m.yaw = turn(m.yaw, angle, dt * 6.7)
    const ranged = m.key !== 'imp' && d >= m.reach && d < 11 && m.count % 2 === 0
    const slam = m.boss || m.key === 'elder'
    if (m.aggro && !m.chill && m.cd <= 0 && (d < m.reach || ranged) && clearShot(m, p)) {
      const range = m.boss ? 5.15 : slam ? 3.12 : 2.17
      const a = (m.action = ranged
        ? { move: 'cast', time: 0, impact: 0.64, duration: 1.06 }
        : {
            move: slam ? 'slam' : 'punch',
            time: 0,
            impact: m.boss ? 0.91 : slam ? 0.72 : 0.55,
            range,
            duration: m.boss ? 1.49 : slam ? 1.26 : 1
          })
      if (!ranged) m.mark = fx.mark(m, range)
      m.model.play(a.move, a.duration, ++m.count)
      sfx('warning')
      return null
    }
    if (!m.aggro || d > m.reach * 0.77 || !clearShot(m, p)) {
      move(m, angle, dt * m.speed * (m.chill ? 0.45 : 1))
      constrain(m)
      return m.key === 'imp' ? 'run' : 'walk'
    }
    return 'guard'
  }
  function simulate(dt, input = idleInput) {
    if (g.phase !== 'play') return
    g.time += dt
    fx.step(dt)
    g.shake = max(0, g.shake - dt * 1.45)
    if (ending > 0) {
      ending = max(0, ending - dt)
      if (p.hp > 0) p.model.play('win')
      if (!ending) g.phase = p.hp > 0 ? 'won' : 'lost'
    } else if (p.hp > 0) {
      if (g.started && !g.won) g.elapsed += dt
      updatePlayer(dt, input)
      arts.step(dt)
    }
    guards.rally()
    for (const m of mobs) {
      const d = dist(m, p),
        model = m.model
      m.hit = max(0, m.hit - dt)
      m.chill = max(0, (m.chill || 0) - dt)
      model.group.visible = m.dead < 1.18 && (d < 38 || m.boss || (m.warden && m.aggro))
      if (!model.group.visible) {
        if (m.dead) m.dead = 2
        else if (m.skill && (m.action || m.aggro)) {
          hunt.cancel(m)
          Object.assign(m, m.home, { aggro: false })
        }
        if (m.mark) {
          m.mark.remove()
          m.mark = null
          m.action = null
        }
        continue
      }
      if (m.dead) m.dead += dt
      else if (p.hp > 0 && !ending) {
        const idle = enemy(m, dt, d)
        if (idle) model.play(idle)
        const overlap = m.r + p.r - dist(m, p)
        if (overlap > 0 && !m.phasing && p.action?.move !== 'dash') move(p, facing(m, p), overlap)
        for (const n of mobs) {
          if (n.id >= m.id) break
          if (!n.hp || m.phasing || n.phasing) continue
          const space = m.r + n.r + 0.26 - dist(n, m)
          if (space > 0) {
            move(m, facing(n, m), space * 0.55)
            move(n, facing(m, n), space * 0.45)
          }
        }
      }
      model.group.position.set(m.x, ground(m) - max(0, m.dead - 0.91) * 2.9, m.z)
      model.group.rotation.y = m.yaw
      model.step(
        dt,
        g.time,
        m.hit * 5,
        m.action?.impact && !m.action.fired ? m.action.time / m.action.impact : 0,
        m.lift || 0
      )
    }
    if (!ending && p.hp > 0) hunt.step(dt)
    constrain(p)
    p.model.group.position.set(p.x, ground(p), p.z)
    p.model.group.rotation.y = p.yaw
    p.model.step(dt, g.time, max(0, p.hurt - 0.16) * 5, 0, p.jumpY, height)
    for (let i = bolts.length - 1; i >= 0; i--) {
      const b = bolts[i]
      move(b, b.yaw, dt * 7.84)
      b.life -= dt
      b.obj.position.set(b.x, ground(b) + 1, b.z)
      b.obj.rotation.y += dt * 4
      const hit = dist(b, p) < 0.71 && p.jumpY < 1.18
      if (hit || b.life <= 0 || blocks.some((o) => (o.x - b.x) ** 2 + (o.z - b.z) ** 2 < o.r * o.r)) {
        if (hit) damage(b.damage, b)
        fx.bits(b.x, ground(b) + 1, b.z, 0xff561a, 11)
        fx.release(b.obj)
        bolts.splice(i, 1)
      }
    }
    for (const c of g.caches) {
      c.group.visible = !c.open && dist(c, p) < 30
      if (c.open || dist(c, p) > 1.82 || !p.hp) continue
      c.open = true
      c.group.visible = false
      p.potions++
      p.hp = min(p.maxHp, p.hp + 25)
      xp(2)
      fx.bits(c.x, ground(c) + 0.53, c.z, 0xffce47, 38, 1, true)
      sfx('seal')
      ui.notice('发现古代宝箱 · 药剂 +1  经验 +2')
    }
    g.focus = boss.aggro && boss.hp > 0 ? boss : duels.focus()
    g.cam.duelSite = g.focus?.warden ? g.focus.site : undefined
    g.encounter = guards.describe()
    const site = guards.nearby()
    g.zone = site?.name || (p.z > 12 ? '风眠原' : p.x < -18 ? '栖霞林' : p.x > 18 ? '青鸦丘' : '暮光谷')
  }
  return Object.assign(g, { simulate, respawn, cancelInput })
}
