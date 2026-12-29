import { Vector3 } from 'three'
import { height } from './land.js'
import { icon } from './icons.js'
import { atlas, hunts } from './map.js'
import { beasts } from './bestiary.js'
import { party } from './party.js'

const el = (id) => document.getElementById(id)
const glyphs = {
  wind: ['blade', 'skill'],
  snow: ['blade', 'ice'],
  archer: ['bow', 'pierce'],
  mage: ['shaft', 'stars'],
  rogue: ['daggers', 'ambush']
}
const actions = [
  ['heal', 'potion', 'Q', '药剂'],
  ['dash', 'dash', 'Shift', '翻滚'],
  ['skill', 'skill', 'E', '角色技能'],
  ['attack', 'blade', 'J', '普通攻击'],
  ['jump', 'jump', '空格', '跳跃'],
  ['lock', 'target', 'F', '锁定']
]
function markup() {
  return `
  <div id="vignette"></div><div id="blood"></div>
  <div id="labels"></div>
  <div id="team">
  <header id="status">
    <button id="face" data-cmd="swap" title="切换至下一位角色 (Tab)" aria-label="切换至下一位角色">
      <i id="avatar" class="portrait"></i><span>${icon('swap')}<b>Tab</b></span>
    </button>
    <section>
      <div class="title"><strong id="hero">岚</strong><span id="job"></span><span id="level">Lv. 1</span><small id="hpText"></small></div>
      <div class="bar hp"><div id="hp"></div></div>
      <div class="bar energy"><div id="energy"></div></div>
      <div class="bar xp"><div id="xp"></div></div>
    </section>
  </header>
  <div id="party" role="group" aria-label="选择出战角色">
    ${party
      .map(
        (
          a,
          i
        ) => `<button data-cmd="hero${i}" aria-label="切换至${a.job}${a.name}" title="${i + 1} · ${a.name} · ${a.job}　${a.skill}（冷却 ${a.cooldown} 秒）">
      <i class="portrait" data-hero="${a.key}"></i><span hidden></span><b>${i + 1}</b>
    </button>`
      )
      .join('')}
  </div>
  <button id="quest" data-cmd="map">${icon('seal')}<div>
    <strong id="questName">遗迹的回响</strong><b id="count"></b>
    <span id="objective">清除守卫，击败首领点亮风印</span></div>
  </button>
  <button id="hunt" data-cmd="map" hidden><i>↑</i><span></span></button>
  </div>
  <aside>
    <nav>
      <button data-cmd="sound" id="sound" title="开关声音" aria-label="开关声音">${icon('sound')}</button>
      <button data-cmd="pause" title="暂停 (Esc)" aria-label="暂停">${icon('pause')}</button>
    </nav>
    <button id="map" data-cmd="map" title="查看全图 (M)" aria-label="查看地图"><canvas id="radar" width="356" height="356"></canvas>
      <span class="north">N</span><small>M</small><em id="zone">风眠原</em>
    </button>
  </aside>
  <div id="boss" hidden>
    <div class="bossTitle"><span id="bossStage"></span><strong id="bossName"></strong><b id="bossPct"></b></div>
    <div class="bar"><div id="bossHP"></div></div>
    <div id="bossAlert" hidden><b></b><span></span><i></i></div>
  </div>
  <div id="keys"><span><kbd>W A S D</kbd> 移动</span><span>${icon('mouse')}拖动视角</span><span><kbd>空格</kbd> 跳跃</span><span><kbd>F</kbd> 锁定</span><button data-cmd="map"><kbd>M</kbd> 追踪</button><button data-cmd="book"><kbd>C</kbd> 图鉴</button></div>
  <div id="stick"><i></i></div>
  <div id="actions">${actions
    .map(
      ([cmd, id, key, title]) => `
    <button data-cmd="${cmd}" id="${cmd}" aria-label="${title}" title="${title} (${key})">
      ${icon(id)}<i hidden></i><b>${key}</b>${cmd === 'heal' ? '<em id="potions">3</em>' : ''}${cmd === 'skill' ? '<span id="skillName"></span>' : ''}
    </button>`
    )
    .join('')}
  </div>
  <div id="toast"></div>
  <div id="veil" hidden><section id="dialog">
    <small>W I N D F A L L</small><h1 id="heading"></h1><div id="details"></div>
    <footer><button data-cmd="resume" id="resume">继续探索</button><button data-cmd="book" id="book">角色图鉴</button><button data-cmd="restart" id="restart">重新开始</button></footer>
  </section></div>`
}

export function hud() {
  const root = document.createElement('div')
  root.id = 'hud'
  root.innerHTML = markup()
  document.body.append(root)
  const portraits = Array.from(el('party').querySelectorAll('button'))
  const touch = window.matchMedia('(pointer: coarse)')
  const boss = el('boss'),
    alert = el('bossAlert')
  let focus = null,
    stage = 0
  function showBoss(m) {
    if (m !== focus) {
      focus = m
      boss.hidden = !m
      root.classList.toggle('duel', !!m)
      stage = 0
      if (m) {
        el('bossName').textContent = m.name
        boss.style.setProperty('--tint', '#' + (m.tint ?? 0xffbd73).toString(16).padStart(6, '0'))
        boss.classList.toggle('warden', !!m.warden)
      }
    }
    if (!m) return
    if (stage !== (m.stage || 1)) {
      stage = m.stage || 1
      el('bossStage').textContent = !m.warden ? '圣殿' : stage === 2 ? '二阶段' : '一阶段'
      boss.classList.toggle('awakened', stage === 2)
    }
    const ratio = m.hp / m.maxHp
    el('bossHP').style.transform = 'scaleX(' + ratio + ')'
    const pct = Math.ceil(ratio * 100) + '%'
    if (el('bossPct').textContent !== pct) el('bossPct').textContent = pct
    const a = m.action
    const warning = a?.impact > 0 && !a.fired
    if (alert.hidden === warning) alert.hidden = !warning
    if (!warning) return
    const fire = a.move === 'cast'
    const name = a.label || (fire ? '三重焰' : '重击')
    const hint = a.hint || (m.warden ? '' : fire ? '侧向翻滚' : '跳起躲避')
    const [skill, counter, progress] = alert.children
    if (name !== skill.textContent) skill.textContent = name
    if (hint !== counter.textContent) counter.textContent = hint
    progress.style.transform = 'scaleX(' + Math.min(1, a.time / a.impact) + ')'
  }
  const drawMap = atlas(),
    vec = new Vector3(),
    labels = [],
    numbers = []
  let timer = 0,
    lastPortrait = -1,
    prev = 'play',
    lastMap = -1,
    target = null
  function equip(index) {
    const hero = party[index]
    el('hero').textContent = hero.name
    el('avatar').dataset.hero = hero.key
    el('job').textContent = hero.job
    el('skillName').textContent = hero.skill
    el('actions').dataset.hero = hero.key
    el('actions').style.setProperty('--accent', '#' + hero.color.toString(16).padStart(6, '0'))
    const [weapon, skill] = glyphs[hero.key]
    function setButton(id, art, title) {
      const button = el(id)
      button.querySelector('svg').outerHTML = icon(art)
      button.title = title
      button.setAttribute('aria-label', title)
    }
    setButton('attack', weapon, hero.weapon + ' · 普通攻击 (J)')
    setButton('skill', skill, hero.skill + ' (E) · 冷却 ' + hero.cooldown + ' 秒')
    portraits.forEach((button, i) => button.setAttribute('aria-pressed', String(i === index)))
    lastPortrait = index
  }
  function number(a, value, type) {
    const node = document.createElement('strong')
    node.className = 'num ' + type
    node.textContent = (type === 'hurt' ? '−' : '') + value
    el('labels').append(node)
    numbers.push({
      node,
      x: a.x + (Math.random() - 0.5) * 0.64,
      z: a.z,
      y: height(a.x, a.z) + (a.scale || 1) * 1.53 + (a.lift || 0),
      life: 0
    })
  }
  function notice(text) {
    el('toast').textContent = text
    el('toast').classList.add('on')
    timer = 2.38
  }
  // Reserve the corners without measuring every moving nameplate on every frame.
  const corners = [el('team'), el('map'), root.querySelector('nav'), el('boss')]
  let occupied = []
  function measure() {
    occupied = corners.map((node) => node.getBoundingClientRect()).filter((r) => r.width)
  }
  const layout = new ResizeObserver(measure)
  corners.forEach((node) => layout.observe(node))
  addEventListener('resize', measure)
  const badges = []
  function position(node, x, y, z, camera, off = 0, enemy = null) {
    vec.set(x, y, z).project(camera)
    if (vec.z <= 0 || vec.z >= 1 || Math.abs(vec.x) >= 1.2 || Math.abs(vec.y) >= 1.2) {
      node.hidden = true
      return
    }
    let px = ((1 + vec.x) * innerWidth) / 2,
      py = ((1 - vec.y) * innerHeight) / 2 + off
    if (enemy) {
      const guard = enemy.boss || enemy.site >= 0
      const height = enemy.action?.label ? 55 : guard && innerWidth > 860 ? 53 : 31
      let top = 6
      for (const rect of occupied) {
        if (px > rect.right && px < rect.right + 44 && py - height < rect.bottom) px = rect.right + 44
        if (px + 42 > rect.left && px - 42 < rect.right) top = Math.max(top, rect.bottom + 6)
      }
      if (px < 0 || px > innerWidth || (top > 6 && py < top - 25 && !enemy.action?.label)) {
        node.hidden = true
        return
      }
      px = Math.max(43, Math.min(innerWidth - 43, px))
      py = Math.max(top + height, py)
      const nearby = badges.filter((b) => Math.abs(b.x - px) < 88)
      const free = (y) => nearby.every((b) => y - height >= b.y || y <= b.y - b.height)
      if (!free(py)) {
        const above = Math.min(...nearby.map((b) => b.y - b.height))
        const below = Math.max(...nearby.map((b) => b.y + height))
        if (above >= top + height && py - above < 68) py = above
        else if (below - py < 68) py = below
      }
      badges.push({ x: px, y: py, height })
    }
    node.hidden = false
    node.style.transform =
      'translate(' + Math.round(px) + 'px,' + Math.round(py) + 'px) translate(-50%,-100%)'
  }
  function showMap(g) {
    const monsters = hunts(g)
    const panel = el('quarry')
    el('hunted').textContent = '击败 ' + monsters.filter((m) => !m.hp).length + ' / ' + monsters.length
    panel.innerHTML = monsters
      .map(
        (m, i) =>
          `<button data-hunt="${i}" ${m.hp ? '' : 'disabled'} title="${m.hp ? beasts[m.key].hint : '已击败'}">
        <b>${i + 1}</b>${m.name}<span>${m.hp ? beasts[m.key].skill : '已击败'}</span>
      </button>`
      )
      .join('')
    function select() {
      panel.querySelectorAll('button').forEach((b, i) => {
        b.setAttribute('aria-pressed', String(monsters[i] === target))
      })
      el('trail').textContent = target
        ? target.name + ' · ' + beasts[target.key].hint
        : '选择名字可追踪异兽，再点一次取消'
      drawMap(el('world'), g, true, target)
      lastMap = -1
    }
    panel.onclick = (e) => {
      const button = e.target.closest('[data-hunt]')
      if (!button || button.disabled) return
      const m = monsters[Number(button.dataset.hunt)]
      target = m === target ? null : m
      select()
    }
    select()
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
    const hero = party[g.p.index]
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
      map: `<div id="survey">
        <div><canvas id="world" width="960" height="960"></canvas>
          <div class="mapkey"><span>◆ 风印</span><span>● 敌人</span><span>■ 宝箱</span>
            <span><svg viewBox="0 0 20 16" width="14" fill="currentColor"><path d="M0 2 6 6 10 0 14 6 20 2 17 15H3Z"/></svg>首领</span>
          </div>
        </div>
        <section><h2>异兽追踪 <b id="hunted"></b></h2>
          <div id="quarry"></div>
          <div id="trail" aria-live="polite"></div>
        </section>
      </div>`,
      paused: `<p>清除每座遗迹的三名守卫，首领就会现身。<br>击败首领点亮风印，集齐三枚后挑战北方的焚日巨像。<br>全图可追踪十种异兽，每击败两只可获得一瓶药剂。</p>
        <div class="help"><div>移动 / 转动视角<b>WASD / 鼠标拖动</b></div>
        <div>连续攻击 / 锁定<b>按住 J 或连续点击 / F</b></div><div>翻滚 / 跳跃<b>Shift / 空格</b></div>
        <div>角色技能 / 药剂<b>E / Q</b></div><div>指定角色 / 轮换<b>数字 1–5 / Tab</b></div>
        <div>地图 / 角色图鉴 / 暂停<b>M / C / Esc</b></div></div>
        <p class="mobileHelp">左摇杆移动，拖动转向，按住武器连续攻击。点小头像选角色，点大头像轮换。点小地图可追踪异兽。</p>
        <p class="heroHelp">${hero.name} · ${hero.weapon}　${hero.skill} · 冷却 ${hero.cooldown} 秒<br>${hero.hint}</p>
        <p>${summary}</p>`,
      lost: '<p>风印、宝箱和等级将保留。<br>红圈亮起后翻滚，可以躲开重击。</p>',
      won: `<p>巨像已倒下，圣殿再次迎来长风。</p><p>${summary}<br>用时 ${Math.floor(g.elapsed / 60)} 分 ${Math.floor(g.elapsed % 60)} 秒</p>`,
      confirm: '<p>本次探索的风印、等级和宝箱进度将清空。</p>'
    }[phase]
    if (map) showMap(g)
  }
  function update(g, camera, dt) {
    if (prev !== g.phase) {
      overlay(g)
      prev = g.phase
    }
    if (g.phase !== 'play') return
    const p = g.p
    if (lastPortrait !== p.index) equip(p.index)
    portraits.forEach((button, i) => {
      const seconds = Math.ceil(p.cooldowns[i])
      const display = button.querySelector('span')
      const ready = seconds === 0
      if (display.hidden !== ready) display.hidden = ready
      if (seconds && display.textContent !== String(seconds)) display.textContent = seconds
    })
    if ((timer -= dt) <= 0) el('toast').classList.remove('on')
    el('hp').style.transform = 'scaleX(' + p.hp / p.maxHp + ')'
    el('energy').style.transform = 'scaleX(' + p.stamina / 100 + ')'
    el('xp').style.transform = 'scaleX(' + p.xp / p.xpGoal + ')'
    el('hpText').textContent = p.hp + ' / ' + p.maxHp
    el('level').textContent = 'Lv. ' + p.level
    el('potions').textContent = p.potions
    el('zone').textContent = g.zone
    el('blood').style.opacity = Math.min(1, p.hurt * 2.4)
    showBoss(g.focus)
    const seals = g.active.slice(0, 3).filter(Boolean).length
    const mission =
      g.encounter ||
      (g.won
        ? {
            title: '日轮重燃',
            detail: '寻访散落的宝箱',
            count: g.caches.filter((c) => c.open).length + ' / 6'
          }
        : seals === 3
          ? { title: '最后的守卫', detail: '前往北方，击败焚日巨像', count: '' }
          : { title: '遗迹的回响', detail: '清除守卫，击败首领点亮风印', count: seals + ' / 3' })
    const kind = mission.kind || 'explore'
    if (el('quest').dataset.kind !== kind) el('quest').dataset.kind = kind
    el('questName').textContent = mission.title
    el('objective').textContent =
      kind === 'fight' && touch.matches ? '按住右侧攻击键 · 点按技能键' : mission.detail
    el('count').textContent = mission.count
    for (const id of ['skill', 'dash']) {
      const secs = p[id]
      const mask = el(id).querySelector('i')
      mask.hidden = !secs
      mask.textContent = secs > 0 ? secs.toFixed(1) : ''
    }
    el('lock').classList.toggle('locked', !!g.lock)
    if (target && !target.hp) target = null
    el('hunt').hidden = !target
    if (target) {
      const dx = target.x - p.x,
        dz = target.z - p.z
      const meters = Math.round(Math.hypot(dx, dz))
      el('hunt').firstChild.style.transform = 'rotate(' + (Math.atan2(dx, -dz) - g.cam.yaw) + 'rad)'
      el('hunt').lastChild.textContent = target.name + '　' + meters + ' 米'
    }
    if (g.time - lastMap > 0.045) {
      lastMap = g.time
      drawMap(el('radar'), g, false, target)
    }
    badges.length = 0
    for (const m of g.mobs) {
      let node = labels[m.id]
      const d = Math.hypot(m.x - p.x, m.z - p.z)
      if (!m.hp || m.warden || (m.boss ? seals === 3 || d > 21 : d > 15)) {
        if (node) node.hidden = true
        continue
      }
      if (!node) {
        node = document.createElement('div')
        const guardian = m.site >= 0 && !m.boss
        node.className = 'enemy' + (guardian ? ' guardian' : m.boss ? ' sealed' : '')
        const badge = m.boss ? '封印中' : guardian ? '守卫' : ''
        node.innerHTML =
          '<strong hidden></strong>' +
          (badge ? '<small>' + badge + '</small>' : '') +
          '<span>' +
          m.name +
          '</span><div><i></i></div><em></em>'
        labels[m.id] = node
        el('labels').append(node)
      }
      position(node, m.x, height(m.x, m.z) + m.scale * 1.9 + 0.16 + (m.lift || 0), m.z, camera, 0, m)
      const callout = node.firstChild
      const label = m.action?.label || ''
      callout.hidden = !label
      if (callout.textContent !== label) callout.textContent = label
      node.classList.toggle('quarry', target === m)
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
