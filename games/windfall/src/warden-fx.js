import * as T from 'three'
import { ground } from './space.js'
import { height } from './land.js'
import { huntEffects } from './hunt-fx.js'

const { min, max, sin, cos, PI } = Math
const tau = 2 * PI
const clamp = (n) => min(1, max(0, n))
const palette = {
  rime: [0x60dcff, 0x2873e5, 0xf6ffff],
  root: [0xa3ef56, 0x1c8052, 0xffe880],
  gale: [0xbc87ff, 0x6923ce, 0xffe6ff]
}

// Curve each blade from its base to a fine tip. Facet colors stay readable
// even in the shade of a column. All copies use the same vertex buffers.
function blade(points, colors) {
  const verts = [],
    tints = [],
    indices = []
  const sides = 6
  points.forEach(([radius, y, bend], i) => {
    const tint = new T.Color(colors[i])
    for (let j = 0; j < sides; j++) {
      const a = (j * tau) / sides
      verts.push(radius * sin(a), y, bend + radius * cos(a))
      tints.push(...tint.clone().multiplyScalar([1.05, 0.6, 0.85, 0.45, 0.72, 1.12][j]).toArray())
      if (!i) continue
      const v = i * sides + j,
        w = i * sides + ((j + 1) % sides)
      indices.push(v - sides, w - sides, v, v, w - sides, w)
    }
  })
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(verts, 3))
  geo.setAttribute('color', new T.Float32BufferAttribute(tints, 3))
  geo.setIndex(indices)
  return geo
}
const crystal = blade(
  [
    [0, -0.14, 0],
    [0.24, 0.12, 0],
    [0.18, 0.6, 0],
    [0, 1, 0.08]
  ],
  [0x2944b7, 0x286cfa, 0x6cffff, 0xffffff]
)
const thorn = blade(
  [
    [0.18, -0.1, 0],
    [0.15, 0.14, 0.04],
    [0.11, 0.36, 0.13],
    [0.07, 0.62, 0.14],
    [0.045, 0.82, 0.04],
    [0, 1, -0.1]
  ],
  [0x44302a, 0x693c26, 0x8c542f, 0x63942c, 0xadff51, 0xfff382]
)
const fang = blade(
  [
    [0, -0.14, 0],
    [0.14, 0.05, 0],
    [0.135, 0.45, 0.12],
    [0.07, 0.74, 0.14],
    [0, 1, 0.04]
  ],
  [0x5f159a, 0x862adc, 0xd376ff, 0xc2aaff, 0xfffcff]
)
const star = new T.OctahedronGeometry(1)
const plane = new T.PlaneGeometry(2, 2)
const branches = [
  [0.4, 1.21, 0.69, 1.18],
  [0.62, 1.48, 0.06, 0.73],
  [0.95, 1.66, 0.97, 0.57],
  [0.45, 1.24, 1.18, 0.85],
  [0.95, 1.43, 0.3, 0.57]
]

function texture(size, draw) {
  const c = document.createElement('canvas')
  c.width = c.height = size
  const ctx = c.getContext('2d')
  ctx.translate(size / 2, size / 2)
  ctx.scale(size / 2, size / 2)
  draw(ctx)
  const map = new T.CanvasTexture(c)
  map.colorSpace = T.SRGBColorSpace
  return map
}

const glow = texture(64, (c) => {
  const grad = c.createRadialGradient(0, 0, 0, 0, 0, 1)
  for (const [r, a] of [
    [0, 1],
    [0.2, 0.58],
    [0.63, 0.12],
    [1, 0]
  ])
    grad.addColorStop(r, 'rgba(255,255,255,' + a + ')')
  c.fillStyle = grad
  c.fillRect(-1, -1, 2, 2)
})
const sigil = texture(512, (c) => {
  c.strokeStyle = c.fillStyle = 'white'
  function path(points, fill = false) {
    c.beginPath()
    for (const [x, y] of points) c.lineTo(x, y)
    if (fill) c.fill()
    else c.stroke()
  }
  for (const [r, w] of [
    [0.98, 0.013],
    [0.91, 0.02],
    [0.87, 0.009],
    [0.69, 0.012],
    [0.5, 0.018]
  ]) {
    c.beginPath()
    c.lineWidth = w
    c.arc(0, 0, r, 0, tau)
    c.stroke()
  }
  for (let i = 0; i < 72; i++) {
    c.rotate(tau / 72)
    c.fillRect(-0.006, 0.924, 0.012, 0.038)
    if (i % 6) continue
    path([
      [-0.14, 0.5],
      [0, 0.845],
      [0.14, 0.5]
    ])
    path(
      [
        [-0.045, 0.76],
        [0, 0.84],
        [0.045, 0.76],
        [0, 0.6]
      ],
      true
    )
    path([
      [-0.095, 0.39],
      [0, 0.48],
      [0.095, 0.39]
    ])
  }
})

function glowAt(parent, tint, size) {
  const s = new T.Sprite(
    new T.SpriteMaterial({ map: glow, color: tint, blending: T.AdditiveBlending, depthWrite: false })
  )
  parent.add(s)
  s.scale.setScalar(size)
  return s
}
function seal(parent, tint) {
  const o = new T.Mesh(
    plane,
    new T.MeshBasicMaterial({
      map: sigil,
      color: tint,
      side: T.DoubleSide,
      transparent: true,
      depthWrite: false
    })
  )
  o.material.forceSinglePass = true
  parent.add(o)
  return o
}
function particles(parent, geometry, n, colors) {
  const material = new T.MeshBasicMaterial({ vertexColors: !!geometry.attributes.color })
  const batch = new T.InstancedMesh(geometry, material, n)
  const item = new T.Object3D()
  if (colors) for (let i = 0; i < n; i++) batch.setColorAt(i, new T.Color(colors[i % colors.length]))
  batch.instanceMatrix.setUsage(T.DynamicDrawUsage)
  batch.frustumCulled = false
  parent.add(batch)
  return (fn) => {
    for (let i = 0; i < n; i++) {
      fn(item, i)
      item.updateMatrix()
      batch.setMatrixAt(i, item.matrix)
    }
    batch.instanceMatrix.needsUpdate = true
  }
}

// A curled, fading ribbon. The outside edge sits on the slash's damage radius.
function ribbonGeometry() {
  const geo = new T.BufferGeometry(),
    v = [],
    c = [],
    ix = []
  for (let i = 0; i <= 56; i++) {
    const t = i / 56,
      a = t * 4.86,
      w = sin(PI * t)
    for (const [f, tint, alpha] of [
      [0, 0xffffff, 0.45],
      [0.033, 0xfffbff, 1],
      [0.08, 0xd79aff, 1],
      [0.24, 0x8b2cff, 0.75],
      [0.52, 0x42048c, 0]
    ]) {
      const r = 1 - f * w
      v.push(sin(a) * r, (t - 0.5) * 0.94 + w * f, cos(a) * r)
      c.push(...new T.Color(tint).toArray(), alpha * w)
    }
    if (i < 56) for (let j = i * 5; j < i * 5 + 4; j++) ix.push(j, j + 1, j + 5, j + 1, j + 6, j + 5)
  }
  geo.setAttribute('position', new T.Float32BufferAttribute(v, 3))
  geo.setAttribute('color', new T.Float32BufferAttribute(c, 4))
  geo.setIndex(ix)
  return geo
}
const ribbon = ribbonGeometry()

export function wardenFX(scene, fx) {
  // Share the beasts' terrain-conforming shaders for matching hit indicators.
  const groundFX = huntEffects(scene)
  function effect(build) {
    const root = new T.Group()
    const update = build(root)
    update(0)
    scene.add(root)
    return {
      update,
      remove() {
        root.removeFromParent()
        // Geometry and maps are module-wide, instance buffers and materials are local.
        root.traverse((o) => {
          if (o.isInstancedMesh) o.dispose()
          o.material?.dispose()
        })
        root.clear()
      }
    }
  }

  function aura(m) {
    return effect((root) => {
      const colors = palette[m.key]
      const tree = m.key === 'root',
        wind = m.key === 'gale'
      const motes = particles(root, star, 19, [colors[0], colors[2], colors[0], 0xffffff])
      const crown = new T.Group()
      root.add(crown)
      const disc = seal(crown, colors[0])
      disc.position.set(0, wind ? 1.28 : 1.45, -0.41)
      const n = tree ? branches.length : wind ? 4 : 6
      const wings = particles(crown, tree ? thorn : wind ? fang : crystal, n * 2)
      const jewels = particles(crown, star, n * 2, [colors[2], colors[0]])
      const tips = [-1, 1].map((side) => {
        const flare = glowAt(crown, colors[0], 1.14)
        flare.position.set(side * 0.6, 1.58, -0.24)
        return flare
      })
      return (u) => {
        const a = u * tau
        root.position.set(m.x, ground(m) + (m.lift || 0), m.z)
        root.scale.setScalar(m.scale)
        root.rotation.y = m.yaw
        crown.visible = m.stage === 2
        motes((o, i) => {
          const t = (u * 2 + i * 0.618) % 1,
            angle = i * 2.4 + a,
            d = 0.58 + 0.17 * sin(i + a)
          const s = (crown.visible ? 0.035 : 0.024) * sin(PI * t)
          o.position.set(d * sin(angle), 0.07 + t * 1.95, d * cos(angle))
          o.scale.set(s, s * (tree ? 1.7 : 3), s)
          o.rotation.set(tree ? i + a : 0, angle, tree ? i : 0.29)
        })
        if (!crown.visible) return
        disc.rotation.z = tree ? -a * 0.5 : a
        disc.scale.setScalar((tree ? 0.92 : wind ? 0.88 : 0.77) + 0.035 * cos(3 * a))
        disc.material.opacity = 0.72 + 0.12 * sin(4 * a)
        for (const s of tips) s.material.opacity = 0.69 + 0.22 * cos(4 * a)
        if (wind) {
          // A clockwise bladed wheel mirrors the turning kick.
          wings((o, i) => {
            const t = (i * PI) / n + a
            const len = i % 2 ? 0.52 : 0.76
            o.position.set(0.76 * sin(t), 1.28 + 0.76 * cos(t), -0.43)
            o.rotation.set(0, PI / 2, -t - 1.11, 'ZXY')
            o.scale.set(0.55, len, 0.73)
          })
          jewels((o, i) => {
            const t = (i * PI) / n + a
            o.position.set(0.82 * sin(t), 1.28 + 0.82 * cos(t), -0.32)
            o.rotation.set(0, 0, -t)
            o.scale.set(0.054, 0.139, 0.054)
          })
          return
        }
        if (tree) {
          // A spreading antler canopy with flanking buds on each side.
          wings((o, i) => {
            const side = i < n ? -1 : 1,
              j = i % n
            const [x, y, angle, len] = branches[j]
            o.position.set(side * x, y, -0.37)
            o.rotation.set(0.03, side * 0.91, -side * (angle + 0.04 * sin(i + 2 * a)), 'YXZ')
            o.scale.set(0.64, len, 0.7)
          })
          jewels((o, i) => {
            const side = i < n ? -1 : 1,
              t = (i % n) / (n - 1)
            o.position.set(side * (0.52 + 0.79 * t), 2.13 - 0.31 * t + 0.07 * sin(2 * a + i), -0.35)
            o.rotation.set(0.2, a, -side * (0.37 + t))
            o.scale.set(0.068, 0.16, 0.068)
          })
          return
        }
        wings((o, i) => {
          const side = i < n ? -1 : 1,
            t = (i % n) / (n - 1),
            flutter = 0.08 * sin(a * 3 - t * 3)
          const angle = 0.34 + 1.65 * t + flutter
          const len = 0.88 - 0.38 * t
          o.position.set(side * (0.49 + 0.11 * t), 1.47 - 0.51 * t, -0.32 - 0.14 * t)
          o.rotation.set(-0.26 + flutter, side * 0.19, -side * angle, 'YXZ')
          o.scale.set(0.44 * len, len, 0.35 * len)
        })
        jewels((o, i) => {
          const t = (i % n) / (n - 1),
            side = i < n ? -1 : 1
          const angle = 0.43 + t * 1.28 + 0.05 * sin(3 * a + i)
          o.position.set(side * (0.78 + 0.09 * cos(a * 2 + i)) * sin(angle), 1.42 + 0.82 * cos(angle), -0.1)
          o.rotation.set(0.04, a, -side * angle)
          o.scale.set(0.042, 0.113, 0.042)
        })
      }
    })
  }

  function summon(m) {
    return effect((root) => {
      const colors = palette[m.key],
        base = seal(root, colors[0]),
        halo = seal(root, colors[2])
      const sparks = particles(root, star, 57, [colors[0], colors[2], 0xffffff])
      const light = glowAt(root, colors[0], 5)
      root.position.set(m.x, ground(m), m.z)
      light.position.y = 0.48
      fx?.flash(m.x, ground(m) + 1, m.z, colors[0], 4.2)
      return (u) => {
        const fade = clamp((1 - u) * 4),
          w = (m.scale || 1.7) * 1.68
        base.rotation.set(-PI / 2, 0, u * 2.1)
        base.position.y = 0.18
        base.scale.setScalar(w * (1 - (1 - u) ** 5))
        base.material.opacity = fade
        halo.rotation.set(-PI / 2, 0, -u * 2.8)
        halo.position.y = 0.23 + u * u * 4.4
        halo.scale.setScalar(w * (0.5 + 0.4 * sin(PI * u)))
        halo.material.opacity = 0.85 * fade
        light.material.opacity = 0.79 * fade
        sparks((o, i) => {
          const a = i * 2.4 + u * 1.7,
            d = w * (0.56 + 0.31 * sin(i * 9.1)),
            t = (i * 0.618 + u * 1.35) % 1
          const s = 0.054 * fade * sin(PI * t)
          o.position.set(d * sin(a), 0.25 + 5 * t, d * cos(a))
          o.rotation.set(0.19, a, 0, 'YXZ')
          o.scale.set(s, s * (i % 4 === 0 ? 22 : 4), s)
        })
      }
    })
  }

  function shard(origin, yaw) {
    return effect((root) => {
      const head = new T.Mesh(crystal, new T.MeshBasicMaterial({ vertexColors: true }))
      root.add(head)
      head.rotation.x = PI / 2
      head.scale.set(1, 0.83, 1)
      head.position.z = -0.29
      const light = glowAt(root, 0x5deaff, 1.8)
      const trail = particles(root, star, 12, [0xa5ffff, 0xf8ffff, 0x20baff])
      root.rotation.y = yaw
      return (u) => {
        root.position.set(origin.x, ground(origin) + 1.05, origin.z)
        head.rotation.y = u * 16
        light.material.opacity = 0.95 + 0.05 * sin(u * 41)
        trail((o, i) => {
          const t = (i * 0.618 + u * 5) % 1,
            a = i * 2.4 + u * 12,
            r = 0.06 + t * 0.22,
            w = 0.068 * (1 - t)
          o.position.set(sin(a) * r, cos(a) * r, -0.17 - t * 1.67)
          o.scale.set(w, w, w * 4)
        })
      }
    })
  }

  function eruption({ x, z }, r, tree) {
    return effect((root) => {
      const colors = palette[tree ? 'root' : 'rime']
      const n = tree ? 9 : 13
      const spikes = particles(root, tree ? thorn : crystal, n)
      const debris = particles(root, star, 2 * n, [colors[0], colors[2], tree ? 0x4aaa1f : 0xcaffff])
      const light = glowAt(root, colors[0], r * 1.9)
      light.position.set(x, height(x, z) + 0.22, z)
      return (u) => {
        const envelope = clamp(1 - u * 1.55)
        light.material.opacity = envelope
        spikes((o, i) => {
          const angle = i * 2.4,
            radial = i ? 0.28 + (0.5 * i) / n : 0
          const d = radial * r,
            px = x + d * sin(angle),
            pz = z + d * cos(angle)
          const progress = clamp((u - 0.1 * radial) * 5.8)
          const rise = (1 - (1 - progress) ** 3) * clamp((1 - u) * 2.65)
          const h = rise * (1.04 + 0.5 * cos(i * 4.2) + 0.8 * (1 - radial))
          o.position.set(px, height(px, pz) - 0.02, pz)
          o.rotation.set(
            tree ? -0.31 + 0.49 * (1 - rise) : radial * 0.43,
            angle,
            tree ? 0.22 * cos(i) : 0,
            'YXZ'
          )
          const width = (tree ? 1.46 : 1.03) * min(1.55, r * 0.6) * rise
          o.scale.set(width, h, width)
        })
        debris((o, i) => {
          const d = (0.36 + 0.52 * u) * r,
            a = i * 2.4 + u * 0.79
          const px = x + sin(a) * d,
            pz = z + cos(a) * d
          const s = 0.115 * sin(PI * u)
          o.position.set(px, height(px, pz) + 0.11 + sin(PI * u) * (1.09 + 0.97 * sin(i)), pz)
          o.rotation.set(2.4 * i + u * 4, a, u * 7)
          o.scale.set(s, s * 2.5, s * 0.53)
        })
      }
    })
  }
  function slice(at, r) {
    return effect((root) => {
      root.position.set(at.x, ground(at) + 1, at.z)
      const blades = [0, 1, 2].map(() => {
        const mat = new T.MeshBasicMaterial({
          vertexColors: true,
          transparent: true,
          side: T.DoubleSide,
          depthWrite: false
        })
        mat.forceSinglePass = true
        const mesh = new T.Mesh(ribbon, mat)
        root.add(mesh)
        return mesh
      })
      const sparks = particles(root, star, 31, [0xffdcff, 0xa35cff, 0xd685ff])
      return (u) => {
        const q = 1 - (1 - u) ** 3,
          fade = clamp(1.5 - 1.55 * u)
        blades.forEach((blade, i) => {
          const size = r * (0.78 + 0.22 * sin(q * 2) - i * 0.079)
          blade.rotation.set(0.14 * cos(i * 2.4), i * 2.4 + q * 7, 0.13 * sin(i * 2.4), 'YXZ')
          blade.scale.set(size, 1, size)
          blade.material.opacity = fade
          blade.position.y = i * 0.39 - 0.54 + u * 0.35
        })
        sparks((o, i) => {
          const a = i * 2.4 + q * 3,
            d = r * (0.87 + 0.12 * cos(i * 7)),
            s = 0.066 * fade
          o.position.set(sin(a) * d, 0.66 * sin(i * 4.32) + u - 0.5, cos(a) * d)
          o.rotation.set(0, a, 0.1)
          o.scale.set(s * 6, s, s)
        })
      }
    })
  }
  return {
    aura,
    summon,
    shard,
    slice,
    ice: (at, r) => eruption(at, r, false),
    roots: (at, r) => eruption(at, r, true),
    wave: (at, r) => groundFX.wave(at, r, 0x94ee35),
    lane: (at, yaw, length, width) =>
      groundFX.lane(at, { x: at.x + sin(yaw) * length, z: at.z + cos(yaw) * length }, width, 0xc347ff)
  }
}
