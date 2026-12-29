import * as T from 'three'
import { createGame } from '../src/game.js'
import { sites } from '../src/land.js'
import { dist } from '../src/space.js'

const patterns = [
  {
    key: 'rime',
    first: 'fan',
    evade: '跳过扇形冰羽',
    second: [
      ['ice', 2],
      ['fan', 1]
    ]
  },
  {
    key: 'root',
    first: 'wave',
    evade: '跳过震地年轮',
    second: [
      ['roots', 3],
      ['wave', 2]
    ]
  },
  {
    key: 'gale',
    first: 'dash',
    evade: '横移避开直线冲锋',
    second: [
      ['dash', 1],
      ['return', 1],
      ['slice', 1]
    ]
  }
]

// Keep the real guard references and the live mob list. The boss must be
// inserted by the last guard's death, never by a test-only factory.
function arena(i) {
  const site = sites[i]
  const g = createGame(new T.Scene(), { play() {} }, { number() {}, notice() {} })
  const { p, mobs } = g
  const guards = mobs.filter((m) => m.site === i)
  if (guards.length !== 3 || mobs.some((m) => m.warden)) throw new Error(site.name + ' · 初始守卫配置异常')
  // At the third site, also exercise the temple lock with two lit seals.
  const giant = mobs.find((m) => m.boss)
  mobs.splice(0, mobs.length, ...guards, giant)
  if (i === 2) g.active[0] = g.active[1] = true
  g.started = true
  Object.assign(p, { x: site.x, z: site.z + 4 })

  function tick(frames = 1, input) {
    for (let j = 0; j < frames && g.phase === 'play'; j++) {
      g.simulate(1 / 60, { x: 0, y: 0, ...input })
      if (g.active[i] && !mobs.some((m) => m.warden && !m.hp)) throw new Error(site.name + ' · 风印提前点亮')
    }
  }

  // The spin clears both goblins but leaves the tree spirit alive.
  tick(54, { skill: true })
  if (guards.filter((m) => m.hp).length !== 1 || mobs.some((m) => m.warden))
    throw new Error(site.name + ' · 最后一名守卫存活时不应出现首领')
  for (let j = 0; j < 180 && guards.some((m) => m.hp); j++) tick(1, { attack: true })
  const boss = mobs.find((m) => m.warden)
  if (!boss || boss.site !== i || boss.key !== patterns[i].key || guards.some((m) => m.hp))
    throw new Error(site.name + ' · 未召唤对应首领')
  function fight() {
    const d = dist(p, boss)
    const toward = d > 2.25 ? { x: (boss.x - p.x) / d, y: (p.z - boss.z) / d } : {}
    tick(1, { ...toward, attack: d < 2.85, skill: d < 5, heal: p.hp < 58 })
  }
  function approach() {
    Object.assign(p, { x: boss.home.x, z: boss.home.z + 6 })
  }
  return { g, p, boss, guards, tick, fight, approach, giant }
}

function opening(i, check) {
  const { first, evade } = patterns[i]
  for (const defend of [false, true]) {
    const { p, boss, tick, approach } = arena(i)
    approach()
    for (let j = 0; j < 240 && boss.action?.kind !== first; j++) tick()
    const warning = boss.action
    if (warning?.kind !== first || !warning.impact || warning.fired || !warning.label)
      throw new Error(boss.name + ' · 缺少首招预警')
    const hp = p.hp
    const fired = Math.round(60 * warning.impact)
    for (let j = 0; j < fired + 58; j++) {
      const input = first === 'dash' ? { x: j < 32 ? 1 : 0 } : { jump: j === fired + 17 }
      tick(1, defend ? input : undefined)
    }
    check(
      defend ? p.hp === hp : p.hp < hp,
      boss.name + ' · ' + (defend ? evade : warning.label + '能命中静止玩家')
    )
  }
}

function progression(i, check) {
  const { g, p, guards, boss, tick, fight, approach, giant } = arena(i)
  const title = boss.name + ' · '
  const onlyBoss = () => g.mobs.filter((m) => m.warden).length === 1 && g.mobs.includes(boss)
  check(
    g.kills === 3 && !g.active[i] && onlyBoss() && boss.stage === 1 && boss.action?.kind === 'spawn',
    sites[i].name + ' · 清空三名守卫后召唤' + boss.name + '，风印仍暗'
  )
  tick(60, { attack: true })
  check(
    boss.immune && boss.hp === boss.maxHp && g.focus === boss && g.encounter?.kind === 'warden',
    title + '登场保护期间首领血条与任务已切换'
  )
  for (let j = 0; j < 1200 && boss.stage === 1; j++) fight()
  check(
    boss.stage === 2 && boss.hp === boss.maxHp / 2 && boss.action?.kind === 'shift' && !g.active[i],
    title + '半血时中断旧招式，进入二阶段'
  )
  tick(56, { attack: true })
  check(boss.immune && boss.hp === boss.maxHp / 2, title + '连续攻击不能跳过转阶段')

  // Stand still for a complete cycle. Count actual damage events, including
  // repeat hits after each cast, up to the warning for the next attack.
  tick(1, { heal: true })
  const sequence = patterns[i].second
  for (const [kind, expectedHits] of sequence) {
    for (let j = 0; j < 240 && !boss.action?.impact; j++) tick()
    const a = boss.action
    if (a?.kind !== kind || a.fired || !a.label || !a.hint)
      throw new Error(title + '二阶段招式顺序或预警错误 · ' + kind)
    let hits = 0
    for (let j = 0; j < 300 && p.hp; j++) {
      const hp = p.hp
      tick()
      if (p.hp < hp) hits++
      if (boss.action && boss.action !== a) break
    }
    check(a.fired && hits === expectedHits, title + a.label + '命中 ' + expectedHits + ' 次')
  }

  const remaining = boss.hp
  if (i === 2) {
    Object.assign(p, { x: giant.x, z: giant.z + 2.25 })
    tick(130, { attack: true })
    check(
      g.encounter?.kind === 'sealed' &&
        g.encounter.detail.includes(sites[i].name) &&
        g.active.filter(Boolean).length === 2 &&
        !giant.aggro &&
        giant.hp === giant.maxHp,
      '第三处只清守卫不解封巨像，圣殿仍提示缺少逐风台'
    )
  } else {
    Object.assign(p, { x: 0, z: 32 })
    tick(130)
  }
  check(
    !g.focus &&
      !boss.aggro &&
      !boss.action &&
      !boss.aura &&
      !boss.fields.length &&
      !boss.phasing &&
      boss.stage === 2 &&
      boss.hp === remaining &&
      dist(boss, boss.home) < 0.1,
    title + '脱战取消攻击，归位后保留阶段和血量'
  )
  approach()
  p.hp = 1
  tick(620)
  check(g.phase === 'lost' && !g.active[i] && onlyBoss(), title + '返回同一遗迹仍能迎战，阵亡不亮印')
  g.respawn()
  tick(150)
  check(
    onlyBoss() &&
      !boss.action &&
      !boss.aggro &&
      boss.stage === 1 &&
      boss.hp === boss.maxHp &&
      !g.active[i] &&
      g.active.filter(Boolean).length === (i === 2 ? 2 : 0) &&
      guards.every((m) => !m.hp) &&
      p.hp === p.maxHp,
    title + '重试时只恢复未击败的首领，不复活守卫'
  )
  approach()
  for (let j = 0; j < 1800 && boss.hp && p.hp; j++) fight()
  check(
    g.active[i] &&
      g.active.filter(Boolean).length === (i === 2 ? 3 : 1) &&
      g.kills === 4 &&
      !g.won &&
      !g.focus &&
      !boss.hp,
    title + '击败后只点亮对应风印'
  )
  const after = p.hp
  tick(180)
  check(
    onlyBoss() &&
      !boss.action &&
      !boss.aura &&
      !boss.fields.length &&
      !boss.model.group.visible &&
      p.hp === after,
    title + '退场后没有残留伤害或重复召唤'
  )
  if (i === 2) {
    Object.assign(p, { x: giant.x, z: giant.z + 2.25 })
    tick(100, { attack: true })
    check(g.focus === giant && giant.hp < giant.maxHp, '击败最后一位遗迹首领后才可挑战焚日巨像')
  }
}

export function testWardens(check) {
  for (let i = 0; i < patterns.length; i++) {
    opening(i, check)
    progression(i, check)
  }
}
