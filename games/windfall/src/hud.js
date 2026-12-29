import { Vector3 } from 'three'
import { height, sites } from './land.js'
import { icon } from './icons.js'
import { atlas } from './map.js'

const el = (id) => document.getElementById(id)
const actions = [
  ['heal', 'potion', 'Q', '药剂'],
  ['dash', 'dash', 'Shift', '翻滚'],
  ['skill', 'skill', 'E', '风暴斩'],
  ['attack', 'blade', 'J', '普通攻击'],
  ['jump', 'jump', '空格', '跳跃'],
  ['lock', 'target', 'F', '锁定']
]
function markup() {
  return `
  <div id="vignette"></div><div id="blood"></div>
  <div id="labels"></div>
  <header id="status">
    <button id="face" data-cmd="swap" title="切换剑士 (Tab)" aria-label="切换剑士">
      <i id="avatar"></i><span>${icon('swap')}<b>Tab</b></span>
    </button>
    <section>
      <div class="title"><strong id="hero">岚</strong><span id="level">Lv. 1</span><small id="hpText"></small></div>
      <div class="bar hp"><div id="hp"></div></div>
      <div class="bar energy"><div id="energy"></div></div>
      <div class="bar xp"><div id="xp"></div></div>
    </section>
  </header>
  <button id="quest" data-cmd="map">${icon('seal')}<div><strong id="questName">遗迹的回响</strong><div><span id="objective">点亮三处风印</span><b id="count"></b></div></div></button>
  <aside>
    <nav>
      <button data-cmd="sound" id="sound" title="开关声音" aria-label="开关声音">${icon('sound')}</button>
      <button data-cmd="pause" title="暂停 (Esc)" aria-label="暂停">${icon('pause')}</button>
    </nav>
    <button id="map" data-cmd="map" title="查看全图 (M)" aria-label="查看地图"><canvas id="radar" width="356" height="356"></canvas>
      <span class="north">N</span><small>M</small><em id="zone">风眠原</em>
    </button>
  </aside>
  <div id="boss" hidden>焚日巨像<div class="bar"><div id="bossHP"></div></div></div>
  <div id="keys"><span><kbd>W A S D</kbd> 移动</span><span>${icon('mouse')}拖动视角</span><span><kbd>空格</kbd> 跳跃</span><span><kbd>F</kbd> 锁定</span></div>
  <div id="stick"><i></i></div>
  <div id="actions">${actions
    .map(
      ([cmd, id, key, title]) => `
    <button data-cmd="${cmd}" id="${cmd}" aria-label="${title}" title="${title} (${key})">
      ${icon(id)}<i hidden></i><b>${key}</b>${cmd === 'heal' ? '<em id="potions">3</em>' : ''}
    </button>`
    )
    .join('')}
  </div>
  <div id="toast"></div>
  <div id="veil" hidden><section id="dialog">
    <small>W I N D F A L L</small><h1 id="heading"></h1><div id="details"></div>
    <footer><button data-cmd="resume" id="resume">继续探索</button><button data-cmd="book" id="book">动作对照</button><button data-cmd="restart" id="restart">重新开始</button></footer>
  </section></div>`
}

export function hud() {
  const root = document.createElement('div')
  root.id = 'hud'
  root.innerHTML = markup()
  document.body.append(root)
  const drawMap = atlas(),
    vec = new Vector3(),
    labels = [],
    numbers = []
  let timer = 0,
    lastPortrait = -1,
    prev = 'play',
    lastMap = -1
  function number(a, value, type) {
    const node = document.createElement('strong')
    node.className = 'num ' + type
    node.textContent = (type === 'hurt' ? '−' : '') + value
    el('labels').append(node)
    numbers.push({
      node,
      x: a.x + (Math.random() - 0.5) * 0.64,
      z: a.z,
      y: height(a.x, a.z) + (a.scale || 1) * 1.53,
      life: 0
    })
  }
  function notice(text) {
    el('toast').textContent = text
    el('toast').classList.add('on')
    timer = 2.38
  }
  function position(node, x, y, z, camera, off = 0) {
    vec.set(x, y, z).project(camera)
    const visible = vec.z > 0 && vec.z < 1 && Math.abs(vec.x) < 1.2 && Math.abs(vec.y) < 1.2
    node.hidden = !visible
    if (visible)
      node.style.transform =
        'translate(' +
        Math.round(((1 + vec.x) * innerWidth) / 2) +
        'px,' +
        Math.round(((1 - vec.y) * innerHeight) / 2 + off) +
        'px) translate(-50%,-100%)'
    return visible
  }
  function overlay(g) {
    const phase = g.phase
    el('veil').hidden = phase === 'play'
    if (phase === 'play' || phase === 'book') return
    el('book').hidden = phase !== 'paused'
    const map = phase === 'map'
    el('dialog').classList.toggle('large', map)
    el('heading').textContent = {
      paused: '逐风遗迹',
      map: '风眠原全图',
      lost: '风息之时',
      won: '日轮重燃',
      confirm: '重新开始？'
    }[phase]
    el('resume').textContent = { lost: '返回风眠原', map: '收起地图', confirm: '取消' }[phase] || '继续探索'
    el('restart').hidden = map
    el('restart').textContent = phase === 'confirm' ? '确认重开' : '重新开始'
    const summary =
      '击败 ' +
      g.kills +
      ' 个敌人　·　宝箱 ' +
      g.caches.filter((c) => c.open).length +
      ' / ' +
      g.caches.length +
      '　·　等级 ' +
      g.p.level
    el('details').innerHTML = {
      map: `<canvas id="world" width="960" height="960"></canvas><p>金色菱形为风印，红点为敌人，方形为宝箱。</p>`,
      paused: `<p>击败各遗迹的三名守卫，点亮风印。<br>三印齐明，前往北方日轮圣殿挑战焚日巨像。</p>
        <div class="help"><div>移动 / 转动视角<b>WASD / 鼠标拖动</b></div>
        <div>三段连击<b>按住 J 或连续点击</b></div><div>翻滚 / 跳跃<b>Shift / 空格</b></div>
        <div>风暴斩 / 药剂<b>E / Q</b></div><div>切换剑士 / 锁定<b>Tab / F</b></div>
        <div>地图 / 动作对照 / 暂停<b>M / C / Esc</b></div></div>
        <p class="mobileHelp">左摇杆移动，拖动画面转向。按住剑图标连击，点头像切换剑士。点击小地图查看全图。</p>
        <p>${summary}</p>`,
      lost: '<p>风印、宝箱和等级将保留。<br>红圈亮起后翻滚，可以躲开重击。</p>',
      won: `<p>巨像已倒下，圣殿再次迎来长风。</p><p>${summary}<br>用时 ${Math.floor(g.elapsed / 60)} 分 ${Math.floor(g.elapsed % 60)} 秒</p>`,
      confirm: '<p>本次探索的风印、等级和宝箱进度将清空。</p>'
    }[phase]
    if (map) drawMap(el('world'), g, true)
  }
  function update(g, camera, dt) {
    if (prev !== g.phase) {
      overlay(g)
      prev = g.phase
    }
    if (g.phase !== 'play') return
    const p = g.p
    if (lastPortrait !== p.index) {
      el('avatar').style.backgroundImage = 'url("./assets/' + (p.index ? 'snow' : 'wind') + '.webp")'
      el('avatar').classList.toggle('hood', !!p.index)
      el('hero').textContent = p.index ? '澪' : '岚'
      el('skill').classList.toggle('ice', !!p.index)
      lastPortrait = p.index
    }
    if ((timer -= dt) <= 0) el('toast').classList.remove('on')
    el('hp').style.transform = 'scaleX(' + p.hp / p.maxHp + ')'
    el('energy').style.transform = 'scaleX(' + p.stamina / 100 + ')'
    el('xp').style.transform = 'scaleX(' + p.xp / p.xpGoal + ')'
    el('hpText').textContent = p.hp + ' / ' + p.maxHp
    el('level').textContent = 'Lv. ' + p.level
    el('potions').textContent = p.potions
    el('zone').textContent = g.zone
    el('blood').style.opacity = Math.min(1, p.hurt * 2.4)
    el('boss').hidden = !g.focus
    el('boss').classList.toggle('danger', !!g.focus?.action?.impact && !g.focus.action.fired)
    el('boss').dataset.danger = g.focus?.action?.move === 'cast' ? '火球预警' : '重击预警'
    if (g.focus) el('bossHP').style.transform = 'scaleX(' + g.focus.hp / g.focus.maxHp + ')'
    const count = g.active.filter(Boolean).length
    const near = sites.findIndex((a, i) => !g.active[i] && i < 3 && Math.hypot(a.x - p.x, a.z - p.z) < 12)
    el('questName').textContent = g.won
      ? '日轮重燃'
      : count === 3
        ? '最后的守卫'
        : near < 0
          ? '遗迹的回响'
          : sites[near].name
    el('objective').textContent = g.won
      ? '寻访散落的宝箱'
      : count === 3
        ? '前往北方，击败焚日巨像'
        : near < 0
          ? '击败守卫，点亮风印'
          : '击败遗迹守卫'
    el('count').textContent = g.won
      ? g.caches.filter((c) => c.open).length + ' / 6'
      : count === 3
        ? ''
        : (near < 0 ? count : g.mobs.filter((m) => m.site === near && !m.hp).length) + ' / 3'
    for (const id of ['skill', 'dash']) {
      const secs = p[id]
      const mask = el(id).querySelector('i')
      mask.hidden = !secs
      mask.textContent = secs > 0 ? secs.toFixed(1) : ''
    }
    el('lock').classList.toggle('locked', !!g.lock)
    if (g.time - lastMap > 0.045) {
      lastMap = g.time
      drawMap(el('radar'), g)
    }
    for (const m of g.mobs) {
      let node = labels[m.id]
      const d = Math.hypot(m.x - p.x, m.z - p.z)
      if (!m.hp || d > 15 || m.boss) {
        if (node) node.hidden = true
        continue
      }
      if (!node) {
        node = document.createElement('div')
        node.className = 'enemy'
        node.innerHTML = '<span>' + m.name + '</span><div><i></i></div><em></em>'
        labels[m.id] = node
        el('labels').append(node)
      }
      position(node, m.x, height(m.x, m.z) + m.scale * 1.9 + 0.16, m.z, camera)
      node.classList.toggle('tracked', g.lock === m)
      node.classList.toggle('warn', !!m.action?.impact && !m.action.fired)
      node.querySelector('i').style.transform = 'scaleX(' + m.hp / m.maxHp + ')'
    }
    for (let i = numbers.length - 1; i >= 0; i--) {
      const n = numbers[i]
      n.life += dt
      if (n.life > 0.84) {
        n.node.remove()
        numbers.splice(i, 1)
        continue
      }
      position(n.node, n.x, n.y, n.z, camera, -42 * Math.sqrt(n.life))
      n.node.style.opacity = Math.min(1, (0.84 - n.life) * 3)
    }
  }
  return { update, notice, number, muted: (v) => (el('sound').innerHTML = icon(v ? 'mute' : 'sound')) }
}
