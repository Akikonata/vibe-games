// Run via /tests/ on a static server. Drive the actual world with inputs at 60 Hz.
import * as T from 'three'
import { loadActors } from '../src/actors.js'
import { makeLand } from '../src/land.js'
import { createGame } from '../src/game.js'
import { testHunts } from './hunt.js'
import { testGuards, testParty } from './party.js'
import { testWardens } from './wardens.js'
import { testSaves, verifyDeath, verifyWarden } from './saves.js'

const log = document.getElementById('log')
function check(condition, description) {
  if (!condition) throw new Error(description)
  log.textContent += '\n✓ ' + description
}
async function run() {
  const scene = new T.Scene()
  makeLand(scene)
  await loadActors(() => {})
  const g = createGame(scene, { play() {} }, { number() {}, notice() {} }, 1)
  const { p, mobs } = g
  const distance = (a) => Math.hypot(a.x - p.x, a.z - p.z)
  const step = (input) => g.simulate(1 / 60, { x: 0, y: 0, ...input })
  function wait(n, input) {
    for (let i = 0; i < n && g.phase === 'play'; i++) step(input)
  }
  function go(x, z, fight = true) {
    const dest = { x, z }
    for (let i = 0; i < 720 && distance(dest) > 0.7 && g.phase === 'play'; i++) {
      const d = distance(dest),
        near = mobs.filter((m) => m.hp && distance(m) < 2.7)
      step({
        x: (x - p.x) / d,
        y: (p.z - z) / d,
        attack: fight && near.length > 0,
        skill: fight && near.length > 1,
        heal: fight && p.hp < 56
      })
    }
    check(distance(dest) < 0.71, '可走到 (' + x + ', ' + z + ')')
  }
  function clear(site) {
    let reloaded = false
    for (let i = 0; i < 1500 && !g.active[site] && g.phase === 'play'; i++) {
      const m = mobs.filter((m) => m.hp && m.site === site).sort((a, b) => distance(a) - distance(b))[0]
      if (!m) throw new Error('遗迹 ' + (site + 1) + ' 的守卫已清空，首领未登场')
      if (m.warden && m.stage === 2 && !reloaded) {
        verifyWarden(check, g, m)
        reloaded = true
      }
      const d = distance(m)
      step({
        x: d > 2.35 ? (m.x - p.x) / d : 0,
        y: d > 2.35 ? (p.z - m.z) / d : 0,
        attack: d < 2.85,
        skill: d < 5,
        heal: p.hp < 58
      })
    }
    check(g.active[site], site === 3 ? '击败焚日巨像' : '点亮第 ' + (site + 1) + ' 处风印')
  }
  log.textContent = '逐风遗迹'
  g.started = true
  go(0, 21, false)
  wait(2200)
  check(g.phase === 'lost', '受到致命伤后能进入阵亡结算')
  verifyDeath(check, g)
  g.respawn()
  go(0, 21, false)
  wait(160)
  check(p.hp > 0 && p.hp < p.maxHp, '重试后敌人能再次移动和攻击')
  step({ heal: true })
  wait(10, { attack: true })
  step({ attack: true, skill: true })
  wait(52, { attack: true })
  check(p.skill > 4 && p.potions === 2, '可在连击过程中使用药剂并排队发动技能')
  wait(111)
  step({ jump: true })
  wait(21)
  check(p.index === 1 && p.jumpY > 1.2, '霜剑士能跳跃')
  wait(32)
  step({ dash: true })
  wait(16)
  check(p.invul > 0 && p.stamina < 100, '闪避消耗体力，获得短暂无敌')
  wait(35)
  go(0, 1)
  clear(2)
  go(-30, 5)
  clear(0)
  // The queen can retreat behind the eastern pillars. Rejoin the path first.
  go(-29, 4)
  go(0, 1)
  go(31, 4)
  clear(1)
  go(0, 1)
  go(0, -30)
  clear(3)
  wait(140)
  check(g.phase === 'won' && p.index === 1 && g.active.every(Boolean), '澪单人可点亮三处风印并击败焚日巨像')
  g.phase = 'play'
  go(0, 1)
  go(0, 45)
  go(6, 49)
  check(
    g.caches.some((c) => c.open),
    '通关后可以继续探索并开启宝箱'
  )
  testSaves(check, g)
  testHunts(check)
  testGuards(check)
  testParty(check)
  testWardens(check)
  log.dataset.status = 'passed'
}
run().catch((e) => {
  log.textContent += '\n✗ ' + e.message
  log.dataset.status = 'failed'
  console.error(e)
})
