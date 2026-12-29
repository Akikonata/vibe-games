import * as THREE from 'three'

const tau = 2 * Math.PI
const { sin, cos, abs, PI } = Math
const lime = 0xebe0c7,
  chalk = 0xffefcf,
  buff = 0xcecbba,
  shade = 0x7d8884
const slate = 0x355661,
  patina = 0x3e7677,
  brass = 0xd38c3b,
  gold = 0xffcc67
const moss = 0x819049,
  jade = 0x45fff1

// Bake each site into one flat-shaded mesh. Vertex tint also shades the recesses.
function masonry() {
  const positions = [],
    colors = []
  const color = new THREE.Color()
  function face(c, a, b, d, e) {
    color.set(c)
    if (c === jade) color.multiplyScalar(1.64)
    const tri = (p, q, r) => {
      positions.push(...p, ...q, ...r)
      for (let i = 0; i < 3; i++) colors.push(color.r, color.g, color.b)
    }
    tri(a, b, d)
    if (e) tri(a, d, e)
  }
  function cap(c, points) {
    for (let i = 1; i < points.length - 1; i++) face(c, points[0], points[i], points[i + 1])
  }
  function join(c, base, top) {
    for (let i = 0; i < base.length; i++) {
      const j = (i + 1) % base.length
      face(c, base[i], base[j], top[j], top[i])
    }
  }
  // Clipped corners and a pitched fracture plane for the broken capstones.
  function block(x, y, z, w, h, d, c, angle = 0, taper = 1, slope = 0) {
    const a = cos(angle),
      b = sin(angle)
    const r = Math.min(w, d) * 0.14,
      u = w / 2,
      v = d / 2
    const section = [
      [-u + r, v],
      [u - r, v],
      [u, v - r],
      [u, -v + r],
      [u - r, -v],
      [-u + r, -v],
      [-u, -v + r],
      [-u, v - r]
    ]
    function rim(dy, scale, tilt) {
      return section.map(([i, j]) => [
        x + (a * i + b * j) * scale,
        y + dy + i * tilt,
        z + (a * j - b * i) * scale
      ])
    }
    const base = rim(0, 1, 0),
      top = rim(h, taper, slope)
    join(c, base, top)
    cap(c, top)
    cap(c, base.reverse())
  }
  // Faceted spearheads, inlays and free-standing crystals.
  function jewel(x, y, z, width, h, d, c, angle = 0) {
    const p = (i, j) => [x + i * cos(angle) + j * sin(angle), y, z + j * cos(angle) - i * sin(angle)]
    const corners = [p(-width, 0), p(0, d), p(width, 0), p(0, -d)]
    for (let i = 0; i < 4; i++) {
      const a = corners[i],
        b = corners[(i + 1) % 4]
      face(c, a, b, [x, y + h, z])
      face(c, b, a, [x, y - h, z])
    }
  }
  // Annular wedge cut in the XY plane, including radial end faces.
  function arc(x, y, z, inner, outer, depth, start, end, c, segments = 2) {
    function section(t) {
      const p = (r, d) => [x + r * sin(t), y + r * cos(t), z + d]
      return [p(inner, -depth / 2), p(outer, -depth / 2), p(outer, depth / 2), p(inner, depth / 2)]
    }
    let prev = section(start)
    cap(c, prev.slice().reverse())
    for (let i = 1; i <= segments; i++) {
      const next = section(start + ((end - start) * i) / segments)
      join(c, prev, next)
      prev = next
    }
    cap(c, prev)
  }
  function mesh(material) {
    const geo = new THREE.BufferGeometry()
    geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3))
    geo.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3))
    geo.computeVertexNormals()
    if (material.map) {
      const { normal, position } = geo.attributes
      const uv = new Float32Array(2 * position.count)
      for (let i = 0; i < position.count; i++) {
        const side = abs(normal.getX(i)) > 0.56,
          top = abs(normal.getY(i)) > 0.72
        uv[i * 2] = (side ? position.getZ(i) : position.getX(i)) * 0.34
        uv[i * 2 + 1] = (top ? position.getZ(i) : position.getY(i)) * 0.32
      }
      geo.setAttribute('uv', new THREE.BufferAttribute(uv, 2))
    }
    return new THREE.Mesh(geo, material)
  }
  return { block, jewel, arc, mesh }
}

// Tileable, stepped pigment washes give the stone a mottled finish at close range.
function limestone(random) {
  const w = 256,
    noise = new Float32Array(w * w),
    texels = new Uint8Array(w * w * 4)
  for (let n = 4; n <= w; n *= 2) {
    const grid = Float32Array.from({ length: n * n }, random)
    const sample = (i, j) => grid[(i % n) + (j % n) * n]
    for (let i = 0; i < noise.length; i++) {
      const u = ((i % w) * n) / w,
        v = (Math.floor(i / w) * n) / w
      const a = Math.floor(u),
        b = Math.floor(v)
      const row = (y) => sample(a, y) * (1 - u + a) + sample(a + 1, y) * (u - a)
      const tone = row(b) * (1 - v + b) + row(b + 1) * (v - b)
      noise[i] += (tone - 0.5) * Math.pow(4 / n, 0.41)
    }
  }
  for (let i = 0; i < noise.length; i++) {
    const t = noise[i]
    const level = t < -0.67 ? 132 : t < -0.49 ? 167 : t < -0.27 ? 192 : t < -0.08 ? 215 : t < 0.16 ? 234 : 254
    const moss = t < -0.49
    texels.set([level, moss ? level + 16 : level, moss ? level - 36 : level, 255], 4 * i)
  }
  const map = new THREE.DataTexture(texels, w, w)
  map.generateMipmaps = true
  map.wrapS = map.wrapT = THREE.RepeatWrapping
  map.minFilter = THREE.LinearMipmapLinearFilter
  map.magFilter = THREE.LinearFilter
  map.needsUpdate = true
  return map
}

// A single woven pennant shared by all the flag meshes.
function pennant() {
  const w = 128,
    h = 320,
    pixels = new Uint8Array(w * h * 4)
  for (let j = 0; j < h; j++)
    for (let i = 0; i < w; i++) {
      const u = (2 * i + 1) / w - 1,
        a = abs(u),
        y = (j + 0.5) / h
      const v = 5 * y - 1.65,
        r = Math.hypot(u, v),
        t = Math.atan2(u, v)
      const border = 4.27 + a * 0.66 - 5 * y
      const ring = abs(r - 0.57) < 0.022 || (abs(r - 0.67) < 0.034 && cos(8 * t) > -0.4)
      const spear = a * 3 + abs(v * 0.85) < 0.83 && a * 3 + abs(v) > 0.33
      const blade = (a < 0.05 && v > 0.65 && v < 2.1) || a * 2.4 + abs(v - 1.94) < 0.29
      const rays = a + abs(v) * 2 < 0.55 || r < 0.15 || a * 1.8 + abs(v + 1.06) < 0.19
      const trim =
        abs(a - 0.87) < 0.026 ||
        abs(a - 0.77) < 0.009 ||
        abs(y - 0.055) < 0.008 ||
        abs(border - 0.19) < 0.047 ||
        abs(border - 0.38) < 0.018
      const gilt = ring || spear || blade || rays || trim
      const light = 1 - 0.19 * a - 0.08 * cos(11 * u + sin(10 * y)) - 0.2 * y
      const k = 4 * (j * w + i)
      pixels[k] = gilt ? 255 : 223 * light
      pixels[k + 1] = gilt ? 199 : 46 * light
      pixels[k + 2] = gilt ? 93 : 29 * light
      pixels[k + 3] = border > 0 ? 255 : 0
    }
  const map = new THREE.DataTexture(pixels, w, h)
  map.colorSpace = THREE.SRGBColorSpace
  map.generateMipmaps = true
  map.minFilter = THREE.LinearMipmapLinearFilter
  map.magFilter = THREE.LinearFilter
  map.needsUpdate = true
  return new THREE.MeshLambertMaterial({ map, side: THREE.DoubleSide, alphaTest: 0.45 })
}

function flag(scene, material, x, y, z, width, length, side) {
  const cloth = new THREE.PlaneGeometry(width, length, 10, 18)
  cloth.translate(0, -length / 2, 0)
  const mesh = new THREE.Mesh(cloth, material)
  mesh.position.set(x, y, z)
  mesh.receiveShadow = true
  mesh.castShadow = true
  scene.add(mesh)
  const { position, uv } = cloth.attributes
  const phase = x * 0.7 + z
  for (let i = 0; i < uv.count; i++) uv.setY(i, 1 - uv.getY(i))
  return (t) => {
    const breeze = t * 2.8 + phase
    for (let i = 0; i < position.count; i++) {
      const u = uv.getX(i) - 0.5,
        v = uv.getY(i)
      const lift = v * (0.14 + 0.11 * sin(breeze - 3 * v))
      position.setXYZ(
        i,
        u * width + length * lift * v * (side < 0 ? 0.18 : 1),
        -length * v + length * lift * 0.28 * v + v * 0.06 * sin(breeze + 5 * u),
        width * v * (0.21 * sin(breeze + 4 * u - 5 * v) + 0.084 * sin(13 * u - 8 * v + breeze) + 0.15) +
          (side < 0 ? length * lift * v : 0)
      )
    }
    position.needsUpdate = true
    cloth.computeVertexNormals()
  }
}

function haloTexture() {
  const size = 64,
    data = new Uint8Array(size * size * 4)
  for (let j = 0; j < size; j++)
    for (let i = 0; i < size; i++) {
      const r = Math.hypot((2 * i + 1) / size - 1, (2 * j + 1) / size - 1)
      data.set([255, 255, 255, 255 * Math.pow(Math.max(0, 1 - r), 2.5)], 4 * (j * size + i))
    }
  const map = new THREE.DataTexture(data, size, size)
  map.magFilter = THREE.LinearFilter
  map.needsUpdate = true
  return map
}

function seal(scene, halo, x, y, z, id) {
  const core = masonry()
  const white = 0xffffff
  core.jewel(0, 0, 0, 0.29, 0.67, 0.29, white)
  for (let i = 0; i < 4; i++) {
    const a = (i * PI) / 2
    core.jewel(0.53 * sin(a), 0, 0.53 * cos(a), 0.065, 0.19, 0.065, white)
    core.arc(0, 0, 0, 0.65, 0.69, 0.042, a + 0.28, a + 1.29, white, 1)
  }
  const gem = core.mesh(
    new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.DoubleSide, transparent: true })
  )
  // Emissive edge highlights stay visible as the jewel spins.
  const { position, color, normal } = gem.geometry.attributes
  for (let i = 0; i < position.count; i++) {
    const y = position.getY(i),
      r = Math.hypot(position.getX(i), position.getZ(i))
    const f = y > 0.36 ? 3.8 : r > 0.35 ? 2.1 : 0.87 + normal.getX(i) * 0.5 + normal.getY(i) * 0.65
    color.setXYZ(i, f, f, f)
  }
  gem.position.set(x, y, z)
  scene.add(gem)
  const aura = new THREE.Sprite(
    new THREE.SpriteMaterial({
      map: halo,
      transparent: true,
      blending: THREE.AdditiveBlending,
      depthWrite: false
    })
  )
  aura.scale.setScalar(3.5)
  gem.add(aura)
  // Raise the unlit seal out of the warden's silhouette until the duel ends.
  let lift = 0,
    last = 0
  return (time, lit, camera, duelSite) => {
    lift = THREE.MathUtils.damp(lift, duelSite === id ? 4.5 : 0, 5, Math.max(0, time - last))
    last = time
    gem.position.y = y + lift + 0.18 * sin(2 * time + id)
    // Walking under a seal can take the chase camera straight through it.
    const fade = THREE.MathUtils.smoothstep(camera.position.distanceTo(gem.position), 1.6, 3.6)
    gem.visible = fade > 0
    gem.material.opacity = aura.material.opacity = fade
    gem.material.depthWrite = fade === 1
    gem.rotation.y = time * 0.9 + id
    gem.material.color.set(lit ? 0x48ffdc : 0xffb924)
    aura.material.color.set(lit ? 0x2dfdab : 0xff8911)
  }
}

// Far-off sun gate needs a readable silhouette even through the valley haze.
function distant(material) {
  material.onBeforeCompile = (shader) => {
    shader.vertexShader = shader.vertexShader.replace(
      '#include <fog_vertex>',
      '#include <fog_vertex>\n#ifdef USE_FOG\nvFogDepth *= 0.76;\n#endif'
    )
  }
  return material
}

function beacon(scene, x, y, z) {
  const geo = new THREE.CylinderGeometry(1.1, 0.32, 39, 12, 1, true)
  const material = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    uniforms: { tint: { value: new THREE.Color(0xffc453) } },
    vertexShader: `
      varying vec2 v;
      void main(){
        v=uv;
        gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);
      }`,
    fragmentShader: `
      varying vec2 v;
      uniform vec3 tint;
      void main(){
        float centre=abs(cos(v.x*6.283185));
        float shaft=pow(centre,6.)*0.29+pow(centre,95.)*0.71;
        gl_FragColor=vec4(tint,shaft*(1.-smoothstep(.2,1.,v.y)));
        #include <colorspace_fragment>
      }`
  })
  const beam = new THREE.Mesh(geo, material)
  beam.position.set(x, y + 19.5, z)
  scene.add(beam)
  return (time, lit) => {
    material.uniforms.tint.value.set(lit ? 0x6ffffe : 0xffcd68)
    beam.scale.x = beam.scale.z = 1 + 0.06 * sin(2 * time)
  }
}

export function makeRuins(scene, { height, block, sites }) {
  let seed = 4196
  function random() {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0
    return seed / 4294967296
  }
  const stone = new THREE.MeshLambertMaterial({ vertexColors: true, map: limestone(random) })
  const carved = distant(stone.clone())
  const cloth = pennant(),
    farCloth = distant(cloth.clone()),
    halo = haloTexture()
  const flags = [],
    seals = []

  function build(x, z, far = false) {
    const batch = masonry()
    const { block: cut, jewel, arc } = batch
    // Scattered masonry hugs the terrain rather than forming an impassable floor.
    function debris(cx, cz, rad, n) {
      for (let i = 0; i < n; i++) {
        const a = tau * random(),
          r = rad * (0.41 + 0.59 * random())
        const px = cx + cos(a) * r,
          pz = cz + sin(a) * r
        const s = 0.22 + random() ** 2 * 0.63
        const h = s * 0.35 + 0.09
        cut(
          px,
          height(px, pz) - 0.09,
          pz,
          s,
          h,
          s * 0.7,
          [buff, lime, shade, moss][i % 4],
          a,
          0.52 + 0.5 * random(),
          0.4 * (random() - 0.5)
        )
      }
    }
    // Each shaft is built from separate tapered drums and bronze-bound collars.
    function pillar(dx, dz, w, h, broken = false) {
      const px = x + dx,
        pz = z + dz,
        y = height(px, pz)
      const slab = (dy, width, depth, tint, taper = 1, slope = 0) => {
        cut(px, y + dy, pz, w * width, depth, w * width, tint, 0, taper, slope)
      }
      block(px, pz, w * 0.73)
      slab(-1, 1.48, 1 + 0.27 * w, shade)
      slab(0.27 * w, 1.5, 0.19 * w, buff, 0.84)
      slab(0.46 * w, 1.24, 0.1 * w, slate)
      slab(0.56 * w, 1.27, 0.09 * w, brass)
      const top = h - (broken ? 0 : 0.68 * w)
      const n = Math.max(1, Math.round((top - 0.65 * w) / (1.2 * w)))
      const step = (top - 0.65 * w) / n
      let slope = 0
      for (let i = 0; i < n; i++) {
        const c = [buff, lime, lime, chalk][(i + Math.floor(random() * 2)) % 4]
        slope = broken && i === n - 1 ? (random() > 0.5 ? 1 : -1) * (0.22 + random() * 0.42) : 0
        const low = 0.65 * w + i * step
        slab(low, 1.045 - (0.09 * i) / n, step, c, 1 - 0.13 / n, slope)
        if (i > 0) slab(low - 0.022 * w, 1.047 - (0.09 * i) / n, 0.029 * w, shade)
        if (!broken)
          for (const sign of [-1, 1]) {
            const dz = sign * w * (0.498 - (0.046 * i) / n)
            for (const side of [-1, 1]) {
              cut(px + side * 0.29 * w, y + low, pz + dz, 0.055 * w, step, 0.063 * w, shade)
              cut(px + side * 0.265 * w, y + low, pz + dz, 0.034 * w, step, 0.073 * w, chalk)
            }
          }
      }
      if (broken) {
        slab(h, 0.9, w * 0.052, moss, 0.89, slope)
      } else {
        slab(top, 1.07, 0.1 * w, brass)
        slab(top + 0.1 * w, 1.02, 0.24 * w, slate, 1.26)
        slab(top + 0.34 * w, 1.34, 0.09 * w, gold)
        slab(top + 0.43 * w, 1.39, 0.25 * w, lime)
        for (const side of [-1, 1]) {
          const f = pz + side * 0.507 * w
          const cy = y + top - 0.5 * w
          jewel(px, cy, f, 0.27 * w, 0.6 * w, 0.12 * w, slate)
          jewel(px, cy, f + side * 0.06 * w, 0.17 * w, 0.4 * w, 0.16 * w, gold)
          jewel(px, cy, f + side * 0.14 * w, 0.11 * w, 0.28 * w, 0.12 * w, jade)
          const d = pz + side * 0.515 * w
          jewel(px, y + 1.09 * w, d, 0.11 * w, 0.44 * w, 0.09 * w, brass)
          if (cy - y > 2.25 * w) {
            cut(px, y + 1.05 * w, pz + side * 0.49 * w, 0.035 * w, cy - y - 1.38 * w, 0.075 * w, brass)
          }
        }
      }
      debris(px, pz, 1.95 * w, far ? 9 : 14)
      return y + h
    }

    function banner(dx, dz, top, side, size = 1) {
      const px = x + dx,
        pz = z + dz
      const cx = px + side * 1.57 * size,
        d = 2.55 * size
      cut(px + (side * d) / 2, top - 0.05, pz, d, 0.085, 0.095, slate)
      cut(px + (side * d) / 2, top + 0.035, pz, d, 0.05, 0.09, gold)
      jewel(px + side * d, top, pz, 0.23 * size, 0.14 * size, 0.14 * size, brass)
      flags.push(flag(scene, far ? farCloth : cloth, cx, top, pz, 1.42 * size, 3.4 * size, side))
    }

    function fallen(dx, dz, theta, len, w) {
      const dirX = cos(theta),
        dirZ = -sin(theta)
      for (let i = 0; i < len; i++) {
        const px = x + dx + i * w * dirX,
          pz = z + dz + i * w * dirZ
        const y = height(px, pz)
        cut(px, y - 0.25, pz, w * 0.98, w * 0.92, w, buff, theta, 0.96, 0.15)
        cut(px, y + w * 0.92 - 0.25, pz, w * 0.85, w * 0.06, w * 0.84, moss, theta, 0.77, 0.15)
        if (w > 0.75) block(px, pz, 0.49 * w, w)
      }
    }

    function arch(dx, dz, r, h, missing = false) {
      const ax = x + dx,
        az = z + dz
      const y = Math.max(height(ax - r, az), height(ax + r, az)) + h
      for (const s of [-1, 1]) {
        const length = y - height(ax + s * r, az)
        pillar(dx + s * r, dz, 1.24, length)
      }
      const n = 15
      for (let i = 0; i < n; i++) {
        if (missing && i >= 5 && i <= 9) continue
        const a = PI * (i / n - 0.5),
          b = a + PI / n - 0.009
        const key = i === 7
        arc(
          ax,
          y,
          az,
          r - (key ? 0.76 : 0.51),
          r + (key ? 0.96 : 0.58),
          key ? 1.53 : 1.15,
          a,
          b,
          key ? slate : i % 3 ? lime : buff
        )
        arc(ax, y, az, r - 0.38, r - 0.27, 1.21, a, b, brass)
        if (i % 4 === 0) arc(ax, y, az, r + 0.5, r + 0.66, 1.24, a, b, moss)
      }
      if (!missing) jewel(ax, y + r, az + 0.75, 0.21, 0.59, 0.12, gold)
    }

    function sundial() {
      const az = z - 9.7,
        cy = height(x, az) + 10.9
      const n = 36,
        step = tau / n
      for (let i = 0; i < n; i++) {
        const a = (i - 0.5) * step,
          b = a + step - 0.008,
          t = step * i
        if (i !== 6 && i !== 7 && i !== 31) {
          arc(x, cy, az, 8, 9.48, 1.92, a, b, i % 3 ? lime : buff)
          arc(x, cy, az, 8.19, 8.85, 2.01, a, b, slate)
          arc(x, cy, az, 8.24, 8.39, 2.08, a, b, gold)
          if (i % 3 === 0) {
            arc(x, cy, az, 7.32, 9.9, 2.36, t - 0.058, t + 0.058, patina)
            arc(x, cy, az, 7.35, 9.89, 2.42, t - 0.033, t + 0.033, brass)
            jewel(x + 8.5 * sin(t), cy + 8.5 * cos(t), az + 1.29, 0.42, 0.76, 0.31, jade)
          }
        }
        arc(x, cy, az, 7.08, 7.26, 0.43, a, b, gold)
        const extent = i % 3 === 0 ? 6.32 : 6.82
        arc(x, cy, az, extent, 7.18, 0.32, t - 0.012, t + 0.012, brass, 1)
        if (i % 9 !== 5 && i % 9 !== 6 && i !== 30 && i !== 31) {
          arc(x, cy, az, 10.02, 10.36, 0.85, a, b, i % 3 ? brass : slate)
          arc(x, cy, az, 9.3, i % 3 === 0 ? 11.41 : 10.51, 0.61, t - 0.02, t + 0.02, buff, 1)
        }
      }
      jewel(x, cy + 9.2, az, 1.06, 3.16, 1.38, slate)
      jewel(x, cy + 9.2, az + 0.94, 0.59, 2.1, 0.79, gold)
      jewel(x, cy + 9.2, az + 1.46, 0.35, 1.24, 0.45, jade)
      for (let i = -3; i <= 3; i++) block(x + 1.75 * i, az, 1.09)
      for (const side of [-1, 1]) {
        const a = pillar(8.8 * side, -8, 2.34, 10.2)
        jewel(x + 8.8 * side, a + 1.15, z - 8, 0.84, 2.31, 0.86, patina)
        banner(8.8 * side, -8, a - 0.81, -side, 2.04)
        pillar(12.6 * side, -9.7, 1.97, side < 0 ? 6.7 : 5.1, true)
        pillar(8.3 * side, 2.6, 1.4, side < 0 ? 4.5 : 7.9, side < 0)
        fallen(9.4 * side, 0.8, 1.58, 4, 1.12)
      }
    }
    function finish() {
      const model = batch.mesh(far ? carved : stone)
      model.receiveShadow = true
      model.castShadow = true
      scene.add(model)
    }
    function finial(dx, dz, y, w) {
      cut(x + dx, y, z + dz, w, 0.26 * w, w, brass, 0, 0.74)
      cut(x + dx, y + 0.26 * w, z + dz, w * 0.74, 1.8 * w, w * 0.74, slate, 0, 0.08)
      jewel(x + dx, y + 0.93 * w, z + dz, 0.32 * w, 0.93 * w, 0.32 * w, patina)
      jewel(x + dx, y + 1.19 * w, z + dz, 0.13 * w, 0.88 * w, 0.28 * w, gold)
    }
    return { pillar, banner, fallen, arch, sundial, finial, finish }
  }

  const entry = build(0, 0)
  let cap = entry.pillar(-6, 24, 1.31, 5.22)
  entry.banner(-6, 24, cap - 0.44, 1, 1.02)
  entry.pillar(-8.08, 23.5, 1.43, 2.49, true)
  entry.fallen(-8.4, 25, 0.07, 3, 0.89)
  cap = entry.pillar(7, 23, 1.43, 6.19)
  entry.banner(7, 23, cap - 0.47, -1, 1.17)
  entry.pillar(5.29, 23.56, 1.14, 1.62, true)
  entry.fallen(7.44, 24.2, -0.99, 3, 1.06)
  entry.finish()

  let ray
  sites.forEach(({ x, z }, i) => {
    const site = build(x, z, i === 3)
    if (i === 0) {
      site.arch(0, -8.2, 3.78, 4.4)
      site.pillar(-7.8, -4.7, 1.25, 3.3, true)
      site.pillar(7.6, 1.0, 1.39, 4.2, true)
      const top = site.pillar(-7.2, 3.6, 1.38, 5.3)
      site.banner(-7.2, 3.6, top - 0.52, 1)
      site.fallen(7.5, -6.3, -1.25, 4, 1.12)
    } else if (i === 1) {
      site.arch(0, -8.4, 4.22, 5.64, true)
      const top = site.pillar(7.8, -2.3, 1.66, 6.7)
      site.banner(7.8, -2.3, top - 0.62, -1, 1.23)
      site.pillar(7.2, 4.1, 1.18, 2.4, true)
      site.fallen(5.4, 5.8, -0.16, 5, 1.12)
      site.pillar(-7.87, -4.1, 1.64, 4.2, true)
    } else if (i === 2) {
      for (const s of [-1, 1]) {
        const top = site.pillar(s * 7.1, -5.5, 1.59, s < 0 ? 6.8 : 6.27)
        site.finial(s * 7.1, -5.5, top, 1.59)
        site.fallen(s * 8.2, -4.3, -1.48, 4, 1.05)
        site.pillar(s * 7.61, 4.05, 1.38, s < 0 ? 3.7 : 4.7, true)
      }
    } else {
      site.sundial()
      ray = beacon(scene, x, height(x, z - 9.7), z - 9.7)
    }
    seals.push(seal(scene, halo, x, height(x, z) + 3.1, z, i))
    site.finish()
  })
  return (time, active = [], camera, duelSite) => {
    for (const wave of flags) wave(time)
    seals.forEach((update, i) => update(time, active[i], camera, duelSite))
    ray?.(time, active[3])
  }
}
