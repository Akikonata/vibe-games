import { party } from './party.js'
import { camp } from './camp.js'
import { icon } from './icons.js'

const classes = [
  ['blade', 'skill', '近战 · 连击', '三段挥斩，末段回旋破阵', '剑风横扫周围，造成高额伤害'],
  ['blade', 'ice', '近战 · 控制', '快速连斩，末段横扫身侧', '冰霜斩击，减速范围内的普通敌人'],
  ['bow', 'pierce', '远程 · 穿透', '边跑边射，射程 18 米', '蓄力贯穿一列敌人，射程 22 米'],
  ['shaft', 'stars', '远程 · 范围', '火球在命中时爆炸，波及周围', '召唤星阵，连续轰击同一区域三次'],
  ['daggers', 'ambush', '近战 · 爆发', '双匕连刺，背后命中伤害翻倍', '闪至敌人背后突刺，空放时向前突进']
]
const diamond = '<i class="cutGem"></i>'
const nameplate = `<svg viewBox="0 0 70 76" fill="none" stroke="currentColor" stroke-width="1.5" aria-hidden="true">
 <path d="M35 2 42 24 64 29 45 45 35 72 25 45 6 29 28 24Z"/>
 <circle cx="35" cy="33" r="25"/><path fill="currentColor" stroke="none" d="M35 3 39 28 66 30 41 36 35 68 29 36 4 30 31 28Z"/>
 <path fill="#34292b" d="M35 22 40 32 35 43 30 32Z"/><path d="M6 17 18 21M64 17 52 21M9 52 20 46M61 52 50 46"/>
</svg>`
function duration(seconds) {
  return [Math.floor(seconds / 3600), Math.floor(seconds / 60) % 60, Math.floor(seconds) % 60]
    .map((n) => String(n).padStart(2, '0'))
    .join(':')
}

export function selection(view, slots, sound, mute, enter) {
  const stage = camp(view)
  const menu = document.createElement('main')
  menu.id = 'campScreen'
  menu.hidden = true
  menu.innerHTML = `
    <div class="campLogo">${nameplate}<div><h1>逐风遗迹</h1><span>WINDFALL</span></div></div>
    <button id="campSound" aria-label="开关声音"></button>
    <section class="campRoster" aria-label="选择角色">
      <h2>选择角色<span></span>${diamond}</h2>
      <div id="slots">${party
        .map(
          (hero, i) => `
        <button data-slot="${i}" aria-pressed="false">
          <i class="portrait" data-hero="${hero.key}"></i>
          <span><strong>${hero.name}</strong><small>${hero.job}</small></span>
          <b></b>${diamond}
        </button>`
        )
        .join('')}</div>
    </section>
    <div id="turntable" aria-label="拖动旋转角色"></div>
    <div class="campControls">
      <span><svg viewBox="0 0 40 24" fill="none" stroke="currentColor" stroke-width="1.7"><path d="M12 20C0 18 0 11 8 8Q20 3 32 8C41 11 38 18 24 20L29 16M24 20 29 23"/><path d="M20 2V16M16 6 20 2 24 6"/></svg>拖动旋转</span>
      <button id="demoSkill"><i></i>预览招式</button>
    </div>
    <section class="campInfo" aria-live="polite">
      <div class="campRole"><strong id="campName"></strong><div><b id="campJob"></b><small id="combatStyle"></small></div></div>
      <div class="campRule">${diamond}</div>
      <div id="gear"></div>
      <div id="journey"></div>
      <button id="enterGame"><span></span><i>›</i></button>
      <button id="erase" hidden>重置<span>此角色</span>存档</button>
    </section>
    <div id="campNote" role="status"></div>
    <dialog id="confirmErase">
      <form method="dialog"><h2></h2><p></p>
        <div><button value="cancel" autofocus>取消</button><button value="erase">确认重置</button></div>
      </form>
    </dialog>`
  document.body.append(menu)
  const $ = (id) => menu.querySelector('#' + id)
  const buttons = Array.from(menu.querySelectorAll('[data-slot]'))
  const modal = $('confirmErase'),
    start = $('enterGame')
  let index = 0,
    rows = [],
    drag = null,
    loaded = 0,
    muted = false
  function load() {
    rows = party.map((h, i) => {
      const row = slots.read(i)
      const { save, problem } = row
      const status = problem ? '无法读取' : save ? 'Lv. ' + save.level : '新冒险'
      buttons[i].querySelector('b').textContent = status
      buttons[i].setAttribute('aria-label', h.name + ' · ' + h.job + ' · ' + status)
      buttons[i].classList.toggle('hasSave', !!save)
      return row
    })
  }
  function progress(x) {
    loaded = x
    if (menu.hidden) return
    const { save, problem } = rows[index]
    start.disabled = !!problem || loaded < 1
    start.style.setProperty('--progress', loaded * 100 + '%')
    start.querySelector('span').textContent = problem
      ? '无法读取存档'
      : loaded < 1
        ? '载入地图 ' + Math.round(100 * x) + '%'
        : save
          ? '继续冒险'
          : '开始冒险'
  }
  function choose(i, notice = '') {
    index = i
    const hero = party[i],
      { save, temporary, problem } = rows[i]
    const [weapon, skill, type, normal, special] = classes[i]
    const color = '#' + hero.color.toString(16).padStart(6, '0')
    menu.style.setProperty('--soul', color)
    stage.select(i)
    buttons.forEach((button, n) => button.setAttribute('aria-pressed', String(n === i)))
    $('campName').textContent = hero.name
    $('campJob').textContent = hero.job
    $('combatStyle').textContent = type
    $('gear').innerHTML = [
      [weapon, hero.weapon, '普攻', normal],
      [skill, hero.skill, '冷却 ' + hero.cooldown + ' 秒', special]
    ]
      .map(
        ([glyph, name, what, info]) =>
          `<div><i>${icon(glyph)}</i><div><strong>${name}</strong><small>${what}</small><p>${info}</p></div></div>`
      )
      .join('')
    $('journey').innerHTML = problem
      ? '存档无法读取，重置后可重新开始。'
      : `
      <div><strong>${save?.active[3] ? '已通关' : save ? 'Lv. ' + save.level : '全新旅程'}</strong>
      <span>风印 <b>${save?.active.slice(0, 3).filter(Boolean).length || 0}/3</b>　宝箱 <b>${save?.opened.length || 0}/6</b></span></div>
      <small>${save ? '击败 ' + save.defeated.length + ' 名敌人　·　冒险用时 ' + duration(save.elapsed) : '从风眠原出发，探索三座遗迹'}</small>`
    $('erase').hidden = !save && !problem
    $('campNote').textContent =
      notice ||
      problem ||
      (temporary ? '临时存档 · 关闭或刷新后丢失' : '独立存档 · 自动保存在此浏览器')
    $('campNote').classList.toggle('caution', !!(notice || problem || temporary))
    progress(loaded)
  }
  function soundIcon() {
    $('campSound').innerHTML = icon(muted ? 'mute' : 'sound')
    $('campSound').setAttribute('aria-pressed', String(!muted))
  }
  function pick(i) {
    sound.unlock()
    sound.play('click')
    choose(i)
  }
  function begin() {
    if (menu.hidden || start.disabled || modal.open) return
    sound.unlock()
    const fresh = slots.read(index)
    if (fresh.problem || fresh.save?.updatedAt !== rows[index].save?.updatedAt) {
      load()
      choose(index, '存档已更新，请确认进度再进入')
      return
    }
    sound.play('seal')
    enter(index, fresh.save)
  }
  buttons.forEach((b, i) => (b.onclick = () => pick(i)))
  start.onclick = begin
  $('campSound').onclick = () => {
    muted = mute()
    sound.unlock()
    soundIcon()
  }
  $('demoSkill').onclick = () => {
    sound.unlock()
    stage.preview()
    sound.play(['slash', 'icicle', 'bow', 'flame', 'blink'][index])
  }
  $('erase').onclick = () => {
    const name = party[index].name
    modal.querySelector('h2').textContent = '重置「' + name + '」的存档？'
    modal.querySelector('p').textContent = '将永久清除这个角色的等级、宝箱和探索进度。其他角色的存档会保留。'
    modal.returnValue = ''
    modal.showModal()
  }
  modal.onclose = () => {
    if (modal.returnValue !== 'erase') return
    const ok = slots.remove(index)
    load()
    choose(index, ok ? '' : slots.message)
    buttons[index].focus()
  }
  const turn = $('turntable')
  turn.onpointerdown = (e) => {
    if (drag) return
    turn.setPointerCapture(e.pointerId)
    drag = { id: e.pointerId, x: e.clientX }
  }
  turn.onpointermove = (e) => {
    if (drag?.id !== e.pointerId) return
    stage.rotate(e.clientX - drag.x)
    drag.x = e.clientX
  }
  turn.onlostpointercapture = () => (drag = null)
  window.addEventListener('keydown', (e) => {
    if (menu.hidden || modal.open || e.altKey || e.ctrlKey || e.metaKey) return
    const step = { ArrowUp: -1, ArrowLeft: -1, ArrowRight: 1, ArrowDown: 1 }[e.code]
    if (step) {
      e.preventDefault()
      pick((index + step + party.length) % party.length)
      buttons[index].focus()
    } else if (e.key === 'Enter' && (e.target === document.body || e.target.closest('[data-slot]'))) {
      e.preventDefault()
      if (!e.repeat) begin()
    }
  })
  return {
    show(i, isMuted, notice) {
      menu.hidden = false
      muted = isMuted
      soundIcon()
      sound.pause(false)
      load()
      const recent = rows.reduce(
        (best, row, j) => ((row.save?.updatedAt || 0) > (rows[best].save?.updatedAt || 0) ? j : best),
        0
      )
      choose(i ?? recent, notice)
    },
    progress,
    draw(dt) {
      const rect = turn.getBoundingClientRect()
      stage.draw(dt, rect.x + rect.width / 2, rect.y + rect.height / 2, rect.height)
    },
    hide() {
      menu.hidden = true
      drag = null
      stage.hide()
    }
  }
}
