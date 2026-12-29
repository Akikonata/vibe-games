import { renderer } from './render.js'
import { loadActors } from './actors.js'
import { createGame } from './game.js'
import { createAudio } from './audio.js'
import { codex } from './codex.js'
import { hud } from './hud.js'
import { Group } from 'three'
import { saveSlots } from './saves.js'
import { selection } from './selection.js'

// The landscape and model library are shared. Dispose the outgoing run's
// equipment, effects, cloned skeletons and materials before opening a new one.
function disposeWorld(world) {
  world.removeFromParent()
  const released = new Set()
  function dispose(resource) {
    if (!resource || released.has(resource)) return
    released.add(resource)
    resource.dispose()
  }
  world.traverse((o) => {
    if (o.isInstancedMesh) dispose(o)
    if (o.isSkinnedMesh) dispose(o.skeleton)
    if (!o.isSkinnedMesh && !o.isSprite) dispose(o.geometry)
    if (Array.isArray(o.material)) o.material.forEach(dispose)
    else dispose(o.material)
  })
  world.clear()
}

async function boot() {
  const sound = createAudio(),
    r = renderer(),
    slots = saveSlots()
  let book,
    muted = false,
    frame,
    last = performance.now()
  function mute() {
    sound.mute((muted = !muted))
    return muted
  }
  const loading = document.getElementById('loading')
  let menu
  await loadActors(
    (x) => {
      loading.querySelector('progress').value = x
      menu?.progress(x)
    },
    () => {
      menu = selection(r.view, slots, sound, mute, enter)
      loading.remove()
      show()
    }
  )
  function show(index, notice) {
    menu.show(index, muted, notice)
    last = performance.now()
    const tick = (now) => {
      menu.draw(Math.min(0.08, (now - last) / 1000))
      last = now
      frame = requestAnimationFrame(tick)
    }
    tick(last)
  }
  function enter(index, save) {
    cancelAnimationFrame(frame)
    menu.hide()
    sound.pause(false)
    play(r, sound, slots, index, save, muted, mute, () => (book ??= codex(r.view)), show)
  }
}
function play(r, sound, slots, index, save, muted, mute, getBook, show) {
  const listeners = new AbortController()
  const listen = (name, handler, options = {}) =>
    window.addEventListener(name, handler, { ...options, signal: listeners.signal })
  const world = new Group()
  r.scene.add(world)
  const ui = hud(),
    g = createGame(world, sound, ui, index, save)
  ui.muted(muted)
  let frame,
    nextSave = 0,
    previousKills = -1,
    lastPotions = -1
  function checkpoint() {
    const saved = slots.write(g)
    g.saveNote = saved ? '已保存至此浏览器 · ' + new Date().toTimeString().slice(0, 8) : slots.message
    nextSave = g.time + 3
    previousKills = g.kills
    lastPotions = g.p.potions
    if (!saved && !g.warned) {
      ui.notice(g.saveNote)
      g.warned = true
    }
  }
  function leave() {
    checkpoint()
    cancelAnimationFrame(frame)
    listeners.abort()
    ui.destroy()
    disposeWorld(world)
    show(index, slots.message)
  }
  const { p, cam } = g,
    keys = new Set(),
    held = new Map()
  let drag = null,
    stick = null,
    joyX = 0,
    joyY = 0,
    lastPhase = 'paused',
    last = performance.now()
  let pressed = {},
    zoom = 4.76,
    clock = 0,
    book,
    bookTime = 0
  const codeMap = {
    KeyC: 'book',
    KeyJ: 'attack',
    KeyE: 'skill',
    KeyQ: 'heal',
    KeyF: 'lock',
    ShiftLeft: 'dash',
    ShiftRight: 'dash',
    KeyK: 'dash',
    Space: 'jump',
    KeyM: 'map',
    Escape: 'pause',
    KeyP: 'pause'
  }
  function release() {
    keys.clear()
    held.clear()
    drag = stick = null
    joyX = joyY = 0
    pressed = {}
    document.querySelector('#stick i').style.transform = ''
  }
  function mode(phase) {
    if (phase === 'book') book ??= getBook()
    if (g.phase === 'book' && phase === 'paused') r.draw(0, g.time, p, cam, g.active)
    book?.show(phase === 'book')
    g.phase = phase
    if (phase !== 'play') checkpoint()
    g.cancelInput()
    sound.pause(phase !== 'play')
    release()
    ui.update(g, r.camera, 0)
  }
  function cmd(action) {
    if (g.phase === 'book') {
      if (['resume', 'pause', 'book'].includes(action)) mode(lastPhase)
      return
    }
    if (action === 'book' && ['play', 'paused'].includes(g.phase)) {
      lastPhase = g.phase
      mode('book')
      return
    }
    if (action === 'sound') {
      ui.muted(mute())
      sound.play('click')
      return
    }
    if (action === 'select' && ['paused', 'lost', 'won'].includes(g.phase)) return leave()
    if (g.phase !== 'play') {
      if (!['pause', 'map', 'resume'].includes(action)) return
      if (g.phase === 'lost') g.respawn()
      mode('play')
      return
    }
    if (action === 'map' || action === 'pause') {
      mode(action === 'map' ? 'map' : 'paused')
      return
    }
    if (action === 'lock') {
      if (g.lock) g.lock = null
      else {
        let best = 18
        for (const m of g.mobs) {
          const d = Math.hypot(m.x - p.x, m.z - p.z)
          if (m.hp && d < best && (!m.boss || g.active.slice(0, 3).every(Boolean))) {
            best = d
            g.lock = m
          }
        }
        if (!g.lock) ui.notice('附近没有可锁定的敌人')
      }
      return
    }
    g.started = true
    pressed[action] = true
  }
  listen('keydown', (e) => {
    if (e.ctrlKey || e.metaKey || e.altKey) return
    const code = e.code,
      action = codeMap[code]
    if (!action && !/^(Key[WASD]|Arrow)/.test(code)) return
    e.preventDefault()
    if (e.repeat) return
    sound.unlock()
    keys.add(code)
    if (action) cmd(action)
    else if (g.phase === 'play') g.started = true
  })
  listen('keyup', (e) => keys.delete(e.code))
  listen('blur', release)
  document.addEventListener(
    'visibilitychange',
    () => {
      if (document.hidden && g.phase === 'play') mode('paused')
      last = performance.now()
    },
    { signal: listeners.signal }
  )
  listen('pagehide', checkpoint)
  const pad = document.getElementById('stick')
  function joystick(e) {
    const rect = pad.getBoundingClientRect(),
      r = rect.width * 0.36
    const x = (e.clientX - rect.left - rect.width / 2) / r,
      y = (e.clientY - rect.top - rect.height / 2) / r
    const f = Math.max(1, Math.hypot(x, y))
    joyX = x / f
    joyY = -y / f
    pad.firstElementChild.style.transform = 'translate(' + joyX * r + 'px,' + -joyY * r + 'px)'
  }
  listen('pointerdown', (e) => {
    sound.unlock()
    const btn = e.target.closest('[data-cmd]')
    if (btn) {
      if (btn.dataset.cmd === 'attack') held.set(e.pointerId, 'attack')
      cmd(btn.dataset.cmd)
      return
    }
    if (g.phase !== 'play') return
    if (pad.contains(e.target)) {
      pad.setPointerCapture(e.pointerId)
      stick = e.pointerId
      joystick(e)
      g.started = true
    } else if (e.target === r.canvas && !drag) {
      r.canvas.setPointerCapture(e.pointerId)
      drag = { id: e.pointerId, x: e.clientX, y: e.clientY, d: 0, button: e.button }
    }
  })
  listen('pointermove', (e) => {
    if (e.pointerId === stick) {
      joystick(e)
      return
    }
    if (drag?.id !== e.pointerId) return
    const dx = e.clientX - drag.x,
      dy = e.clientY - drag.y
    drag.d += Math.hypot(dx, dy)
    if (drag.d > 3) {
      g.lock = null
      cam.yaw += dx * (e.pointerType === 'touch' ? 0.008 : 0.0054)
      cam.pitch = Math.min(1.08, Math.max(-0.23, cam.pitch + dy * 0.0045))
    }
    drag.x = e.clientX
    drag.y = e.clientY
  })
  function up(e) {
    held.delete(e.pointerId)
    if (stick === e.pointerId) {
      stick = null
      joyX = joyY = 0
      pad.firstElementChild.style.transform = ''
    }
    if (drag?.id !== e.pointerId) return
    if (e.type === 'pointerup' && drag.d <= 4) cmd(drag.button === 2 ? 'lock' : 'attack')
    drag = null
  }
  listen('pointerup', up)
  listen('pointercancel', up)
  listen('contextmenu', (e) => e.preventDefault())
  listen(
    'wheel',
    (e) => {
      if (g.phase === 'play') zoom = Math.min(8.8, Math.max(2.9, zoom + e.deltaY * 0.004))
    },
    { passive: true }
  )
  function input() {
    const has = (k, v) => Number(keys.has(k) || keys.has(v))
    return {
      ...pressed,
      x: joyX + has('KeyD', 'ArrowRight') - has('KeyA', 'ArrowLeft'),
      y: joyY + has('KeyW', 'ArrowUp') - has('KeyS', 'ArrowDown'),
      attack: pressed.attack || keys.has('KeyJ') || held.size > 0
    }
  }
  function tick(now) {
    const dt = Math.min(0.08, (now - last) / 1000)
    last = now
    if (g.phase === 'book') book.draw(dt, (bookTime += dt))
    if (g.phase === 'play') {
      if (g.freeze > 0) g.freeze -= dt
      else clock += dt
      // Simulate at a fixed rate so short dodges, wind-ups and hits survive slower frames.
      while (clock >= 1 / 60 && g.phase === 'play') {
        if (g.lock) {
          const x = g.lock.x - p.x,
            z = g.lock.z - p.z
          if (!g.lock.hp || Math.hypot(x, z) > 22) g.lock = null
          else {
            const a = Math.atan2(x, -z) - cam.yaw
            cam.yaw += Math.atan2(Math.sin(a), Math.cos(a)) * 0.14
            cam.pitch += (0.37 - cam.pitch) * 0.09
          }
        }
        cam.zoom = zoom + (g.lock ? 1.32 : p.combat ? 0.74 : 0)
        g.simulate(1 / 60, input())
        clock -= 1 / 60
        pressed = {}
      }
      if (
        g.phase !== 'play' ||
        g.kills !== previousKills ||
        p.potions !== lastPotions ||
        (g.started && g.time >= nextSave)
      )
        checkpoint()
      if (g.phase !== 'play') {
        release()
        sound.pause(true)
      }
      r.draw(dt, g.time, p, cam, g.active, g.shake)
      ui.update(g, r.camera, dt)
    }
    frame = requestAnimationFrame(tick)
  }
  g.simulate(0, { x: 0, y: 0 })
  tick(performance.now())
}
boot().catch((error) => {
  console.error(error)
  const notice = document.querySelector('#loading small') || document.querySelector('#campNote')
  if (notice) notice.textContent = '载入失败，请检查网络和 WebGL 2 支持后刷新重试'
})
