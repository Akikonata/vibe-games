import * as T from 'three'
import { createGame } from '../src/game.js'
import { party } from '../src/party.js'
import { saveSlots, snapshot } from '../src/saves.js'
import { dist } from '../src/space.js'

const restore = (index, data) =>
  createGame(new T.Scene(), { play() {} }, { number() {}, notice() {} }, index, data)
const reload = (g) => restore(g.p.index, JSON.parse(JSON.stringify(snapshot(g))))

// The test page can share an origin with real players. Keep every write,
// including intentional corruption and deletion, in a private memory store.
function memory() {
  const data = new Map()
  return {
    getItem: (key) => data.get(key) ?? null,
    setItem(key, value) {
      data.set(key, String(value))
      this.last = key
    },
    removeItem: (key) => data.delete(key)
  }
}

function slots(check) {
  const store = memory()
  const menu = saveSlots(store)
  const positions = []
  for (const i of party.keys()) {
    if (menu.read(i).save) throw new Error('空档载入了角色')
    const g = restore(i)
    g.started = true
    for (let j = 0; j < 6 * (i + 1); j++) g.simulate(1 / 60, { x: 1, y: 0 })
    positions.push(g.p.x)
    if (!menu.write(g)) throw new Error('写入失败 · ' + party[i].name)
  }
  const again = saveSlots(store)
  for (const [i, hero] of party.entries()) {
    const { save } = again.read(i)
    const { p } = restore(i, save)
    check(
      save?.key === hero.key && p.index === i && Math.abs(p.x - positions[i]) < 0.01,
      hero.name + ' · 刷新后恢复本角色之前的位置'
    )
  }
  again.remove(2)
  const reader = saveSlots(store)
  check(
    party.every((hero, i) => (i === 2 ? !reader.read(i).save : reader.read(i).save?.key === hero.key)),
    '仅删除弓箭手存档，其他四个角色保留进度'
  )
  const wrong = restore(2, reader.read(0).save)
  check(wrong.p.index === 2 && wrong.p.x === 0 && wrong.p.z === 32, '错误职业的存档不能套用到新角色')
  const other = saveSlots(store)
  other.read(0)
  const current = restore(0, reader.read(0).save)
  current.simulate(1 / 60, { x: 1, y: 0 })
  if (!reader.write(current)) throw new Error('无法续写角色进度')
  const slotKey = store.last
  const latest = store.getItem(slotKey)
  check(
    !other.write(restore(0)) && !other.remove(0) && store.getItem(slotKey) === latest,
    '过期标签页不能覆盖或删除其他标签页更新过的进度'
  )
  store.setItem(slotKey, JSON.stringify({ ...snapshot(current), version: -1 }))
  const legacy = saveSlots(store)
  check(legacy.read(0).problem && !legacy.write(current), '不兼容的存档版本受到写入保护')
  store.setItem(slotKey, '{')
  const broken = saveSlots(store)
  const { save, problem } = broken.read(0)
  check(
    !save && problem && !broken.write(current) && store.getItem(slotKey) === '{',
    '损坏存档不会被空白开局自动覆盖'
  )
  broken.remove(0)
  check(
    !broken.read(0).save && broken.write(restore(0)) && saveSlots(store).read(0).save?.key === party[0].key,
    '损坏存档可在明确删除后重建'
  )
}

function blockedStorage(check) {
  function denied() {
    throw new Error('浏览器禁止使用本地存储')
  }
  const blocked = saveSlots({ getItem: denied, setItem: denied, removeItem: denied })
  const g = restore(3)
  g.started = true
  g.simulate(1 / 60, { x: 1, y: 0 })
  const initial = blocked.read(3)
  check(initial.temporary && !blocked.write(g) && blocked.message, '浏览器拒绝持久化时选角和游戏中均有提示')
  const { save, temporary } = blocked.read(3)
  check(
    temporary && restore(3, save).p.x === g.p.x && !blocked.read(4).save,
    '本页临时进度可恢复，只属于当前法师'
  )
  check(blocked.remove(3) && !blocked.read(3).save, '禁用存储时仍可重开临时角色档')
  // A quota failure creates a temporary copy. A successful save from a
  // different tab must take precedence when revisiting the character list.
  const store = memory()
  const full = saveSlots({ ...store, setItem: denied })
  const other = saveSlots(store)
  full.read(3)
  other.read(3)
  if (full.write(g) || !full.read(3).temporary) throw new Error('存储已满时临时档异常')
  g.simulate(1 / 60, { x: 1, y: 0 })
  if (!other.write(g)) throw new Error('另一标签页写入失败')
  const updated = full.read(3)
  check(!updated.temporary && updated.save?.x === g.p.x, '其他标签页保存后，旧临时档不再遮住新进度')
}

export function verifyDeath(check, g) {
  const copy = reload(g)
  check(
    copy.phase === 'play' && copy.p.hp === copy.p.maxHp && copy.p.x === 0 && copy.p.z === 32,
    '阵亡结算中保存，下次进入时回到出生点满血复活'
  )
}

export function verifyWarden(check, g, m) {
  const copy = reload(g)
  const live = copy.mobs.filter((v) => v.site === m.site && v.hp)
  const boss = live[0]
  check(
    live.length === 1 &&
      boss.warden &&
      boss.key === m.key &&
      boss.stage === 1 &&
      boss.hp === m.maxHp &&
      !copy.active[m.site] &&
      !copy.won &&
      copy.kills === g.kills,
    m.name + ' · 二阶段存档恢复时只重置首领，守卫保持清除'
  )
  copy.started = true
  for (let i = 0; i < 15; i++) copy.simulate(1 / 60)
  check(copy.focus === boss && copy.encounter?.kind === 'warden', m.name + ' · 读档后可立即继续挑战')
  for (let i = 0; i < 300 && !boss.action; i++) copy.simulate(1 / 60)
  check(boss.action?.impact && Number.isFinite(boss.round), m.name + ' · 读档后的出招顺序和预警正常')
}

export function verifyHunts(check, g) {
  const copy = reload(g)
  const killed = copy.mobs.filter((m) => m.skill && !m.hp)
  check(
    killed.length === 2 &&
      killed.every((m) => ['bull', 'wing'].includes(m.key)) &&
      copy.p.potions === g.p.potions &&
      copy.p.level === g.p.level &&
      copy.kills === g.kills,
    '读档恢复已击败的异兽、等级和药剂，不重复发奖'
  )
}

export function testSaves(check, g) {
  const copy = reload(g)
  check(
    copy.won &&
      copy.active.every(Boolean) &&
      copy.phase === 'play' &&
      copy.kills === g.kills &&
      !copy.mobs.some((m) => m.site >= 0 && m.hp),
    '读档保留三枚风印、已击败的首领和通关状态'
  )
  check(
    ['level', 'xp', 'xpGoal', 'maxHp', 'hp', 'potions'].every((k) => copy.p[k] === g.p[k]) &&
      dist(copy.p, g.p) < 0.01,
    '读档恢复等级、经验、血量、药剂和当前位置'
  )
  const potions = copy.p.potions
  copy.started = true
  for (let i = 0; i < 30; i++) copy.simulate(1 / 60)
  check(
    copy.caches.every((c, i) => c.open === g.caches[i].open) && copy.p.potions === potions,
    '已开启的宝箱不会在读档后重复发奖'
  )
  check(
    copy.elapsed === g.elapsed && copy.cam.yaw === g.cam.yaw && copy.cam.pitch === g.cam.pitch,
    '读档保留当前角色的游玩时长与镜头方向'
  )
  slots(check)
  blockedStorage(check)
}
