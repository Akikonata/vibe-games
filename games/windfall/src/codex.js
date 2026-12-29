import * as T from 'three'
import { actor } from './actors.js'
import { beasts } from './bestiary.js'
import { party } from './party.js'
import { wardens } from './wardens.js'

const heroes = party.map((h) => [h.key, h.name, h.source, h.move, h.skill, h.hint, h])

const roster = [
  ...heroes.slice(0, 2),
  ['imp', '荒原地精', 'Vexx Oilgrease', 'punch', '直拳', '地精会结伴追击，拉开距离各个击破'],
  ['elder', '枯枝树灵', 'Alderbark Ancient', 'slam', '震地', '躲开远处火球，近身时跳过重击'],
  ['magma', '焚日巨像', 'Magmor Slagcore', 'cast', '三重焰', '从扇形火球间穿过，绕到巨像身后'],
  ...Object.entries(beasts).map(([key, b]) => [key, b.name, b.source, b.move, b.skill, b.hint]),
  ...heroes.slice(2),
  ...Object.entries(wardens).map(([key, w]) => [key, w.name, w.source, w.move, w.signature, w.hint])
]
// Keep the original monster indices stable while grouping the party in the menu.
const order = [...heroes, ...roster.filter((row) => !row[6])].map((row) => roster.indexOf(row))
const emotes = [
  ['idle', '待机'],
  ['run', '奔跑'],
  ['dash', '翻滚'],
  ['punch', '出拳'],
  ['slam', '重击'],
  ['cast', '施法'],
  [null, '招式']
]
export function codex(view) {
  const stage = new T.Scene()
  const camera = new T.PerspectiveCamera(34, 1, 0.1, 40)
  const root = document.createElement('section')
  root.id = 'codex'
  root.hidden = true
  root.innerHTML = `<div class="folio"><small>OpenGame　/　GCD</small><h1>风眠原图鉴</h1></div>
    <button data-cmd="resume" class="close" aria-label="返回">×</button>
    <div id="choosers">${[0, 1]
      .map(
        (side) => `<div>
          <div class="select-role"><button data-side="${side}" data-step="-1" aria-label="上一个角色">‹</button>
            <button class="role" data-roster="${side}" aria-haspopup="dialog"><b></b><small></small></button>
          <button data-side="${side}" data-step="1" aria-label="下一个角色">›</button></div>
          <div class="tactic"><strong></strong><span></span></div></div>`
      )
      .join('')}</div>
    <div class="motion">${emotes.map(([_, name], i) => `<button data-move="${i}">${name}</button>`).join('')}</div>
    <div class="legend">点名字选角色　·　拖动旋转　·　招式展示各自的攻击动作</div>
    <dialog class="roster" aria-label="选择角色">
      <h2>选择角色</h2>
      <button class="close" aria-label="收起名单">×</button>
      <div>${order
        .map((i) => {
          const [key, name, , , skill, , hero] = roster[i]
          const warden = wardens[key]
          const label = warden ? '首领 · ' + skill : hero?.weapon || skill
          const tint = warden ? `style="--tint:#${warden.tint.toString(16)}"` : ''
          return `<button data-index="${i}" class="${hero ? 'companion' : warden ? 'warden' : ''}" ${tint}><b>${name}</b><span>${label}</span></button>`
        })
        .join('')}</div>
    </dialog>`
  document.body.append(root)
  const bg = new T.Mesh(
    new T.PlaneGeometry(2, 2),
    new T.ShaderMaterial({
      depthWrite: false,
      vertexShader: 'varying vec2 v;void main(){v=uv;gl_Position=vec4(position.xy,1.,1.);}',
      fragmentShader: `varying vec2 v; void main(){
      vec3 c=mix(vec3(.006,.015,.028),vec3(.071,.22,.24),pow(max(0.,1.-length((v-vec2(.5,.48))*vec2(1.16,1.65))),1.4));
      gl_FragColor=vec4(c,1.);
      #include <colorspace_fragment>
    }`
    })
  )
  bg.frustumCulled = false
  bg.renderOrder = -10
  const sun = new T.DirectionalLight(0xffeac8, 2.6),
    rim = new T.DirectionalLight(0x8cfdff, 3)
  sun.position.set(-4, 6, 5)
  rim.position.set(4, 5, -5)
  stage.add(bg, sun, rim, new T.HemisphereLight(0xedf9ff, 0xffdfbe, 1.72))
  const picker = root.querySelector('.roster')
  const controls = root.querySelector('#choosers')
  let move = emotes.length - 1,
    rot = -0.21,
    drag = null,
    t = 0
  const slots = [0, 5].map((index, n) => {
    const parent = new T.Group()
    const platform = new T.Group()
    parent.add(platform)
    stage.add(parent)
    for (const [r, h, y, color] of [
      [0.967, 0.047, -0.105, 0x102333],
      [0.94, 0.05, -0.074, 0xe3ad58],
      [0.916, 0.055, -0.035, 0x203745]
    ]) {
      const plate = new T.Mesh(new T.CylinderGeometry(r, r, h, 72), new T.MeshStandardMaterial({ color }))
      plate.position.y = y
      platform.add(plate)
    }
    const dial = new T.Mesh(new T.RingGeometry(0.777, 0.79, 64), new T.MeshBasicMaterial({ color: 0xefcb85 }))
    dial.rotation.x = -Math.PI / 2
    platform.add(dial)
    return { parent, platform, index, cache: new Map(), label: controls.children[n] }
  })
  function sync() {
    frame = 0
    for (const s of slots) {
      const [key, name, source, signature, skill, hint, hero] = roster[s.index]
      if (s.current) s.current.group.visible = false
      if (!s.cache.has(key)) s.cache.set(key, actor(s.parent, key))
      const a = (s.current = s.cache.get(key))
      a.group.visible = true
      a.mixer.stopAllAction()
      a.play(emotes[move][0] ?? signature, 0, ++t)
      a.mixer.setTime(0)
      s.label.querySelector('b').textContent = name
      s.label.querySelector('small').textContent = source
      s.label.querySelector('strong').textContent = hero ? hero.weapon + ' · ' + skill : skill
      s.label.querySelector('strong').style.color = wardens[key] ? '#' + wardens[key].tint.toString(16) : ''
      s.label.querySelector('span').textContent = hint
    }
    root.querySelectorAll('[data-move]').forEach((b, i) => b.classList.toggle('chosen', move === i))
  }
  root.addEventListener('pointerdown', (e) => {
    if (picker.open || e.target.closest('button')) return
    drag = e.clientX
    root.setPointerCapture(e.pointerId)
  })
  picker.onkeydown = (e) => {
    if (e.key === 'Escape') e.stopPropagation()
  }
  root.addEventListener('click', (e) => {
    const b = e.target.closest('button')
    if (!b) return
    if (b.hasAttribute('data-roster')) {
      const s = slots[Number(b.dataset.roster)]
      picker.querySelectorAll('button[data-index]').forEach((item) => {
        item.classList.toggle('chosen', Number(item.dataset.index) === s.index)
      })
      picker.onclick = (event) => {
        const choice = event.target.closest('button')
        if (choice?.hasAttribute('data-index')) {
          s.index = Number(choice.dataset.index)
          move = emotes.length - 1
          sync()
        }
        if (choice || event.target === picker) picker.close()
      }
      picker.showModal()
    } else if (b.hasAttribute('data-side')) {
      const s = slots[Number(b.dataset.side)]
      s.index = order[(order.indexOf(s.index) + Number(b.dataset.step) + order.length) % order.length]
      sync()
    } else if (b.hasAttribute('data-move')) {
      move = Number(b.dataset.move)
      sync()
    }
  })
  root.onpointermove = (e) => {
    if (drag !== null) {
      rot += (e.clientX - drag) * 0.01
      drag = e.clientX
    }
  }
  root.onpointerup = root.onpointercancel = () => {
    drag = null
  }
  // Keep both platforms between the heading and the move controls, even in landscape on phones.
  let frame = 0,
    distance = 0,
    separation = 0
  function draw(dt, time) {
    const aspect = innerWidth / innerHeight
    if (camera.aspect !== aspect || frame !== innerHeight) {
      const start = root.querySelector('.folio').getBoundingClientRect().bottom
      const end = controls.getBoundingClientRect().top
      camera.aspect = aspect
      frame = innerHeight
      // Leave room for the dragon's outstretched leg during the spinning kick.
      const wideKick = slots.some((s) => roster[s.index][0] === 'gale') && !emotes[move][0]
      const span = wideKick ? 6.35 : 3.95
      separation = wideKick && aspect < 1 ? 0.265 : 0.3
      distance = Math.max(span / aspect, (4.28 * frame) / Math.max(1, end - start))
      const size = Math.min(1, distance * aspect * 0.126)
      slots.forEach(({ platform }) => platform.scale.set(size, 1, size))
      camera.setViewOffset(innerWidth, frame, 0, (frame - end - start) / 2, innerWidth, frame)
      camera.position.set(0, 0.9 + distance * 0.162, distance)
      camera.lookAt(0, 0.9, 0)
    }
    slots.forEach(({ parent, current }, i) => {
      parent.position.x = (i - 0.5) * separation * distance * aspect
      current.group.rotation.y = rot
      current.step(dt, time)
    })
    view.render(stage, camera)
  }
  return {
    show(v) {
      root.hidden = !v
      document.getElementById('hud').hidden = v
      if (v) {
        frame = 0
        sync()
      } else picker.close()
    },
    draw
  }
}
