import * as T from 'three'
import { height } from './land.js'

const tau = Math.PI * 2
function basic(color, opacity = 1) {
  return new T.MeshBasicMaterial({ color, transparent: true, opacity, side: T.DoubleSide, depthWrite: false })
}
function glow() {
  const c = document.createElement('canvas')
  c.width = c.height = 128
  const ctx = c.getContext('2d'),
    g = ctx.createRadialGradient(64, 64, 0, 64, 64, 64)
  for (const [r, o] of [
    [0, 1],
    [0.18, 0.73],
    [0.35, 0.28],
    [0.7, 0.06],
    [1, 0]
  ])
    g.addColorStop(r, 'rgba(255,255,255,' + o + ')')
  ctx.fillStyle = g
  ctx.fillRect(0, 0, 128, 128)
  return new T.CanvasTexture(c)
}
const glowMap = glow()
function light(c, r) {
  const sprite = new T.Sprite(
    new T.SpriteMaterial({
      map: glowMap,
      color: c,
      transparent: true,
      depthWrite: false,
      blending: T.AdditiveBlending
    })
  )
  sprite.scale.setScalar(r)
  return sprite
}
export function makeCache(scene, x, z) {
  const group = new T.Group()
  const brass = new T.MeshStandardMaterial({ color: 0xffbc4c, metalness: 0.2 })
  const wood = new T.MeshStandardMaterial({ color: 0x774026 })
  const cyan = new T.MeshBasicMaterial({ color: 0x4afff8 })
  const box = (w, h, d, y, m, u = 0, v = 0) => {
    const mesh = new T.Mesh(new T.BoxGeometry(w, h, d), m)
    mesh.position.set(u, y, v)
    mesh.castShadow = true
    group.add(mesh)
    return mesh
  }
  box(0.87, 0.42, 0.57, 0.22, wood)
  box(0.93, 0.075, 0.59, 0.43, brass)
  box(0.94, 0.065, 0.59, 0.065, brass)
  box(0.85, 0.18, 0.52, 0.53, wood)
  for (const s of [-1, 1]) box(0.082, 0.61, 0.6, 0.31, brass, s * 0.35)
  box(0.16, 0.16, 0.16, 0.412, brass, 0, 0.273).rotation.z = 0.785
  box(0.1, 0.1, 0.16, 0.412, cyan, 0, 0.29).rotation.z = 0.785
  const flare = light(0xffcb43, 1.4)
  flare.position.y = 0.6
  group.add(flare)
  group.position.set(x, height(x, z), z)
  group.rotation.y = Math.atan2(-x, 22 - z)
  scene.add(group)
  return { x, z, group, open: false }
}
function slashGeometry() {
  const geo = new T.BufferGeometry(),
    v = [],
    c = [],
    ix = []
  for (let i = 0; i <= 48; i++) {
    const f = i / 48,
      a = (f - 0.5) * 3.92,
      dx = Math.sin(a),
      dz = Math.cos(a),
      w = Math.sin(f * Math.PI)
    for (const [r, tint, alpha] of [
      [1, 1, 0.2],
      [1 - 0.04 * w, 1, 1],
      [1 - 0.09 * w, 0.8, 0.88],
      [1 - 0.48 * w, 0.68, 0]
    ]) {
      v.push(dx * r, 0, dz * r)
      c.push(tint, tint, tint, alpha * w)
    }
    if (i < 48) for (let j = i * 4; j < i * 4 + 3; j++) ix.push(j, j + 1, j + 4, j + 4, j + 1, j + 5)
  }
  geo.setAttribute('position', new T.Float32BufferAttribute(v, 3))
  geo.setAttribute('color', new T.Float32BufferAttribute(c, 4))
  geo.setIndex(ix)
  return geo
}
export function effects(scene) {
  const arcs = slashGeometry(),
    shard = new T.OctahedronGeometry(1)
  const donut = new T.RingGeometry(0.92, 1, 64).rotateX(-Math.PI / 2)
  const bursts = [],
    pool = new T.InstancedMesh(shard, new T.MeshBasicMaterial(), 480)
  scene.add(pool)
  pool.frustumCulled = false
  const dummy = new T.Object3D(),
    spark = []
  function add(o, life, update) {
    scene.add(o)
    bursts.push({ o, life, t: 0, update })
  }
  function flash(x, y, z, color, r = 3) {
    const o = light(color, r)
    o.position.set(x, y, z)
    add(o, 0.21, (u) => {
      o.material.opacity = 1 - u
      o.scale.setScalar((0.35 + u) * r)
    })
  }
  function bits(x, y, z, color, n = 15, s = 1, up = false) {
    for (let i = 0; i < n; i++) {
      const a = Math.random() * tau,
        v = (Math.random() * 4 + 1) * s
      spark.push({
        x,
        y,
        z,
        vx: Math.sin(a) * v * (up ? 0.2 : 1),
        vz: Math.cos(a) * v * (up ? 0.2 : 1),
        vy: (Math.random() * (up ? 3 : 6) + (up ? 1 : -1)) * s,
        color: new T.Color(i % 3 ? color : 0xfffbd5),
        life: 0.21 + Math.random() * 0.45,
        t: 0,
        s,
        up
      })
    }
  }
  function arc(a, range, color, tilt = 0.35, dir = 1) {
    const m = basic(color)
    m.vertexColors = true
    m.blending = T.AdditiveBlending
    const o = new T.Mesh(arcs, m)
    const y = height(a.x, a.z)
    o.position.set(a.x, y + 1, a.z)
    add(o, 0.31, (u) => {
      m.opacity = 1 - u * u
      o.scale.setScalar(range * (0.62 + 0.42 * Math.sqrt(u)))
      o.rotation.set(tilt * 0.5, a.yaw + dir * (u - 0.34) * 2.57, tilt, 'YXZ')
    })
  }
  function ring(a, r, color, life = 0.52) {
    const o = new T.Mesh(donut, basic(color))
    o.position.set(a.x, height(a.x, a.z) + 0.29, a.z)
    add(o, life, (u) => {
      o.scale.setScalar(r * (0.18 + 0.82 * Math.sqrt(u)))
      o.material.opacity = 1 - u
      o.position.y += 0.009
    })
  }
  function mark(a, r) {
    // Follow the ground precisely under telegraphed slams.
    const g = new T.RingGeometry(0.02, r, 64, 8).rotateX(-Math.PI / 2)
    const p = g.attributes.position,
      colors = []
    for (let i = 0; i < p.count; i++) {
      const x = p.getX(i) + a.x,
        z = p.getZ(i) + a.z
      p.setXYZ(i, x, height(x, z) + 0.102, z)
      colors.push(1, 0.032, 0.009, Math.hypot(x - a.x, z - a.z) / r > 0.96 ? 1 : 0.17)
    }
    g.setAttribute('color', new T.Float32BufferAttribute(colors, 4))
    const m = basic(0xffffff)
    m.vertexColors = true
    const o = new T.Mesh(g, m)
    scene.add(o)
    return {
      update: (u) => (m.opacity = 0.67 + 0.31 * u),
      remove() {
        scene.remove(o)
        g.dispose()
        m.dispose()
      }
    }
  }
  function orb(x, y, z) {
    const ball = new T.Mesh(shard, new T.MeshBasicMaterial({ color: 0xff8723 }))
    ball.scale.setScalar(0.29)
    ball.add(light(0xff7423, 7))
    ball.position.set(x, y, z)
    scene.add(ball)
    return ball
  }
  function release(o) {
    scene.remove(o)
    o.traverse((c) => c.material?.dispose())
  }
  function step(dt) {
    for (let i = bursts.length - 1; i >= 0; i--) {
      const b = bursts[i]
      b.t += dt
      if (b.t >= b.life) {
        release(b.o)
        bursts.splice(i, 1)
      } else b.update(b.t / b.life)
    }
    let k = 0
    for (let i = spark.length - 1; i >= 0; i--) {
      const p = spark[i]
      p.t += dt
      if (p.t > p.life || k >= 480) {
        spark.splice(i, 1)
        continue
      }
      p.x += dt * p.vx
      p.y += dt * p.vy
      p.z += dt * p.vz
      p.vy -= dt * (p.up ? 1 : 9)
      const w = (1 - p.t / p.life) * p.s
      dummy.scale.set(0.043 * w, 0.041 * w, 0.21 * w)
      dummy.position.set(p.x, p.y, p.z)
      dummy.lookAt(p.x + p.vx, p.y + p.vy, p.z + p.vz)
      dummy.updateMatrix()
      pool.setMatrixAt(k, dummy.matrix)
      pool.setColorAt(k++, p.color)
    }
    pool.count = k
    pool.instanceMatrix.needsUpdate = true
    if (k) pool.instanceColor.needsUpdate = true
  }
  return { step, arc, ring, mark, flash, bits, orb, release }
}
