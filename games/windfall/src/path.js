import * as T from 'three'

// A shared limestone surface. Large mineral patches, short veins and a little
// grit break up the facets when the camera is low over the road.
function limestone(random) {
  const canvas = document.createElement('canvas')
  canvas.width = canvas.height = 512
  const ctx = canvas.getContext('2d')
  ctx.fillStyle = '#e7e6de'
  ctx.fillRect(0, 0, 512, 512)
  for (let i = 0; i < 3400; i++) {
    const x = random() * 512,
      z = random() * 512
    const r = (i < 140 ? 52 : i < 430 ? 16 : 3) * random() + 0.5
    ctx.fillStyle = i % 3 ? '#7963432c' : '#ffffffcf'
    ctx.beginPath()
    ctx.moveTo(x - r, z)
    ctx.lineTo(x - r * 0.45, z + r * 0.48)
    ctx.lineTo(x + r * 0.7, z + r * 0.18)
    ctx.lineTo(x + r, z - r * 0.27)
    ctx.lineTo(x + r * 0.21, z - r * 0.46)
    ctx.fill()
  }
  for (let i = 0; i < 31; i++) {
    const x = random() * 512,
      z = random() * 512
    const angle = random() * 6.28
    ctx.setTransform(Math.cos(angle), Math.sin(angle), -Math.sin(angle), Math.cos(angle), x, z)
    ctx.strokeStyle = '#58453381'
    ctx.lineWidth = 1 + random() * 2
    ctx.beginPath()
    ctx.moveTo(0, 0)
    ctx.lineTo(8, 21)
    ctx.lineTo(5, 27)
    ctx.lineTo(24, 55)
    ctx.lineTo(21, 66)
    ctx.moveTo(5, 27)
    ctx.lineTo(-21, 29)
    ctx.lineTo(-28, 37)
    ctx.stroke()
  }
  const map = new T.CanvasTexture(canvas)
  map.wrapS = map.wrapT = T.RepeatWrapping
  map.anisotropy = 4
  return map
}

export function makePath(scene, { height, path, sites }) {
  let seed = 84231
  const rand = () => (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296
  const range = (a, b) => a + rand() * (b - a)
  const pick = (list) => list[Math.floor(list.length * rand())]
  const pos = [],
    uv = [],
    color = [],
    indices = []
  const stone = [0xe3cba2, 0xd6c5a9, 0xc3b99e, 0xe9d5ac, 0xb9b79b, 0xe5d7bc]
  const leaf = [0xdd6735, 0xf79c2d, 0xffbe38, 0xd85121, 0xf4d259]
  function vertex(x, z, dy, c, tint) {
    pos.push(x, height(x, z) + dy, z)
    uv.push(x * 0.65, z * 0.65)
    color.push(c.r * tint, c.g * tint, c.b * tint)
    return pos.length / 3 - 1
  }

  // Broken corners and a darker bevel on the parts embedded in the earth.
  function slab(x, z, w, d, angle) {
    const cs = Math.cos(angle),
      sn = Math.sin(angle)
    const a = w * 0.5,
      b = d * 0.5
    const top = range(0.022, 0.044),
      notch = () => range(0.07, 0.69)
    const outline = [
      [-a + a * notch(), b],
      [a - a * notch(), b],
      [a, b - b * notch()],
      [a, -b + b * notch()],
      [a - a * notch(), -b],
      [-a + a * notch(), -b],
      [-a, -b + b * notch()],
      [-a, b - b * notch()]
    ]
    const c = new T.Color(pick(stone)).multiplyScalar(range(0.89, 1.09))
    const first = pos.length / 3
    for (const [u, v] of outline) {
      const dx = u * cs - v * sn,
        dz = u * sn + v * cs
      const rim = 1 + range(0.023, 0.07) / Math.hypot(dx, dz)
      vertex(x + dx, z + dz, top + range(-0.012, 0.012), c, range(0.84, 1.16))
      vertex(x + dx * rim, z + dz * rim, -0.007, c, range(0.24, 0.5))
    }
    for (let j = 0; j < 8; j++) {
      const i = first + 2 * j,
        k = first + 2 * ((j + 1) % 8)
      if (j > 0 && j < 7) indices.push(first, i, k)
      indices.push(i, i + 1, k, k, i + 1, k + 1)
    }
  }
  function scatter(x, z, r, fallen) {
    const c = new T.Color(pick(fallen ? leaf : stone))
    const a = rand() * Math.PI * 2,
      dx = r * Math.cos(a),
      dz = r * Math.sin(a)
    const mid = vertex(x, z, r * 0.19 + 0.011, c, 1)
    const sides = fallen
      ? [
          [0.92, 0],
          [0.18, -0.41],
          [-0.58, -0.28],
          [-1, 0],
          [-0.2, 0.45]
        ]
      : [
          [1, 0],
          [0.12, -0.63],
          [-0.84, -0.26],
          [-0.38, 0.63],
          [0.51, 0.54]
        ]
    for (const [u, v] of sides)
      vertex(x + u * dx - v * dz, z + u * dz + v * dx, fallen ? 0.009 : -0.004, c, range(0.59, 1.05))
    for (let j = 0; j < 5; j++) indices.push(mid, mid + 1 + j, mid + 1 + ((j + 1) % 5))
  }
  function strip(x, z, endX, endZ, main = false) {
    const len = Math.hypot(endX - x, endZ - z),
      dx = (endX - x) / len,
      dz = (endZ - z) / len
    const theta = Math.atan2(dx, -dz)
    let s = main ? 0 : 2.8
    while (s < len - (main ? 0 : 2.4)) {
      const step = range(0.5, 0.89),
        cx = x + dx * s,
        cz = z + dz * s
      const density = (main ? 0.74 : 0.49) + 0.23 * Math.sin(s * 1.42) + 0.14 * Math.sin(s * 0.57)
      let side = range(-1.75, -1.08)
      while (side < 1.12) {
        const span = range(0.56, 1.17)
        const across = side + span * 0.5
        side += span
        if (Math.abs(across) > 1.14 || rand() > density - 0.13 * Math.abs(across)) continue
        const ox = cx - dz * across,
          oz = cz + dx * across
        if (path(ox, oz) > 1.29) continue
        slab(ox, oz, span * range(0.72, 0.94), step * range(0.68, 0.88), theta + range(-0.18, 0.18))
      }
      for (let j = 0; j < 2; j++) {
        const off = range(0.65, 1.56) * (j ? 1 : -1)
        const u = cx - dz * off,
          v = cz + dx * off
        if (rand() < 0.68) {
          for (let k = 0; k < 5; k++)
            scatter(u + range(-0.32, 0.32), v + range(-0.32, 0.32), range(0.02, 0.12), false)
        }
        if (rand() < 0.24) scatter(u, v, range(0.046, 0.1), true)
      }
      s += step
    }
  }
  const [west, east, centre, north] = sites
  strip(0, 50, north.x, north.z, true)
  for (const { x, z } of [west, east]) {
    strip(x, z, 0, 24)
    strip(x, z, centre.x, centre.z)
    strip(x, z, north.x, north.z)
  }
  // Chips of the original paving survive in the grass at either shoulder.
  for (let i = 0; i < 380; i++) {
    const a = rand() * Math.PI * 2,
      x = range(-1.64, 1.64),
      z = range(-40, 50)
    if (Math.abs(x) < 0.68) continue
    if (i % 4 === 0) {
      for (let j = 0; j < 3; j++)
        scatter(x + range(-0.24, 0.24), z + range(-0.24, 0.24), range(0.052, 0.13), true)
    } else if (i % 3 === 0) {
      slab(x, z, range(0.22, 0.52), range(0.13, 0.34), a)
    } else {
      scatter(x, z, range(0.09, 0.18), false)
    }
  }
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
  geo.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  geo.setAttribute('color', new T.Float32BufferAttribute(color, 3))
  geo.setIndex(indices)
  geo.computeVertexNormals()
  const mesh = new T.Mesh(geo, new T.MeshLambertMaterial({ map: limestone(rand), vertexColors: true }))
  mesh.receiveShadow = true
  scene.add(mesh)
}
