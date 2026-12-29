import * as T from 'three'
import { clone } from 'three/addons/utils/SkeletonUtils.js'
import { height } from './land.js'

const { sin, cos, PI, max, min } = Math
const tau = PI * 2
const crystal = new T.OctahedronGeometry(1)
const orb = new T.IcosahedronGeometry(1, 1)
const ring = new T.TorusGeometry(1, 0.046, 5, 32)
const spiral = new T.TubeGeometry(
  new T.CatmullRomCurve3(
    Array.from({ length: 33 }, (_, i) => {
      const u = i / 32,
        t = u * 3.8 * PI
      return new T.Vector3(0.21 * cos(t), 0.21 * sin(t), -0.16 - u * 1.72)
    })
  ),
  36,
  0.013,
  4,
  false
)
const shared = new Set([crystal, orb, ring, spiral])
const clamp = (u) => min(1, max(0, u))
function texture(n, draw) {
  const canvas = document.createElement('canvas')
  canvas.width = canvas.height = n
  const ctx = canvas.getContext('2d')
  ctx.translate(n / 2, n / 2)
  ctx.scale(n / 2, n / 2)
  draw(ctx)
  const map = new T.CanvasTexture(canvas)
  map.colorSpace = T.SRGBColorSpace
  return map
}
const halo = texture(64, (c) => {
  const grad = c.createRadialGradient(0, 0, 0, 0, 0, 1)
  for (const [x, a] of [
    [0, 1],
    [0.17, 0.8],
    [0.33, 0.34],
    [0.72, 0.05],
    [1, 0]
  ])
    grad.addColorStop(x, 'rgba(255,255,255,' + a + ')')
  c.fillStyle = grad
  c.fillRect(-1, -1, 2, 2)
})
const sigil = texture(768, (c) => {
  function circle(r, width, color) {
    c.beginPath()
    c.arc(0, 0, r, 0, tau)
    c.lineWidth = width
    c.strokeStyle = color
    c.stroke()
  }
  c.beginPath()
  c.arc(0, 0, 0.99, 0, tau)
  c.fillStyle = '#6319c486'
  c.fill()
  circle(0.954, 0.084, '#7c35cd')
  circle(0.99, 0.016, '#ffe599')
  circle(0.908, 0.012, '#ffefdb')
  circle(0.745, 0.018, '#d495ff')
  circle(0.47, 0.012, '#ffd193')
  circle(0.422, 0.038, '#bf81fa')
  for (let i = 0; i < 48; i++) {
    c.rotate(tau / 48)
    c.fillStyle = i % 4 ? '#ffe3fc' : '#ffc65e'
    c.fillRect(-0.01, 0.933, 0.02, i % 4 ? 0.022 : 0.046)
  }
  function star(outer, inner, n) {
    c.beginPath()
    for (let i = 0; i < n * 2; i++) {
      const t = (i * PI) / n,
        d = i % 2 ? inner : outer
      c.lineTo(sin(t) * d, cos(t) * d)
    }
    c.closePath()
    c.lineJoin = 'round'
    c.lineWidth = 0.015
    c.strokeStyle = '#fff8b8'
    c.stroke()
    c.fillStyle = '#fae1ff40'
    c.fill()
  }
  star(0.882, 0.28, 8)
  star(0.34, 0.09, 4)
  for (let i = 0; i < 8; i++) {
    c.rotate(PI / 4)
    c.save()
    c.rotate(PI / 8)
    c.translate(0, 0.74)
    star(0.095, 0.037, 4)
    c.restore()
  }
})
function mesh(root, geo, color, opacity = 1) {
  const o = new T.Mesh(
    geo,
    new T.MeshBasicMaterial({ color, transparent: opacity < 1, opacity, depthWrite: opacity === 1 })
  )
  root.add(o)
  return o
}
function bloom(root, color, size) {
  const s = new T.Sprite(
    new T.SpriteMaterial({ map: halo, color, depthWrite: false, blending: T.AdditiveBlending })
  )
  root.add(s)
  s.scale.setScalar(size)
  return s
}
function sparks(root, n, colors) {
  const motes = new T.InstancedMesh(crystal, new T.MeshBasicMaterial(), n)
  const dummy = new T.Object3D()
  for (let i = 0; i < n; i++) motes.setColorAt(i, new T.Color(colors[i % colors.length]))
  root.add(motes)
  motes.instanceMatrix.setUsage(T.DynamicDrawUsage)
  motes.frustumCulled = false
  return (fn) => {
    for (let i = 0; i < n; i++) {
      fn(dummy, i)
      dummy.updateMatrix()
      motes.setMatrixAt(i, dummy.matrix)
    }
    motes.instanceMatrix.needsUpdate = true
  }
}
function destroy(root) {
  root.removeFromParent()
  root.traverse((o) => {
    if (o.isInstancedMesh) o.dispose()
    if (o.isMesh && !shared.has(o.geometry)) o.geometry.dispose()
    o.material?.dispose()
  })
  root.clear()
}

export function heroEffects(scene) {
  const flashes = []
  function group() {
    const o = new T.Group()
    scene.add(o)
    return o
  }
  function projectile(flame, pierce) {
    const root = group()
    const tint = flame ? 0xff6523 : pierce ? 0xffd35b : 0x31fac0
    const head = mesh(root, flame ? orb : crystal, flame ? 0xffd452 : 0xe2fff4)
    const glow = bloom(root, tint, flame ? 2.76 : pierce ? 2.15 : 1.32)
    const tail = mesh(root, crystal, flame ? 0xff6a22 : 0x36eac4, 0.8)
    const swirl = pierce ? mesh(root, spiral, tint, 0.92) : null
    const bits = sparks(root, flame ? 18 : 10, [tint, 0xfffdc9, flame ? 0xff882c : 0x5effca])
    root.visible = false
    function update(x, y, z, yaw, age) {
      root.visible = true
      root.position.set(x, y, z)
      root.rotation.y = yaw
      const w = flame ? 0.208 : pierce ? 0.149 : 0.083
      head.scale.set(w, w, flame ? w : 0.256)
      head.rotation.z = age * 14
      glow.material.opacity = 0.8 + 0.18 * sin(age * 30)
      const len = min(age * 19 + 0.12, flame ? 1.16 : pierce ? 2.1 : 1.28)
      tail.position.z = -len * 0.5
      tail.scale.set(w * 0.76, w * 0.76, len * 0.56)
      if (swirl) {
        swirl.rotation.z = age * 20
        swirl.scale.z = len / 2.1
      }
      bits((o, i) => {
        const t = (i * 0.618 + age * 2.45) % 1,
          a = 2.398 * i + age * 5
        const s = 1 - t,
          thickness = w * (flame ? 0.36 : 0.25) * s,
          r = w * (0.66 + t)
        o.position.set(r * sin(a), r * cos(a) + (flame ? 0.36 * t * t : 0), -len * t)
        o.scale.set(thickness, thickness, s * 0.38)
      })
    }
    return { update, remove: () => destroy(root) }
  }
  function stars({ x, z }, r) {
    const root = group(),
      y = height(x, z)
    const geo = new T.PlaneGeometry(r * 2, r * 2, 22, 22)
    const p = geo.attributes.position
    for (let i = 0; i < p.count; i++) {
      const a = x + p.getX(i),
        b = z - p.getY(i)
      p.setXYZ(i, a, height(a, b) + 0.154, b)
    }
    const seal = mesh(root, geo, 0xffffff, 0.87)
    seal.material.map = sigil
    const flare = bloom(root, 0xce74ff, 6)
    const comet = new T.Group()
    root.add(comet)
    const core = mesh(comet, crystal, 0xffef89)
    core.scale.set(0.4, 0.86, 0.4)
    const shell = mesh(comet, crystal, 0xc680ff, 0.62)
    shell.scale.set(0.58, 1.28, 0.58)
    const tail = mesh(comet, crystal, 0xfff9ce, 0.73)
    tail.position.y = 2.55
    tail.scale.set(0.24, 2.9, 0.24)
    bloom(comet, 0xf8ccff, 4.3)
    const burst = mesh(root, ring, 0xfed055, 0.92)
    burst.rotation.x = -Math.PI / 2
    burst.position.set(x, y + 0.34, z)
    const shards = sparks(root, 34, [0xffcf59, 0xb478ff, 0xfffdea])
    function update(u) {
      const n = u < 0.31 ? 0 : u < 0.62 ? 1 : 2
      const t = u - [0.2, 0.51, 0.82][n]
      const lift = clamp(-t / 0.2)
      const fade = clamp(1 - t / 0.13)
      seal.material.opacity = (0.7 + 0.3 * fade) * clamp((1 - u) * 12)
      comet.visible = t <= 0.018
      comet.position.set(x + (n === 1 ? -1 : 1) * lift * 2.75, y + lift * 9 + 0.16, z - lift * 0.8)
      comet.rotation.z = n === 1 ? 0.297 : -0.297
      comet.rotation.y = u * 19
      flare.position.set(x, y + 0.69, z)
      flare.material.opacity = t < 0 ? 0.18 : fade
      burst.visible = t >= 0
      burst.scale.setScalar(r * clamp(t / 0.115))
      burst.material.opacity = fade
      shards((o, i) => {
        const a = i * 2.398 + u * 1.2
        const q = t < 0 ? 1 : 1 - fade,
          d = (0.7 + 0.3 * sin(i * 5)) * r * q
        const px = x + d * sin(a),
          pz = z + d * cos(a)
        const h = t < 0 ? lift * (0.38 + 0.29 * sin(i + u * 8)) : sin(PI * q) * (1.15 + 0.91 * cos(i))
        const w = t < 0 ? 0.047 * lift : 0.116 * fade
        o.position.set(px, height(px, pz) + 0.18 + h, pz)
        o.rotation.set(0.28 * sin(a), 0, 0.28 * cos(a))
        o.scale.set(w, w * 4, w)
      })
    }
    update(0)
    return { update, remove: () => destroy(root) }
  }
  function blink(a, b, model) {
    // Cache both ends since the caller can pass mutable combatants.
    const x = a.x,
      z = a.z,
      dx = b.x - x,
      dz = b.z - z
    const distance = Math.hypot(dx, dz),
      yaw = Math.atan2(dx, dz)
    const root = group()
    // Snapshot only the bones and transforms. The original actor owns its
    // meshes and textures, so remove these copies before the FX cleanup.
    const ghosts =
      !model || distance < 1
        ? []
        : [0, 0.46].map((t, i) => {
            const body = clone(model.body)
            const ink = new T.MeshBasicMaterial({
              color: i ? 0xff437f : 0xa640a2,
              transparent: true,
              depthWrite: false
            })
            body.traverse((o) => {
              if (o.isMesh) {
                o.material = ink
                o.castShadow = false
              }
            })
            root.add(body)
            const px = x + dx * t,
              pz = z + dz * t
            body.position.set(px, height(px, pz), pz)
            body.rotation.y = yaw
            body.scale.multiply(model.group.scale)
            function remove() {
              body.removeFromParent()
              body.traverse((o) => o.skeleton?.dispose())
              ink.dispose()
            }
            return { ink, remove }
          })
    const bits = sparks(root, 23, [0xff2985, 0xffd5ee, 0xff76c6])
    const blades = [-1, 1].map((sign) => {
      const o = mesh(root, crystal, sign === 1 ? 0xff418b : 0xffdeff, 0.9)
      o.position.set(x + dx / 2, height(x + dx / 2, z + dz / 2) + 0.96, z + dz / 2)
      o.rotation.set(-Math.atan2(height(b.x, b.z) - height(x, z) + sign * 0.84, distance), yaw, 0, 'YXZ')
      return o
    })
    const glow = bloom(root, 0xff4eaf, 3.8)
    glow.position.set(b.x, height(b.x, b.z) + 1, b.z)
    function update(f) {
      const fade = 1 - f
      glow.material.opacity = fade
      for (const ghost of ghosts) ghost.ink.opacity = fade * 0.43
      for (const o of blades) {
        o.material.opacity = fade
        o.scale.set(0.088 * fade, 0.127 * fade, distance * 0.6 + 0.38)
      }
      bits((o, i) => {
        const d = i / 23,
          w = 0.055 * fade
        const px = x + dx * d + sin(i * 4) * f,
          pz = z + dz * d + cos(i) * f
        o.position.set(px, height(px, pz) + 0.95 + 0.46 * sin(i) + 0.6 * f, pz)
        o.rotation.set(0.45 * cos(i), yaw, 0, 'YXZ')
        o.scale.set(w, w, 4 * w)
      })
    }
    update(0)
    flashes.push({ t: 0, root, ghosts, update })
  }
  function step(dt) {
    for (let i = flashes.length - 1; i >= 0; i--) {
      const v = flashes[i]
      v.t += dt
      if (v.t >= 0.34) {
        for (const ghost of v.ghosts) ghost.remove()
        destroy(v.root)
        flashes.splice(i, 1)
      } else v.update(v.t / 0.34)
    }
  }
  return {
    arrow: (pierce) => projectile(false, pierce),
    fireball: () => projectile(true, false),
    stars,
    blink,
    step
  }
}
