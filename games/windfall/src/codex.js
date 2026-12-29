import * as T from 'three'
import { actor } from './actors.js'

const roster = [
  ['wind', '岚', 'Tarik Yalcin'],
  ['snow', '澪', 'Weronika Szymanska'],
  ['imp', '荒原地精', 'Vexx Oilgrease'],
  ['elder', '枯枝树灵', 'Alderbark Ancient'],
  ['magma', '焚日巨像', 'Magmor Slagcore']
]
const emotes = [
  ['idle', '待机'],
  ['run', '奔跑'],
  ['dash', '翻滚'],
  ['punch', '出拳'],
  ['slam', '重击'],
  ['cast', '施法']
]
export function codex(view) {
  const stage = new T.Scene()
  const camera = new T.PerspectiveCamera(34, 1, 0.1, 40)
  const root = document.createElement('section')
  root.id = 'codex'
  root.hidden = true
  root.innerHTML = `<div class="folio"><small>OpenGame　/　GCD</small><h1>同行者与异兽</h1></div>
    <button data-cmd="resume" class="close" aria-label="返回">×</button>
    <div id="choosers">${[0, 1]
      .map(
        (side) => `<div><button data-side="${side}" data-step="-1" aria-label="上一个角色">‹</button>
      <span><b></b><small></small></span><button data-side="${side}" data-step="1" aria-label="下一个角色">›</button></div>`
      )
      .join('')}</div>
    <div class="motion">${emotes.map(([_, name], i) => `<button data-move="${i}">${name}</button>`).join('')}</div>
    <div class="legend">左右切换角色　·　拖动旋转　·　同步播放同一动作</div>`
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
  let move = 0,
    rot = -0.21,
    drag = null,
    t = 0
  const slots = [0, 4].map((index, n) => {
    const parent = new T.Group()
    stage.add(parent)
    for (const [r, h, y, color] of [
      [0.967, 0.047, -0.105, 0x102333],
      [0.94, 0.05, -0.074, 0xe3ad58],
      [0.916, 0.055, -0.035, 0x203745]
    ]) {
      const plate = new T.Mesh(new T.CylinderGeometry(r, r, h, 72), new T.MeshStandardMaterial({ color }))
      plate.position.y = y
      parent.add(plate)
    }
    const dial = new T.Mesh(new T.RingGeometry(0.777, 0.79, 64), new T.MeshBasicMaterial({ color: 0xefcb85 }))
    dial.rotation.x = -Math.PI / 2
    parent.add(dial)
    return { parent, index, cache: new Map(), label: root.querySelectorAll('#choosers span')[n] }
  })
  function sync() {
    for (const s of slots) {
      const [key, name, source] = roster[s.index]
      if (s.current) s.current.group.visible = false
      if (!s.cache.has(key)) s.cache.set(key, actor(s.parent, key))
      const a = (s.current = s.cache.get(key))
      a.group.visible = true
      a.mixer.stopAllAction()
      a.play(emotes[move][0], 0, ++t)
      a.mixer.setTime(0)
      s.label.firstChild.textContent = name
      s.label.lastChild.textContent = source
    }
    root.querySelectorAll('[data-move]').forEach((b, i) => b.classList.toggle('chosen', move === i))
  }
  root.addEventListener('pointerdown', (e) => {
    const b = e.target.closest('button')
    if (!b) {
      drag = e.clientX
      root.setPointerCapture(e.pointerId)
      return
    }
    if (b.hasAttribute('data-side')) {
      const s = slots[Number(b.dataset.side)]
      s.index = (s.index + Number(b.dataset.step) + roster.length) % roster.length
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
  function draw(dt, time) {
    const aspect = (camera.aspect = innerWidth / innerHeight)
    camera.updateProjectionMatrix()
    const distance = Math.max(innerHeight < 530 ? 6.96 : 6.32, 3.62 / aspect)
    camera.position.set(0, 0.88 + distance * 0.162, distance)
    camera.lookAt(0, 0.62, 0)
    slots.forEach(({ parent, current }, i) => {
      parent.position.x = (i - 0.5) * 0.3 * distance * aspect
      current.group.rotation.y = rot
      current.step(dt, time)
    })
    view.render(stage, camera)
  }
  sync()
  return {
    show(v) {
      root.hidden = !v
      document.getElementById('hud').hidden = v
      if (v) sync()
    },
    draw
  }
}
