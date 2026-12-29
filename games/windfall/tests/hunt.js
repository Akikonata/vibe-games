import * as T from 'three'
import { createGame } from '../src/game.js'
import { beasts } from '../src/bestiary.js'
import { verifyHunts } from './saves.js'

// Use the real actors, terrain collisions, AI and damage loop. Isolate each
// encounter on the open road at spawn without replacing the shared mobs array.
function encounter(...keys) {
  const g = createGame(new T.Scene(), { play() {} }, { number() {}, notice() {} })
  const { p, mobs } = g
  const selected = mobs.filter((m) => keys.includes(m.key))
  mobs.splice(0, mobs.length, ...selected)
  g.started = true
  function place(key, distance, x = 0) {
    const m = mobs.find((m) => m.key === key)
    const home = { x, z: 32 - distance }
    return Object.assign(m, home, { home, cd: 0 })
  }
  function tick(frames, input) {
    for (let i = 0; i < frames; i++) g.simulate(1 / 60, { x: 0, y: 0, ...input })
  }
  return { g, p, place, tick }
}

// Each row gives the counter, starting distance, delay after the first
// warning (frames at 60 Hz), input and how many frames to hold it.
const duels = {
  bull: ['横移避开冲锋', 6, 0, { x: 1 }, 33],
  wing: ['跳过扇形飞弹', 6, 57, { jump: true }, 1],
  frost: ['跳过扩散冰环', 6, 71, { jump: true }, 1],
  spore: ['走出持续孢雾', 6, 0, { x: 1 }, 40],
  frog: ['离开跃击落点', 6, 0, { x: 1 }, 36],
  brawl: ['后撤避开连拳', 2, 0, { y: -1 }, 58],
  hex: ['近战打断汲魂', 2, 25, { attack: true }, 1],
  ember: ['连续跑过三次落点', 6, 0, { y: -1 }, 164],
  shade: ['现身后离开背刺位置', 6, 28, { x: 1 }, 26],
  prism: ['迎着光束翻滚', 6, 78, { dash: true, x: -1 }, 1]
}

function duel(key, check) {
  const [counter, distance, delay, input, hold] = duels[key]
  for (const defend of [false, true]) {
    const { p, place, tick } = encounter(key)
    const m = place(key, distance)
    if (key === 'hex') m.hp -= 30
    const before = m.hp
    tick(1)
    const move = key === 'hex' ? 'cast' : beasts[key].move
    if (m.action?.move !== move) throw new Error(m.name + ' 未发动 ' + move)
    tick(delay)
    tick(hold, defend ? input : undefined)
    // Let late effects land, including the third meteor after recovery.
    tick(174 - delay - hold)
    if (defend) {
      check(p.hp === p.maxHp && (key !== 'hex' || m.hp < before), m.name + ' · ' + counter)
    } else {
      const damage = p.maxHp - p.hp
      const repeated = ['brawl', 'spore', 'ember'].includes(key)
      check(
        damage >= m.attack * (repeated ? 2 : 1),
        m.name + ' · 站定会受到' + (repeated ? '多次' : '') + '伤害'
      )
      if (key === 'hex') check(m.hp > before, '巫医汲魂命中后回复自身生命')
    }
  }
}

function healing(check) {
  for (const interrupt of [false, true]) {
    const { place, tick } = encounter('hex', 'imp')
    const hex = place('hex', 2)
    const ally = place('imp', 9)
    ally.hp -= 25
    const before = ally.hp
    tick(26)
    if (hex.action?.move !== 'heal') throw new Error('巫医未选择受伤同伴')
    tick(1, { attack: interrupt })
    tick(77)
    if (interrupt) check(hex.hp < hex.maxHp && ally.hp === before, '击中巫医可打断同伴治疗')
    else check(ally.hp === ally.maxHp, '巫医可治疗受伤同伴且不超过生命上限')
  }
}

function clearHunt(check) {
  const keys = Object.keys(duels)
  const { g, p, place, tick } = encounter(...keys)
  const potions = p.potions
  // Keep the entire roster for the kill counter. Bring one enemy at a time
  // into the active radius and defeat it with ordinary movement and strikes.
  for (const key of keys) place(key, 62)
  function fight(key) {
    const m = place(key, 2)
    for (let i = 0; i < 300 && m.hp && p.hp; i++) {
      const d = Math.hypot(m.x - p.x, m.z - p.z)
      const toward = d > 2 ? { x: (m.x - p.x) / d, y: (p.z - m.z) / d } : {}
      tick(1, { ...toward, attack: d < 3 })
    }
    if (!m.dead || m.hp || m.action) throw new Error(m.name + ' 未正常退场')
    const hp = p.hp
    tick(115)
    check(p.hp === hp, m.name + ' · 击败后无残留伤害')
    Object.assign(p, { x: 0, z: 32 })
  }
  fight('bull')
  fight('wing')
  verifyHunts(check, g)
  const level = p.level
  check(level > 1 && p.potions === potions + 1, '击败两只异兽后获得经验和一瓶药剂')

  // Die in a still-active cloud at the respawn point during the frog's leap.
  const spore = place('spore', 6)
  const frog = place('frog', 6, 3)
  frog.hp -= 10
  p.hp = 1
  tick(130)
  check(g.phase === 'lost' && frog.lift > 0 && spore.action?.fired, '毒雾致命时蛙骑仍在空中')
  g.respawn()
  check(
    g.kills === 2 &&
      g.mobs.filter((m) => m.dead && !m.hp).length === 2 &&
      p.level === level &&
      p.potions === potions + 1,
    '重试保留击败记录、等级和奖励'
  )
  check(
    [frog, spore].every(
      (m) =>
        !m.action &&
        !m.aggro &&
        !m.phasing &&
        !m.lift &&
        m.hp === m.maxHp &&
        m.x === m.home.x &&
        m.z === m.home.z
    ),
    '重试清除施法和腾空，存活异兽满血归位'
  )
  g.started = false
  tick(180)
  check(g.phase === 'play' && !p.invul && p.hp === p.maxHp, '重试无敌结束后，旧毒雾不再造成伤害')
  g.started = true
  for (const key of ['frog', 'spore']) place(key, 62)
  for (const key of keys.slice(2)) fight(key)
  check(
    g.kills === 10 && p.potions === potions + 5 && !g.active.some(Boolean),
    '十种异兽清场奖励五瓶药剂，不误触风印'
  )
}

export function testHunts(check) {
  check(
    Object.keys(beasts).length === 10 && Object.keys(beasts).every((k) => duels[k]),
    '十种异兽均有独立对战用例'
  )
  for (const key of Object.keys(duels)) duel(key, check)
  healing(check)
  clearHunt(check)
}
