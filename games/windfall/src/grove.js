import * as THREE from 'three'

const TAU = Math.PI * 2
const V = (x, y, z) => new THREE.Vector3(x, y, z)

// Deep shade, coloured half-light and the bright ends of each spray.
const maple = ['#842238', '#e44222', '#ffab49']
const amber = ['#a44325', '#f99124', '#ffda58']
const jade = ['#154249', '#317467', '#a9cb59']
const laurel = ['#1e5450', '#6b9d44', '#dedf62']
const palettes = [maple, amber, jade, laurel].map((ramp) => ramp.map((c) => new THREE.Color(c)))

// Four different sprays. Alpha carries the silhouette; red is the light ramp.
// Baking the small leaves once keeps the number of moving vertices modest.
function leafAtlas(random) {
  const canvas = document.createElement('canvas')
  canvas.width = canvas.height = 1024
  const ctx = canvas.getContext('2d')
  const paint = (t) => {
    const shade = Math.round(255 * THREE.MathUtils.clamp(t, 0, 1))
    ctx.fillStyle = `rgb(${shade},0,0)`
  }
  function leaf(x, y, a, d, light) {
    ctx.setTransform(Math.cos(a), Math.sin(a), -Math.sin(a), Math.cos(a), x, y)
    paint(light)
    ctx.beginPath()
    ctx.moveTo(-d * 0.15, 0)
    ctx.lineTo(0.12 * d, -0.22 * d)
    ctx.lineTo(0.41 * d, -0.14 * d)
    ctx.lineTo(0.38 * d, -0.33 * d)
    ctx.lineTo(d, -0.1 * d)
    ctx.lineTo(0.55 * d, 0.21 * d)
    ctx.lineTo(0.56 * d, 0.1 * d)
    ctx.lineTo(0.29 * d, 0.23 * d)
    ctx.fill()
  }
  for (let tile = 0; tile < 4; ++tile) {
    const x0 = (tile % 2) * 512 + 256,
      y0 = (tile >> 1) * 512 + 256
    const sparse = tile === 3
    const arms = sparse ? 8 : 22
    for (let i = 0; i < arms; ++i) {
      const a = i * 2.39996 + tile
      const radius = 126 + random() * 69
      const tint = random() * 0.34 - 0.17
      for (let j = 0; j < 7; ++j) {
        const r = (j + 1) / 7
        const x = Math.cos(a) * radius * r
        const y = Math.sin(a) * radius * r + (r * r - 0.5) * 24
        const l = 0.42 + tint - y * 0.00155 + 0.11 * r
        if (!sparse && j < 5) {
          ctx.resetTransform()
          paint(l - 0.16)
          ctx.beginPath()
          ctx.arc(x0 + x, y0 + y, 26 + random() * 19, 0, TAU)
          ctx.fill()
        }
        for (let k = 0; k < 6; ++k) {
          const angle = a + (random() - 0.5) * 3.4
          const d = 15 + random() * 30
          leaf(
            x0 + x + (random() - 0.5) * 34,
            y0 + y + (random() - 0.5) * 34,
            angle + 0.42 * Math.cos(angle),
            d,
            l + (random() - 0.5) * 0.47
          )
        }
      }
    }
  }
  return new THREE.CanvasTexture(canvas)
}

function leafMaterials(random, time) {
  const settings = { map: leafAtlas(random), alphaTest: 0.34, side: THREE.DoubleSide }
  const foliage = new THREE.MeshBasicMaterial(settings)
  const depth = new THREE.MeshDepthMaterial({ ...settings, depthPacking: THREE.RGBADepthPacking })
  // Use the same motion and alpha cutout for the sun's view and the camera.
  for (const mat of [foliage, depth]) {
    mat.onBeforeCompile = (shader) => {
      shader.uniforms.uTime = time
      shader.vertexShader =
        `
        uniform float uTime;
        attribute vec3 origin, shade, colour, highlight;
        attribute vec4 spray;
        varying vec3 vShade, vColour, vHighlight;
        varying float vLight;
      ` +
        shader.vertexShader.replace(
          '#include <project_vertex>',
          `
        vMapUv = (uv + vec2(mod(spray.z, 2.), 1. - floor(spray.z * .5))) * .5;
        vShade = shade;
        vColour = colour;
        vHighlight = highlight;
        vLight = spray.w;
        vec4 mvPosition = modelViewMatrix * vec4(origin, 1.);
        float phase = dot(origin, vec3(.57,.63,.23));
        float wind = sin(uTime * 1.8 - phase) + .35 * sin(uTime * 3.2 - 3. * phase);
        float a = .24 * sin(phase * 8.) + .037 * wind;
        vec2 xy = mat2(cos(a), sin(a), -sin(a), cos(a)) * (position.xy * spray.xy);
        // Clear the lens when the player orbits through a low branch.
        #ifndef DEPTH_PACKING
          xy *= smoothstep(1.7, 4., -mvPosition.z);
        #endif
        mvPosition.xy += xy + vec2(wind * .022, wind * .009) * spray.x;
        gl_Position = projectionMatrix * mvPosition;
      `
        )
      if (mat === foliage) {
        shader.fragmentShader =
          `
          varying vec3 vShade, vColour, vHighlight;
          varying float vLight;
        ` +
          shader.fragmentShader.replace(
            '#include <map_fragment>',
            `
          vec4 texel = texture2D(map, vMapUv);
          float l = texel.r + vLight;
          diffuseColor.rgb = mix(mix(vShade, vColour, smoothstep(.04,.52,l)),
                                 vHighlight, smoothstep(.48,1.05,l));
          diffuseColor.a = texel.a;
        `
          )
      }
    }
  }
  return { foliage, depth }
}

function barkTexture(random) {
  const canvas = document.createElement('canvas')
  canvas.width = 256
  canvas.height = 512
  const ctx = canvas.getContext('2d')
  ctx.fillStyle = '#baaba2'
  ctx.fillRect(0, 0, 256, 512)
  for (let i = 0; i < 340; ++i) {
    const x = 256 * random(),
      y = 512 * random()
    const w = (i < 65 ? 9 : 4) * random(),
      h = (i < 65 ? 193 : 75) * random()
    const bend = w * (random() - 0.5)
    ctx.fillStyle = i % 5 < 2 ? '#452a3452' : '#fff0bc52'
    ctx.beginPath()
    ctx.moveTo(x, y - h)
    ctx.lineTo(x + bend + w, y)
    ctx.lineTo(x, y + h * 0.54)
    ctx.lineTo(x + bend, y + h * 0.16)
    ctx.fill()
  }
  return new THREE.CanvasTexture(canvas)
}

export function makeGrove(scene, { height, block, sites, path }) {
  let seed = 33917
  const random = () => (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296
  const range = (a, b) => a + (b - a) * random()
  const time = { value: 0 }
  const { foliage, depth } = leafMaterials(random, time)
  const positions = [],
    colours = [],
    indices = [],
    uvs = [],
    centres = []
  const sprays = [],
    shadows = [],
    tones = [],
    highlights = []
  const trunks = []
  function spray(p, w, h, palette, light, sparse = false) {
    const [dark, base, sun] = palettes[palette]
    centres.push(p.x, p.y, p.z)
    sprays.push(w, h, sparse ? 3 : Math.floor(random() * 3), light)
    shadows.push(dark.r, dark.g, dark.b)
    tones.push(base.r, base.g, base.b)
    highlights.push(sun.r, sun.g, sun.b)
  }

  // Join tapered rings along a bent centreline. Bark facets follow the grain.
  const bark = new THREE.Color('#835549')
  function branch(points, radii, sides) {
    let axis = V(0.28, 0.12, 1)
    const flutes = Array.from({ length: sides }, () => range(0.72, 1.22))
    for (let i = 0; i < points.length; ++i) {
      const p = points[i]
      const tangent = (points[i + 1] || p)
        .clone()
        .sub(points[i - 1] || p)
        .normalize()
      const side = V().crossVectors(tangent, axis).normalize()
      axis = V().crossVectors(side, tangent).normalize()
      const start = positions.length / 3
      for (let j = 0; j <= sides; ++j) {
        const a = (j * TAU) / sides
        const v = p
          .clone()
          .addScaledVector(axis, Math.cos(a) * radii[i])
          .addScaledVector(side, Math.sin(a) * radii[i])
        positions.push(v.x, v.y, v.z)
        uvs.push(j / sides, i / (points.length - 1))
        const l = flutes[j % sides] * (i === 0 ? 0.68 : 1)
        colours.push(bark.r * l, bark.g * l, bark.b * l)
        if (i === 0 || j === 0) continue
        const u = start + j,
          prev = u - sides - 1
        indices.push(prev - 1, prev, u - 1, u - 1, prev, u)
      }
    }
  }

  function crown(p, radius, palette, light) {
    const tall = palette === 2 ? 0.99 : 0.7
    spray(p, 2.6 * radius, 2.1 * radius * tall, palette, light)
    for (let j = 0; j < 8; ++j) {
      const a = j * 2.39996
      const h = range(-0.34, 0.48)
      const d = range(0.65, 1) * radius
      const q = V(Math.cos(a) * d, h * radius * tall, Math.sin(a) * d).add(p)
      const l = light + h * 0.31 - 0.12 * Math.cos(a) + 0.06 * Math.sin(a)
      const w = range(1.02, 1.8) * radius
      spray(q, w, w * tall, palette, l)
      if (j % 3 === 0) {
        const tip = q.clone().lerp(p, -0.6)
        spray(tip, w * 0.76, w * 0.58, palette, l, true)
      }
    }
  }

  function tree(x, z, scale, palette, facing = random() * TAU) {
    const y = height(x, z),
      c = Math.cos(facing),
      s = Math.sin(facing)
    const point = (u, v, w) => V(x + (u * c - w * s) * scale, y + v * scale, z + (u * s + w * c) * scale)
    const width = scale * range(0.65, 1.09)
    const lean = range(0.15, 1.13)
    const centre = [
      point(0, -0.35, 0),
      point(0, 0.35, 0),
      point(-lean * 0.24, 1.32, 0.12),
      point(0.18, 2.31, 0.08),
      point(lean, 3.47, -0.07),
      point(lean * 0.85, 4.58, 0),
      point(lean + 0.45, 5.73, 0.18)
    ]
    branch(
      centre,
      [0.65, 0.46, 0.34, 0.32, 0.22, 0.13, 0.036].map((r) => r * width),
      8
    )
    block(x, z, 0.45 * width)
    trunks.push({ x, z })
    for (let i = 0; i < 6; ++i) {
      const a = (i * TAU) / 6 + random() * 0.5
      const end = point(Math.cos(a), 0, Math.sin(a)).lerp(centre[1], range(-1.15, -0.42))
      end.y = height(end.x, end.z) - 0.08
      const mid = end.clone().lerp(centre[1], 0.54)
      mid.y = height(mid.x, mid.z) + 0.14 * scale
      branch([centre[2].clone().lerp(centre[1], 0.59), mid, end], [0.26 * width, 0.18 * width, 0.02], 5)
    }
    const phase = random() * TAU
    const n = palette === 2 ? 8 : 7
    for (let i = 0; i < n; ++i) {
      const a = phase + i * 2.4
      const t = i / n
      const start = centre[3 + Math.floor(t * 3)]
      const x1 = Math.cos(a),
        z1 = Math.sin(a)
      const reach = (palette === 2 ? 2.08 : 2.8) * range(0.83, 1.22) * (1 - 0.55 * t)
      const h = 3.52 + t * (palette === 2 ? 3.34 : 2.14) + range(-0.28, 0.32)
      const end = point(x1 * reach + lean, h, z1 * reach)
      const joint = end
        .clone()
        .lerp(start, 0.54)
        .add(point(0.37 * z1, -0.24, -0.37 * x1).sub(V(x, y, z)))
      const elbow = joint.clone().lerp(end, 0.68)
      elbow.y -= 0.18 * scale
      const thick = width * (0.162 - 0.08 * t)
      branch([start, joint, elbow, end], [thick, thick * 0.74, thick * 0.45, 0.022], 5)
      const fork = point(x1 * reach * 0.78 - z1 * 0.92 + lean, h - 0.13, z1 * reach * 0.78 + x1 * 0.92)
      const bend = fork.clone().lerp(joint, 0.39)
      bend.y -= 0.24 * scale
      branch([joint, bend, fork], [thick * 0.59, thick * 0.32, 0.016], 4)
      spray(fork, 1.9 * scale, 1.22 * scale, palette, -0.16 + 0.18 * t)
      crown(end, scale * range(0.92, 1.3), palette, -0.13 + 0.23 * t)
    }
    crown(centre[6], scale * 1.32, palette, 0.12)
  }

  function bush(x, z, size, palette) {
    const n = Math.floor(range(5, 9))
    for (let i = 0; i < n; ++i) {
      const a = (i * TAU) / n
      const w = size * range(0.8, 1.48)
      const d = size * range(0.08, 0.66)
      const u = x + Math.cos(a) * d,
        v = z + Math.sin(a) * d
      spray(
        V(u, height(u, v) + w * 0.21, v),
        w,
        w * range(0.74, 1.14),
        palette,
        -0.09 * Math.cos(a) + range(-0.18, 0.11),
        i % 3 === 0
      )
    }
  }

  function clear(x, z) {
    return path(x, z) > 2.6 && sites.every((p, i) => (x - p.x) ** 2 + (z - p.z) ** 2 > (i === 3 ? 17 : 12) ** 2)
  }
  // Frame the starting vista without encroaching on any path out of camp.
  function frame(x, z, scale, palette, facing) {
    for (let offset = 0; offset < 6; ++offset) {
      const depth = z + (z < 24 ? -offset : offset)
      if (clear(x, depth)) return tree(x, depth, scale, palette, facing)
    }
  }
  frame(-10.1, 19.8, 1.17, 0, -0.05)
  frame(10.8, 19.6, 1.23, 1, Math.PI)
  frame(-12, 28, 0.95, 1)
  frame(11.2, 29, 1.05, 0)
  if (clear(-4.5, 29)) bush(-4.5, 29, 1.1, 2)
  if (clear(5, 28.2)) bush(5, 28.2, 1.06, 3)
  if (clear(5.6, 27.7)) bush(5.6, 27.7, 0.61, 0)

  for (let i = 0; i < 340 && trunks.length < 94; ++i) {
    const a = random() * TAU,
      r = Math.sqrt(random()) * 77
    const x = Math.cos(a) * r,
      z = Math.sin(a) * r
    if (
      !clear(x, z) ||
      Math.abs(x) < (z > 6 ? 10 : 7) ||
      trunks.some((p) => (x - p.x) ** 2 + (z - p.z) ** 2 < 31)
    )
      continue
    const palette = random() < 0.38 ? 2 : random() < 0.6 ? 1 : 0
    tree(x, z, range(0.7, 1.35), palette)
  }
  for (const p of trunks) {
    for (let i = 0; i < 3; i++) {
      const a = random() * TAU,
        d = range(1.45, 3.5)
      const x = p.x + d * Math.cos(a),
        z = p.z + d * Math.sin(a)
      if (clear(x, z)) bush(x, z, range(0.58, 1.5), random() < 0.54 ? 2 : 3)
    }
  }

  const wood = new THREE.BufferGeometry()
  wood.setIndex(indices)
  wood.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3))
  wood.setAttribute('color', new THREE.Float32BufferAttribute(colours, 3))
  wood.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2))
  wood.computeVertexNormals()
  const stems = new THREE.Mesh(
    wood,
    new THREE.MeshLambertMaterial({ vertexColors: true, map: barkTexture(random) })
  )
  stems.castShadow = stems.receiveShadow = true
  scene.add(stems)
  const cards = new THREE.InstancedBufferGeometry().copy(new THREE.PlaneGeometry())
  cards.instanceCount = centres.length / 3
  for (const [name, values] of Object.entries({
    origin: centres,
    spray: sprays,
    shade: shadows,
    colour: tones,
    highlight: highlights
  })) {
    cards.setAttribute(
      name,
      new THREE.InstancedBufferAttribute(new Float32Array(values), name === 'spray' ? 4 : 3)
    )
  }
  const canopy = new THREE.Mesh(cards, foliage)
  canopy.frustumCulled = false
  canopy.castShadow = true
  canopy.customDepthMaterial = depth
  scene.add(canopy)
  return (seconds) => {
    time.value = seconds
  }
}
