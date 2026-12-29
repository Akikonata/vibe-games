import * as T from 'three'
import { createGame } from '../src/game.js'
import { blocks, sites } from '../src/land.js'
import { party } from '../src/party.js'
import { clearShot, constrain, dist } from '../src/space.js'

// Reuse the collision world built by play.js. Keep the original mob references
// so the guard squads, player attacks and enemy AI observe the same actors.
function scenario(keep, index = 0) {
  const g = createGame(new T.Scene(), { play() {} }, { number() {}, notice() {} }, index)
  const { p, mobs } = g
  mobs.splice(0, mobs.length, ...mobs.filter(keep))
  g.started = true
  function tick(frames = 1, input) {
    for (let i = 0; i < frames && g.phase === 'play'; i++) g.simulate(1 / 60, { x: 0, y: 0, ...input })
  }
  return { g, p, mobs, tick }
}

function approachSite(index, check) {
  const site = sites[index]
  const { g, p, mobs, tick } = scenario((m) => m.site === index)
  let samples = 0,
    east = false,
    behindPillar = false
  for (let degrees = 0; degrees < 360; degrees += 15) {
    // Clear aggro and restore each guard's home before the next approach.
    g.phase = 'lost'
    g.respawn()
    p.invul = 0
    const angle = (degrees * Math.PI) / 180
    p.x = site.x + 11.85 * Math.sin(angle)
    p.z = site.z + 11.85 * Math.cos(angle)
    constrain(p)
    if (dist(p, site) > 12) continue // A collision pushed this sample outside the ruins.
    const blocked = mobs.every((m) => !clearShot(m, p))
    tick()
    if (g.encounter?.kind !== 'fight' || !mobs.every((m) => m.aggro)) {
      throw new Error(site.name + ' · ' + degrees + '° 入场未全员迎战')
    }
    samples++
    if (degrees === 90 || (blocked && !behindPillar)) {
      tick(370)
      if (degrees === 90) east = p.hp < p.maxHp
      if (blocked) behindPillar = p.hp < p.maxHp && mobs.every((m) => clearShot(m, p))
    }
  }
  check(
    mobs.length === 3 && samples >= 20 && east,
    site.name + ' · ' + samples + ' 个方向全员响应，正东 11.85 米可被攻击'
  )
  check(behindPillar, site.name + ' · 守卫能从全员视线受阻的位置绕出并命中')
}

export function testGuards(check) {
  for (let i = 0; i < 3; i++) approachSite(i, check)
  const patrol = scenario((m) => m.site === 2, 2)
  patrol.p.z = sites[2].z + 18
  patrol.tick(40)
  const quiet = !patrol.g.encounter && patrol.mobs.every((m) => !m.aggro)
  patrol.tick(1, { attack: true })
  patrol.tick(100)
  check(
    quiet && patrol.mobs.some((m) => m.hp < m.maxHp) && patrol.mobs.every((m) => m.aggro),
    '在遗迹边界外用箭射中一人，其余守卫也会响应'
  )
  patrol.p.z = 32
  patrol.tick()
  check(
    patrol.mobs.every((m) => !m.aggro),
    '撤回出生点后守卫停止追击'
  )

  const archer = scenario((m) => m.boss, 2)
  const giant = archer.mobs[0]
  Object.assign(archer.p, { x: giant.x, z: giant.z + 13 })
  archer.tick(1, { skill: true })
  archer.tick(110)
  check(
    archer.g.encounter?.kind === 'sealed' && archer.p.skill > 0 && giant.hp === giant.maxHp && !giant.aggro,
    '封印中的巨像不受穿云箭伤害'
  )
  const {
    g,
    p,
    mobs: [boss],
    tick
  } = scenario((m) => m.boss, 1)
  Object.assign(p, { x: boss.x, z: boss.z + 2.5 })
  for (const i of [1, 0, 2]) {
    tick(65, { attack: true })
    const event = g.encounter
    check(
      event?.kind === 'sealed' &&
        sites.slice(0, 3).every((s, j) => event.detail.includes(s.name) === !g.active[j]) &&
        !boss.aggro &&
        boss.hp === boss.maxHp &&
        p.hp === p.maxHp,
      '巨像保持封印，仅提示缺少的风印 · ' + event?.detail
    )
    g.active[i] = true
  }
  tick(100, { attack: true })
  check(
    g.encounter?.kind === 'fight' && boss.aggro && boss.hp < boss.maxHp && p.hp < p.maxHp,
    '点亮最后一枚风印后，不必离开圣殿即可与巨像交战'
  )
  tick(60)
  const hp = boss.hp
  tick(1, { skill: true })
  tick(60)
  check(p.index === 1 && p.skill > 0 && boss.hp < hp && !boss.chill, '霜刃可伤害首领，但不会减速首领')
}

function place(m, x, z) {
  Object.assign(m, { x, z, home: { x, z } })
}

// The first two goblins don't patrol before play starts. Give them enough
// health to measure a whole spell and keep them facing down the road (+Z).
function practice(hero, ...distances) {
  const arena = scenario((m) => m.id < distances.length, hero)
  const { g, p, mobs, tick } = arena
  g.started = false
  mobs.forEach((m, i) => {
    place(m, p.x, p.z - distances[i])
    m.speed = 0
    m.cd = Infinity
    m.maxHp *= 10
    m.hp = m.maxHp
  })
  tick(48)
  if (p.index !== hero) throw new Error('未按选择的角色开局 · ' + party[hero].name)
  return arena
}

function careers(check) {
  const damage = []
  for (const [index, hero] of party.entries()) {
    const {
      p,
      mobs: [m],
      tick
    } = practice(index, 2)
    const model = p.model
    // Even synthetic input from the old controls must not be able to switch a save's hero.
    tick(1, { hero: (index + 2) % party.length })
    tick(30)
    tick(1, { swap: true })
    tick(30)
    check(
      p.index === index && p.model === model && model.group.visible && !p.skill,
      hero.name + ' · 开局角色正确，旧数字键和换人指令无效'
    )
    tick(1, { skill: true })
    const delay = p.skill
    tick(90)
    damage.push(m.maxHp - m.hp)
    check(
      delay === hero.cooldown && p.skill > 0 && p.skill < delay && damage[index] > 0,
      hero.name + ' · ' + hero.skill + ' 命中并开始 ' + hero.cooldown + ' 秒冷却'
    )
    if (index === 0) check(!m.chill, '烈风斩不减速')
    if (index === 1) check(damage[1] < damage[0] && m.chill > 0, '霜刃伤害低于烈风斩，附带临时减速')
    tick(1, { skill: true })
    if (p.action) throw new Error(hero.name + ' 冷却时重复施放')
    tick(Math.ceil(60 * p.skill) + 2)
    check(!p.skill && !m.chill && !p.action, hero.name + ' · 冷却期间不能重复施放，计时和减速正常结束')
  }
}

function archery(check) {
  for (const distance of [17.8, 20]) {
    const {
      p,
      mobs: [m],
      tick
    } = practice(2, distance)
    tick(1, { attack: true })
    tick(48)
    const inRange = distance < 18
    if (inRange) check(!p.action && m.hp === m.maxHp, '拉弓动作结束后远处的箭矢仍在飞行')
    tick(75)
    const hit = m.hp < m.maxHp
    check(hit === inRange, '弓手普攻 · ' + distance + ' 米' + (inRange ? '可命中' : '超出射程'))
  }
  const {
    p,
    mobs: [front, back],
    tick
  } = practice(2, 7, 14)
  tick(1, { attack: true })
  tick(15, { x: 1 })
  const moved = p.x > 0 && !!p.action
  tick(90)
  check(moved && front.hp < front.maxHp && back.hp === back.maxHp, '弓手可以移动射击，普通箭只中前排')
  p.x = 0
  p.yaw = Math.PI
  const hp = front.hp
  tick(1, { skill: true })
  tick(120)
  check(front.hp < hp && back.hp < back.maxHp, '穿云箭可贯穿同一直线的两名敌人')
}

function magic(check) {
  const {
    p,
    mobs: [first, second],
    tick
  } = practice(3, 9, 9)
  place(second, 1.65, first.z)
  tick(1, { attack: true })
  tick(110)
  check(first.hp < first.maxHp && second.hp < second.maxHp, '单发火球可溅射附近的另一名敌人')

  place(first, 0, 23)
  place(second, 0, 16)
  tick(1, { skill: true })
  const hits = []
  for (let i = 0; i < 240; i++) {
    const a = first.hp,
      b = second.hp
    tick(1, hits.length ? { y: -1 } : undefined)
    if (first.hp < a) hits.push('A')
    if (second.hp < b) hits.push('B')
    if (first.hp < a && hits.length === 1) {
      place(first, 0, 16)
      place(second, 0, 23)
    }
  }
  check(
    hits.join('') === 'ABB' && p.z > 36 && p.skill > 0,
    '法师后退时星陨阵仍在原位轰击，新进入者承受后两次'
  )
}

function assassination(check) {
  function slash(distance) {
    const {
      p,
      mobs: [m],
      tick
    } = practice(4, distance)
    p.yaw = distance > 0 ? Math.PI : 0
    tick(1, { attack: true })
    tick(60)
    return m.maxHp - m.hp
  }
  const front = slash(1.8),
    back = slash(-1.8)
  check(front > 0 && back === 2 * front, '刺客从背后近战攻击造成双倍伤害')
  const {
    p,
    mobs: [m],
    tick
  } = practice(4, 6.5)
  tick(1, { skill: true })
  tick(80)
  check(m.hp < m.maxHp && p.z < m.z && dist(p, m) < 3, '刺客可从 6.5 米外瞬移到目标背后突刺')
}

function occlusion(check) {
  // A solid pillar at the central ruins, with two clear positions on opposite sides.
  const pillar = blocks.find((b) => b.x > 0 && b.z > 0 && dist(b, sites[2]) < 10 && b.r >= 1)
  for (const hero of [2, 3, 4]) {
    const {
      p,
      mobs: [m],
      tick
    } = practice(hero, 6)
    Object.assign(p, { x: pillar.x, z: pillar.z + 3, yaw: Math.PI })
    place(m, pillar.x, pillar.z - 3)
    if (clearShot(p, m)) throw new Error('测试场地缺少实体遮挡')
    tick(1, { attack: true })
    tick(105)
    tick(1, { skill: true })
    tick(210)
    check(m.hp === m.maxHp && p.z > pillar.z, party[hero].job + ' · 普攻和技能不能穿过遗迹石柱')
  }
}

function resetMagic(check) {
  const {
    g,
    p,
    mobs: [m, attacker],
    tick
  } = practice(3, 9, 18)
  tick(1, { skill: true })
  for (let i = 0; i < 120 && m.hp === m.maxHp; i++) tick()
  if (m.hp === m.maxHp || !p.skill) throw new Error('重试前星陨阵未生效')
  // Take a lethal punch while the target is still inside the field.
  place(attacker, p.x, p.z + 1.5)
  attacker.cd = 0
  p.hp = 1
  g.started = true
  tick(150)
  check(g.phase === 'lost', '星陨阵仍在生效时被近身敌人击倒')
  g.respawn()
  g.started = false
  tick(180)
  check(m.hp === m.maxHp && !p.skill, '重试清除未结束的星陨阵与角色冷却')
}

export function testParty(check) {
  careers(check)
  archery(check)
  magic(check)
  assassination(check)
  occlusion(check)
  resetMagic(check)
}
