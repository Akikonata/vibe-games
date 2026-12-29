import { renderer } from './render.js'
import { loadActors } from './actors.js'
import { createGame } from './game.js'
import { createAudio } from './audio.js'
import { codex } from './codex.js'
import { hud } from './hud.js'
import { party } from './party.js'

async function boot() {
  const sound = createAudio(),
    r = renderer()
  await loadActors((x) => (document.querySelector('progress').value = x))
  const ui = hud(),
    g = createGame(r.scene, sound, ui)
  const { p, cam } = g,
    keys = new Set(),
    held = new Map()
  let muted = false,
    drag = null,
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
    ...Object.fromEntries(
      party.flatMap((_, i) => [
        ['Digit' + (i + 1), 'hero' + i],
        ['Numpad' + (i + 1), 'hero' + i]
      ])
    ),
    KeyC: 'book',
    KeyJ: 'attack',
    KeyE: 'skill',
    KeyQ: 'heal',
    KeyF: 'lock',
    ShiftLeft: 'dash',
    ShiftRight: 'dash',
    KeyK: 'dash',
    Space: 'jump',
    Tab: 'swap',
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
    if (phase === 'book') book ??= codex(r.view)
    if (g.phase === 'book' && phase === 'paused') r.draw(0, g.time, p, cam, g.active)
    book?.show(phase === 'book')
    g.phase = phase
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
      sound.mute((muted = !muted))
      ui.muted(muted)
      sound.play('click')
      return
    }
    if (action === 'restart') {
      if (g.phase === 'confirm') location.reload()
      else {
        lastPhase = g.phase
        mode('confirm')
      }
      return
    }
    if (g.phase !== 'play') {
      if (!['pause', 'map', 'resume'].includes(action)) return
      if (g.phase === 'confirm') {
        mode(lastPhase)
        return
      }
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
    if (/^hero[0-4]$/.test(action)) pressed.hero = Number(action.slice(-1))
    else pressed[action] = true
  }
  addEventListener('keydown', (e) => {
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
  addEventListener('keyup', (e) => keys.delete(e.code))
  addEventListener('blur', release)
  document.addEventListener('visibilitychange', () => {
    if (document.hidden && g.phase === 'play' && g.started) mode('paused')
    last = performance.now()
  })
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
  addEventListener('pointerdown', (e) => {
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
  addEventListener('pointermove', (e) => {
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
  addEventListener('pointerup', up)
  addEventListener('pointercancel', up)
  addEventListener('contextmenu', (e) => e.preventDefault())
  addEventListener(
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
      if (g.phase !== 'play') {
        release()
        sound.pause(true)
      }
      r.draw(dt, g.time, p, cam, g.active, g.shake)
      ui.update(g, r.camera, dt)
    }
    requestAnimationFrame(tick)
  }
  g.simulate(0, { x: 0, y: 0 })
  tick(performance.now())
  document.getElementById('loading').remove()
}
boot().catch((error) => {
  console.error(error)
  document.querySelector('#loading small').textContent = '启动失败，请通过本地 HTTP 服务打开并启用 WebGL 2'
})
