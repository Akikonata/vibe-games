import * as T from 'three'
import { actor } from './actors.js'
import { party } from './party.js'

const { sin, cos, PI } = Math
const turn = PI * 2
const flat = (color) => new T.MeshBasicMaterial({ color })
const stone = (color) => new T.MeshLambertMaterial({ color })
const floor = () => 0

// The shared soft shadow is centered at the pelvis. Add a smaller shadow
// under each boot so wide idle stances still feel planted on the stone.
function companion(scene, key) {
  const model = actor(scene, key)
  model.contacts = ['Left', 'Right'].map((side) => {
    const drop = model.shade.clone()
    drop.scale.set(0.4, 0.38, 1)
    drop.material = drop.material.clone()
    scene.add(drop)
    return { drop, foot: model.body.getObjectByName('mixamorig' + side + 'Foot') }
  })
  return model
}

function mesh(scene, geometry, material, x, y, z) {
  const item = new T.Mesh(geometry, material)
  item.position.set(x, y, z)
  scene.add(item)
  return item
}
function paint(w, h, draw) {
  const canvas = document.createElement('canvas')
  canvas.width = w
  canvas.height = h
  draw(canvas.getContext('2d'), w, h)
  const tex = new T.CanvasTexture(canvas)
  tex.colorSpace = T.SRGBColorSpace
  return tex
}

// The distant valley is a single matte behind the real pillars and banners.
function skyline(scene, rand) {
  const map = paint(3072, 1536, (c, w, h) => {
    const sky = c.createLinearGradient(0, 115, 0, 960)
    ;['#061328', '#102944', '#194366', '#367795', '#79b2c1', '#fdb993', '#ffe999'].forEach((v, i) =>
      sky.addColorStop(i / 6, v)
    )
    c.fillStyle = sky
    c.fillRect(0, 0, w, h)
    const shine = c.createRadialGradient(1720, 754, 8, 1720, 754, 563)
    shine.addColorStop(0, '#fffab1')
    shine.addColorStop(0.25, '#ffad676b')
    shine.addColorStop(1, '#ff7c5100')
    c.fillStyle = shine
    c.fillRect(0, 0, w, h)
    for (let i = 0; i < 1170; i++) {
      const x = rand() * w,
        y = rand() * 615,
        r = 0.4 + rand() ** 5 * 1.5
      c.fillStyle = 'rgba(242,249,243,' + rand() * (1 - y / 655) + ')'
      c.beginPath()
      c.arc(x, y, r, 0, turn)
      c.fill()
      if (i % 12 === 0) {
        c.fillRect(x - 0.43, y - 4, r, 8)
        c.fillRect(x - 4, y - 0.43, 8, r)
      }
    }
    for (let i = 0; i < 49; i++) {
      const x = rand() * w,
        y = 390 + rand() * 400
      c.fillStyle = 'rgba(255,202,181,' + (y - 350) * 0.00036 + ')'
      c.beginPath()
      for (let j = 0; j < 14; j++) {
        const u = j / 14
        c.ellipse(
          x + u * 380,
          y - 15 * u,
          35 + rand() * 63,
          1 + (4 + rand() * 16) * sin(u * PI),
          -0.032,
          0,
          turn
        )
      }
      c.fill()
    }
    c.fillStyle = '#fff2c9'
    c.beginPath()
    c.arc(1716, 717, 49, 0, turn)
    c.fill()
    const bands = ['#9f8090', '#755f7a', '#485575', '#26405e', '#132e49', '#0c243d']
    for (const [j, color] of bands.entries()) {
      const peaks = []
      for (let k = 0; k < 25; k++) peaks.push(30 + rand() * 156)
      c.beginPath()
      for (let x = 0; x <= w; x += 2) {
        const v = x / 132,
          n = Math.floor(v),
          u = v % 1
        const y =
          810 +
          j * 65 -
          (1 - u) * peaks[n] -
          u * peaks[n + 1] +
          sin(x * 0.07 + j) * 8 +
          sin(x * 0.16) * 4 +
          rand() * 5
        c.lineTo(x, y + 115 * Math.exp(-(((x - 1570) / 305) ** 2)))
      }
      c.lineTo(w, h)
      c.lineTo(0, h)
      c.fillStyle = color
      c.fill()
      const mist = c.createLinearGradient(0, 692 + j * 65, 0, 925 + j * 65)
      mist.addColorStop(0, '#ffc19600')
      mist.addColorStop(1, j < 2 ? '#ffc59e90' : '#86c6d068')
      c.fillStyle = mist
      c.fillRect(0, 691 + j * 65, w, 365)
    }
    const edge = c.createLinearGradient(0, 870, 0, 1310)
    edge.addColorStop(0, '#0c213400')
    edge.addColorStop(0.95, '#091928')
    c.fillStyle = edge
    c.fillRect(0, 870, w, h)
  })
  mesh(scene, new T.PlaneGeometry(44, 22), new T.MeshBasicMaterial({ map }), 0, -0.32, -19)
}

function dial(scene, rand) {
  const map = paint(1024, 1024, (c, w) => {
    c.translate(w / 2, w / 2)
    const background = c.createRadialGradient(0, 0, 0, 0, 0, 512)
    background.addColorStop(0, '#879096')
    background.addColorStop(0.59, '#545c69')
    background.addColorStop(0.75, '#343a48')
    background.addColorStop(1, '#1b2534')
    c.fillStyle = background
    c.fillRect(-512, -512, w, w)
    const path = (pts, color, line = 0) => {
      c.beginPath()
      for (const [x, y] of pts) c.lineTo(x, y)
      c.closePath()
      if (line) {
        c.strokeStyle = color
        c.lineWidth = line
        c.stroke()
      } else {
        c.fillStyle = color
        c.fill()
      }
    }
    const ring = (r, width, color) => {
      c.strokeStyle = color
      c.lineWidth = width
      c.beginPath()
      c.arc(0, 0, r, 0, turn)
      c.stroke()
    }
    const brass = '#e6bd75',
      black = '#101b2d',
      warm = '#9b7348'
    for (let k = 0; k < 32; k++) {
      c.rotate(PI / 16)
      path(
        [
          [0, 0],
          [0, 512],
          [100, 512]
        ],
        k % 2 ? '#ffe2b309' : '#0612241b'
      )
      path(
        [
          [0, 0],
          [-2, 512],
          [2, 512]
        ],
        black
      )
    }
    for (const r of [110, 284, 313, 375, 462, 494]) {
      ring(r, 13, black)
      ring(r, 5, warm)
      ring(r - 3, 2, brass)
    }
    for (let i = 0; i < 16; i++) {
      c.rotate(PI / 8)
      const len = i % 2 ? 242 : 357
      path(
        [
          [-37, 89],
          [0, len],
          [37, 89]
        ],
        black,
        6
      )
      path(
        [
          [-37, 89],
          [0, len],
          [0, 89]
        ],
        brass
      )
      path(
        [
          [37, 89],
          [0, len],
          [0, 89]
        ],
        warm
      )
      path(
        [
          [0, 118],
          [0, len - 30],
          [12, 120]
        ],
        black
      )
      path(
        [
          [0, 382],
          [31, 418],
          [0, 454],
          [-31, 418]
        ],
        brass,
        4
      )
      path(
        [
          [0, 397],
          [14, 418],
          [0, 440],
          [-14, 418]
        ],
        brass
      )
      for (let j = 1; j <= 9; j++) {
        c.rotate(PI / 72)
        const l = j > 1 && j < 8 ? 33 : 17
        c.fillStyle = black
        c.fillRect(-3, 419 - l, 6, l * 2)
        c.fillStyle = brass
        c.fillRect(-1, 419 - l, 3, l * 2)
      }
    }
    for (let i = 0; i < 10000; i++) {
      c.fillStyle = i % 2 ? '#fff4cf23' : '#040c231f'
      c.fillRect(rand() * 1024 - 512, rand() * 1024 - 512, 1 + rand() * 4, 1 + rand() * 2)
    }
  })
  map.anisotropy = 8
  const top = mesh(scene, new T.CircleGeometry(1.34, 96), new T.MeshLambertMaterial({ map }), 0, 0, 0)
  top.rotation.x = -PI / 2
  top.receiveShadow = true
  const rim = mesh(scene, new T.RingGeometry(1.202, 1.21, 96), flat(0xe7b752), 0, 0.005, 0)
  rim.rotation.x = -PI / 2
  for (const [r, y, h, c] of [
    [1.34, -0.046, 0.088, 0x413f4a],
    [1.315, -0.11, 0.08, 0x8f6539],
    [1.42, -0.19, 0.09, 0x354a59],
    [1.72, -0.34, 0.22, 0x162032],
    [2.42, -0.51, 0.17, 0x202835],
    [4.4, -1.5, 1.87, 0x0a1520]
  ]) {
    mesh(scene, new T.CylinderGeometry(r, r, h, 64), stone(c), 0, y, 0)
  }
  return rim
}
function sanctuary(scene) {
  const navy = stone(0x263e52),
    base = stone(0x172336),
    bronze = stone(0xa97741),
    light = flat(0xffc06d)
  const column = (x, z, h) => {
    for (const [y, r, d, m] of [
      [-1.2, 0.38, 2.9, base],
      [0.31, 0.34, 0.12, bronze],
      [0.42, 0.29, 0.13, navy],
      [h / 2 + 0.25, 0.245, h - 0.47, navy],
      [h - 0.18, 0.3, 0.15, bronze],
      [h - 0.07, 0.34, 0.1, base],
      [h, 0.39, 0.12, navy]
    ]) {
      const block = mesh(scene, new T.CylinderGeometry(r, r, d, 10), m, x, y - 0.52, z)
      block.rotation.y = PI / 10
    }
    for (const s of [-1, 1]) {
      mesh(scene, new T.BoxGeometry(0.019, h - 0.93, 0.02), bronze, x + s * 0.104, (h - 0.65) / 2, z + 0.22)
    }
  }
  for (const s of [-1, 1]) {
    column(1.91 * s, -2.34, 4.48)
    column(3.04 * s, -3.8, s > 0 ? 2.68 : 2.41)
    column(4.89 * s, -7, s > 0 ? 4.1 : 3.35)
  }
  const hoop = new T.Group()
  hoop.position.set(0, 1.02, -3.63)
  scene.add(hoop)
  for (const [r, w, m] of [
    [1.96, 0.065, base],
    [1.904, 0.016, bronze],
    [1.868, 0.005, light],
    [1.737, 0.008, bronze],
    [2.044, 0.014, bronze]
  ]) {
    mesh(hoop, new T.TorusGeometry(r, w, 6, 112), m, 0, 0, 0)
  }
  for (let i = 0; i < 18; i++) {
    const a = (i * turn) / 18
    const star = mesh(
      hoop,
      new T.OctahedronGeometry(0.082),
      i % 3 === 0 ? light : bronze,
      sin(a) * 1.87,
      cos(a) * 1.87,
      0.025
    )
    star.rotation.z = -a
    star.scale.set(0.52, i % 3 === 0 ? 2.3 : 1, 0.65)
  }
  return hoop
}
function heraldry(scene) {
  const map = paint(256, 768, (c, w, h) => {
    c.fillStyle = '#8d2a1e'
    c.fillRect(0, 0, w, h)
    c.fillStyle = '#cb562c'
    c.fillRect(39, 0, 178, h)
    c.strokeStyle = '#ffcf6a'
    c.lineWidth = 6
    c.strokeRect(18, -50, 220, h + 100)
    c.translate(128, 433)
    c.beginPath()
    c.arc(0, 0, 68, 0, turn)
    c.stroke()
    for (let i = 0; i < 4; i++) {
      c.beginPath()
      c.moveTo(0, 10)
      c.lineTo(19, 39)
      c.lineTo(0, i % 2 ? 97 : 183)
      c.lineTo(-19, 39)
      c.closePath()
      c.fillStyle = '#ffdf85'
      c.fill()
      c.rotate(PI / 2)
    }
  })
  const material = new T.MeshLambertMaterial({ map, side: T.DoubleSide, color: 0xc6abb1 })
  const flags = [-1, 1].map((s) => {
    const g = new T.PlaneGeometry(0.6, 2.96, 10, 28)
    const m = mesh(scene, g, material, 1.56 * s, 2.04, -1.92)
    return g.attributes
  })
  return (time) => {
    for (const { position, uv } of flags) {
      for (let i = 0; i < position.count; i++) {
        const u = uv.getX(i) - 0.5,
          v = 1 - uv.getY(i),
          a = v * 6 - 2 * time + u
        position.setXYZ(
          i,
          0.55 * u + v * (0.105 + 0.058 * sin(a)),
          1.48 - 2.7 * v + v * v * (0.09 * sin(a) + 0.52 * Math.abs(u)),
          0.13 * v * sin(a + 0.91)
        )
      }
      position.needsUpdate = true
    }
  }
}
function embers(scene, rand) {
  const glow = paint(128, 128, (c) => {
    const g = c.createRadialGradient(64, 64, 0, 64, 64, 64)
    g.addColorStop(0, 'white')
    g.addColorStop(0.14, '#ffefb6a3')
    g.addColorStop(0.5, '#fff3b932')
    g.addColorStop(1, '#ffffff00')
    c.fillStyle = g
    c.fillRect(0, 0, 128, 128)
  })
  const map = paint(256, 256, (c) => {
    c.translate(128, 256)
    const light = c.createLinearGradient(0, -256, 0, 0)
    light.addColorStop(0, '#ff711200')
    light.addColorStop(0.22, '#ff6c1f74')
    light.addColorStop(0.52, '#ffb42de6')
    light.addColorStop(0.85, '#fff4a9')
    light.addColorStop(1, '#fffbd4')
    c.fillStyle = light
    c.beginPath()
    c.moveTo(-93, 0)
    c.bezierCurveTo(-110, -113, 4, -103, 37, -256)
    c.bezierCurveTo(9, -154, 84, -117, 93, 0)
    c.fill()
  })
  const mat = new T.SpriteMaterial({ map, depthWrite: false, blending: T.AdditiveBlending })
  const torches = [-1, 1].map((s) => {
    const x = s * 1.34,
      z = -0.46
    for (const [y, r, d, b, c] of [
      [-0.12, 0.098, 0.8, 0.16, 0x1f2732],
      [0.24, 0.16, 0.09, 0.2, 0xae7c47],
      [0.32, 0.26, 0.16, 0.11, 0x342838],
      [0.406, 0.267, 0.043, 0.27, 0xbd8348]
    ]) {
      mesh(scene, new T.CylinderGeometry(r, b, d, 9), stone(c), x, y, z)
    }
    const flare = new T.Sprite(
      new T.SpriteMaterial({ map: glow, color: 0xff842e, depthWrite: false, blending: T.AdditiveBlending })
    )
    flare.position.set(x, 0.59, z)
    scene.add(flare)
    const flames = []
    for (let i = 0; i < 7; i++) {
      const f = new T.Sprite(mat)
      f.position.set(x + 0.145 * cos(i * 2.4), 0.4, z + 0.072 * sin(i * 2.4))
      f.center.y = 0
      scene.add(f)
      flames.push(f)
    }
    const firelight = new T.PointLight(0xff6a1b, 1, 2.95)
    firelight.position.set(x, 0.65, z + 0.18)
    scene.add(firelight)
    return { flare, flames, s, firelight }
  })
  const motes = new T.InstancedMesh(new T.OctahedronGeometry(1), flat(0xffdd91), 160)
  motes.frustumCulled = false
  scene.add(motes)
  const points = Array.from({ length: motes.count }, (_, i) => ({
    x: i < 58 ? (i % 2 ? 1.34 : -1.34) + 0.35 * (rand() - 0.5) : 6 * rand() - 3,
    z: i < 58 ? -0.46 : -3 + 3.8 * rand(),
    start: rand(),
    speed: i < 58 ? 0.52 + rand() * 0.22 : 0.07 + rand() * 0.09,
    height: i < 58 ? 0.95 : 3.48,
    size: 0.002 + rand() * 0.007
  }))
  const spark = new T.Object3D()
  return (t) => {
    for (const { flare, flames, s, firelight } of torches) {
      flare.scale.setScalar(1.26 + 0.18 * sin(13 * t + s))
      firelight.intensity = 1.1 + 0.15 * sin(16 * t + s)
      flames.forEach((f, i) => {
        const phase = t * 5 + i * 1.67 + s
        const size = 0.24 + 0.16 * sin(phase) + 0.22 * (1 - Math.abs(cos(i * 2.4)))
        f.scale.set(0.18 + 0.068 * sin(phase + 1), size, 1)
        f.position.x = s * 1.34 + 0.157 * cos(i * 2.4) + 0.047 * cos(phase)
      })
    }
    points.forEach((p, i) => {
      const u = (p.start + t * p.speed) % 1
      spark.position.set(p.x + 0.23 * sin(t + i) * u + u * 0.31, p.height * u + (i < 58 ? 0.57 : 0), p.z)
      spark.scale.setScalar(p.size * sin(u * PI))
      spark.scale.y *= 1.7
      spark.rotation.z = -0.27 + 0.44 * cos(i + t)
      spark.updateMatrix()
      motes.setMatrixAt(i, spark.matrix)
    })
    motes.instanceMatrix.needsUpdate = true
  }
}

export function camp(view) {
  const scene = new T.Scene()
  scene.background = new T.Color(0x07172a)
  const camera = new T.PerspectiveCamera(31, 1, 0.05, 60)
  let seed = 857
  const rand = () => (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296
  skyline(scene, rand)
  const rim = dial(scene, rand),
    hoop = sanctuary(scene),
    flags = heraldry(scene),
    fire = embers(scene, rand)
  scene.add(new T.HemisphereLight(0xc4dfff, 0xb6846d, 1.48))
  const key = new T.DirectionalLight(0xffe3bd, 1.98)
  key.position.set(-3, 4.8, 4)
  key.castShadow = true
  Object.assign(key.shadow.camera, { left: -2, right: 2, top: 2, bottom: -2, near: 0.5, far: 12 })
  key.shadow.mapSize.set(1024, 1024)
  key.shadow.bias = -0.0005
  key.shadow.normalBias = 0.009
  const back = new T.DirectionalLight(0xffdf96, 4.2)
  back.position.set(2, 2, -4)
  scene.add(key, back)
  const models = new Map()
  const idle = ['ready', 'ready', 'idle', 'magic_idle', 'ninja_idle']
  let current,
    index,
    angle,
    spin,
    time = 0,
    until = 0,
    seq = 0
  function select(i) {
    if (current) {
      current.group.visible = false
      for (const { drop } of current.contacts) drop.visible = false
    }
    index = i
    const hero = party[i]
    if (!models.has(i)) models.set(i, companion(scene, hero.key))
    current = models.get(i)
    current.group.visible = true
    current.mixer.stopAllAction()
    current.play(idle[i], 0, ++seq)
    angle = [0.035, -0.82, 0.05, 0.11, -0.67][i]
    spin = angle - 0.24
    until = 0
    rim.material.color.set(hero.color)
  }
  function preview() {
    const duration = [1.28, 1.28, 1.71, 1.75, 1.02][index]
    current.play(party[index].move, duration, ++seq)
    until = time + duration
  }
  function draw(dt, centerX, centerY, size) {
    const w = innerWidth,
      h = innerHeight
    // Keep the stage at a fixed distance. Alter focal length and the
    // off-axis projection to sit inside the space left by the HTML panels.
    camera.fov = (2 * Math.atan((h * 0.89) / (Math.max(1, size) * 5.3)) * 180) / PI
    camera.position.set(0, 1.32, 5.3)
    camera.lookAt(0, 0.86, 0)
    camera.setViewOffset(w, h, w / 2 - centerX, h / 2 - centerY, w, h)
    time += dt
    if (until && time >= until) {
      current.play(idle[index])
      until = 0
    }
    spin = T.MathUtils.damp(spin, angle, 10, dt)
    current.group.rotation.y = spin
    current.step(dt, time, 0, 0, 0, floor)
    for (const { drop, foot } of current.contacts) {
      foot.getWorldPosition(drop.position)
      drop.visible = true
      drop.material.opacity = 1 - T.MathUtils.smoothstep(drop.position.y, 0.08, 0.45)
      drop.position.y = 0.009
    }
    flags(time)
    hoop.rotation.z = time * 0.042
    fire(time)
    view.render(scene, camera)
  }
  select(0)
  return {
    select,
    draw,
    rotate(dx) {
      angle += dx * 0.011
    },
    preview,
    hide() {
      if (until) current.play(idle[index])
      until = 0
    }
  }
}
