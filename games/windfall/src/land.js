import { makePath } from './path.js'
import * as T from 'three'
import { makeGrove } from './grove.js'
import { makeRuins } from './ruins.js'

const { sin, cos, min, max, sqrt, hypot, PI, abs } = Math,
  tau = PI * 2
const clamp = (x) => min(1, max(0, x))
const C = (hex) => new T.Color(hex)
export const sites = [
  { x: -31, z: 6, name: '霜叶庭' },
  { x: 32, z: 4, name: '苍苔回廊' },
  { x: 0, z: 0, name: '逐风台' },
  { x: 0, z: -40, name: '日轮圣殿' }
]
export const radius = 66
const routes = [
  [0, 50, 0, 24],
  [0, 24, 0, 0],
  [-31, 6, 0, 24],
  [32, 4, 0, 24],
  [-31, 6, 0, 0],
  [32, 4, 0, 0],
  [0, 0, 0, -40],
  [-31, 6, 0, -40],
  [32, 4, 0, -40]
].map(([x, z, a, b]) => ({ x, z, u: a - x, v: b - z, k: 1 / ((a - x) ** 2 + (b - z) ** 2) }))
export function path(x, z) {
  let nearest = 50000
  for (const r of routes) {
    const dx = x - r.x,
      dz = z - r.z,
      t = clamp((dx * r.u + dz * r.v) * r.k)
    nearest = min(nearest, (dx - t * r.u) ** 2 + (dz - t * r.v) ** 2)
  }
  return sqrt(nearest)
}
export function height(x, z) {
  const h =
    0.6 * sin(x * 0.133 + z * 0.052) * cos(z * 0.165) +
    0.27 * sin(x * 0.235 - z * 0.13) +
    0.85 * sin(z * 0.086 - 1.55) +
    0.05 * cos(x * 0.51 + z * 0.28)
  const near = clamp((path(x, z) - 2) / 11)
  return (
    h +
    near * (1.38 + 1.16 * sin(x * 0.2 + z * 0.17)) +
    2.6 * clamp((-z - 22) / 18) +
    1.3 * clamp((z - 14) / 13) -
    max(0, hypot(x, z) - 68) ** 1.45 * 0.49
  )
}
export const blocks = []
function block(x, z, r, h = Infinity) {
  blocks.push({ x, z, r, h })
}
let seed = 121
function rand() {
  seed = (1664525 * seed + 1013904223) >>> 0
  return seed / 4294967296
}
function noise(x, z) {
  return (
    sin(0.67 * x + 0.49 * z) * 0.24 +
    cos(x * 0.24 - z * 0.21) * 0.42 +
    sin(0.93 * z - 0.4 * x) * 0.17 +
    sin(x * 2.12 + z * 2.45) * 0.08
  )
}
function sky(scene, clock) {
  const dome = new T.Mesh(
    new T.SphereGeometry(260, 40, 22),
    new T.ShaderMaterial({
      side: T.BackSide,
      depthWrite: false,
      uniforms: { clock },
      vertexShader: `
    varying vec3 dir;
    void main(){dir=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
      fragmentShader: `
    varying vec3 dir;
    uniform float clock;
    float hash(vec2 p){vec3 q=fract(p.xyx*vec3(.1031,.11369,.13787));q+=dot(q,q.yzx+19.19);return fract((q.x+q.y)*q.z);}
    float noise(vec2 p){vec2 i=floor(p),u=fract(p);u=u*u*(3.-2.*u);
      return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),u.x),u.y);}
    float fbm(vec2 p){float s=0.,w=.51;for(int i=0;i<5;++i){s+=noise(p)*w;p=mat2(1.8,.95,-.95,1.8)*p;w*=.52;}return s;}
    void main(){
      vec3 d=normalize(dir);
      float h=clamp(d.y,0.,1.);
      vec3 sky=mix(vec3(1.,.86,.58),vec3(.10,.54,.95),smoothstep(-.08,.24,h));
      sky=mix(sky,vec3(.018,.18,.6),smoothstep(.1,.77,h));
      vec2 uv=d.xz*2.4/(h+.09)+vec2(clock*.018,0.);
      float n=fbm(uv);
      vec3 cloud=mix(vec3(.68,.8,.96),vec3(1.,1.,.94),smoothstep(.46,.62,n));
      sky=mix(sky,cloud,smoothstep(.49,.59,n)*smoothstep(.0,.115,h));
      float sun=max(0.,dot(d,normalize(vec3(-.71,.48,-1.))));
      sky+=vec3(1.,.68,.37)*(.59*pow(sun,15.)+.7*pow(sun,120.)+2.*pow(sun,1000.));
      gl_FragColor=vec4(sky,1.);
      #include <colorspace_fragment>
    }`
    })
  )
  dome.renderOrder = 10
  scene.add(dome)
  // Faceted mountain ridges, with a low pass to frame the northern sanctuary.
  for (let layer = 0; layer < 3; layer++) {
    const v = [],
      col = [],
      base = layer * 38 + 96
    const N = 203,
      rows = 9
    const peak = Array.from({ length: N }, (_, i) => {
      const a = (tau * i) / N
      return (
        (13 + layer * 10 + (sin(7 * a) + sin(16 * a + layer)) * (5 + layer) + rand() * 7) *
        (1 - 0.6 * max(0, cos(a)) ** 38)
      )
    })
    const rowsData = Array.from({ length: rows }, (_, j) =>
      peak.map((y, i) => {
        const t = j / (rows - 1),
          r = base - (1 - t) * 25 + rand() * 6,
          a = (tau * (i + rand() * 0.68)) / N
        return new T.Vector3(sin(a) * r, (y + 15) * t - 15 + rand() * 2, -cos(a) * r)
      })
    )
    function tri(a, b, c) {
      const s = new T.Triangle(a, b, c).getNormal(new T.Vector3())
      const y = (a.y + b.y + c.y) / 3
      const color = C(['#547f88', '#7097b5', '#8daece'][layer])
        .lerp(C('#e9f6f9'), clamp((y - 30 - rand() * 5) * 0.33))
        .multiplyScalar(0.88 + (-s.x * 0.32 + s.y * 0.21))
        .lerp(C('#fff2d9'), clamp((23 - y) * 0.024) + 0.12)
      v.push(...a, ...b, ...c)
      for (let k = 0; k < 3; k++) col.push(...color)
    }
    for (let j = 1; j < rows; j++)
      for (let i = 0; i < N; i++) {
        const k = (i + 1) % N,
          a = rowsData[j - 1],
          b = rowsData[j]
        tri(a[i], a[k], b[k])
        tri(b[k], b[i], a[i])
      }
    const g = new T.BufferGeometry()
    g.setAttribute('position', new T.Float32BufferAttribute(v, 3))
    g.setAttribute('color', new T.Float32BufferAttribute(col, 3))
    const ridge = new T.Mesh(
      g,
      new T.MeshBasicMaterial({ vertexColors: true, side: T.DoubleSide, fog: false })
    )
    scene.add(ridge)
  }
  return (camera) => dome.position.copy(camera.position)
}

function turf(scene) {
  const g = new T.PlaneGeometry(152, 152, 282, 282).rotateX(-PI / 2)
  const pos = g.attributes.position,
    col = []
  for (let i = 0; i < pos.count; i++) {
    const x = pos.getX(i) + rand() * 0.31,
      z = pos.getZ(i) + rand() * 0.31,
      d = path(x, z),
      n = noise(x, z)
    pos.setXYZ(i, x, height(x, z), z)
    const tint = C('#749042')
      .lerp(C('#bfbb4e'), clamp(0.45 + n))
      .lerp(C('#507f56'), clamp(0.26 * sin(x * 0.21 + z * 0.1) - n * 0.38))
    const c = tint
      .lerp(C('#e2be82'), clamp(1.9 - d + n * 0.3 + rand() * 0.4))
      .multiplyScalar(0.91 + rand() * 0.15 + n * 0.13)
    col.push(...c)
  }
  g.setAttribute('color', new T.Float32BufferAttribute(col, 3))
  g.computeVertexNormals()
  const mesh = new T.Mesh(g, new T.MeshLambertMaterial({ vertexColors: true }))
  mesh.receiveShadow = true
  scene.add(mesh)
  // Pebbles and larger outcrops give the paths edges and parallax.
  const stones = [],
    m = new T.Object3D()
  for (let i = 0; i < 4200; i++) {
    const x = 144 * (rand() - 0.5),
      z = 144 * (rand() - 0.5),
      d = path(x, z)
    if (hypot(x, z) > 69) continue
    const big = i < 220 && d > 6
    const r = big ? 0.46 + rand() * 1.2 : d > 1 ? rand() * 0.28 + 0.05 : 0.035 + rand() * 0.11
    m.position.set(x, height(x, z) - 0.06 * r, z)
    m.rotation.set(rand() * 0.45, rand() * tau, rand() * 0.52)
    m.scale.set(r, r * (big ? 0.6 + rand() * 0.65 : 0.16 + rand() * 0.45), r * (0.54 + rand() * 0.73))
    m.updateMatrix()
    stones.push([
      m.matrix.clone(),
      C(big ? '#80988a' : d < 2 ? '#f4deb6' : '#b3aa8b').multiplyScalar(0.62 + rand() * 0.54)
    ])
    if (big) block(x, z, r * 0.9, m.scale.y)
  }
  const rock = new T.InstancedMesh(
    new T.DodecahedronGeometry(0.98),
    new T.MeshStandardMaterial({ flatShading: true }),
    stones.length
  )
  stones.forEach(([m, c], i) => {
    rock.setMatrixAt(i, m)
    rock.setColorAt(i, c)
  })
  rock.castShadow = rock.receiveShadow = true
  scene.add(rock)
}

function meadow(scene, clock) {
  // Each tuft is an instance of a fan of curved blades. Partition into patches for culling.
  const verts = [],
    colors = [],
    bend = []
  for (let i = 0; i < 8; i++) {
    const a = i * 2.39,
      r = rand() * 0.22,
      dx = sin(a),
      dz = cos(a),
      x = dx * r,
      z = dz * r,
      h = 0.17 + rand() * 0.25,
      w = 0.012 + rand() * 0.021
    const blade = [
      [x - dz * w, -0.06, z + dx * w],
      [x + dz * w, -0.06, z - dx * w],
      [x + 0.044 * dx - 0.75 * w * dz, h * 0.56, z + 0.044 * dz + 0.75 * w * dx],
      [x + 0.044 * dx + 0.75 * w * dz, h * 0.56, z + 0.044 * dz - 0.75 * w * dx],
      [x + 0.145 * dx, h, z + 0.145 * dz]
    ]
    for (let b of [0, 1, 2, 2, 1, 3, 2, 3, 4]) {
      verts.push(...blade[b])
      bend.push([0, 0, 0.32, 0.32, 1][b])
      colors.push(...C(['#687645', '#687645', '#d2d777', '#d2d777', '#ffffbd'][b]))
    }
  }
  const g = new T.BufferGeometry()
  g.setAttribute('position', new T.Float32BufferAttribute(verts, 3))
  g.setAttribute('color', new T.Float32BufferAttribute(colors, 3))
  g.setAttribute('bend', new T.Float32BufferAttribute(bend, 1))
  g.setAttribute(
    'normal',
    new T.Float32BufferAttribute(
      verts.map((_, i) => (i % 3 === 1 ? 1 : 0)),
      3
    )
  )
  const mat = new T.MeshLambertMaterial({ vertexColors: true, side: T.DoubleSide })
  mat.onBeforeCompile = (s) => {
    s.uniforms.clock = clock
    s.vertexShader =
      'uniform float clock; attribute float bend;\n' +
      s.vertexShader.replace(
        '#include <begin_vertex>',
        `
        #include <begin_vertex>
        vec3 p=instanceMatrix[3].xyz;
        float wind=sin(p.x*.75+p.z*.45-clock*2.2)+sin(p.z*1.1+p.x*.26-clock*1.44)*.42;
        transformed.x+=bend*(.091+.09*wind);
        transformed.z+=bend*(.03+.05*wind);
        transformed.y*=1.-smoothstep(24.,37.,distance(p,cameraPosition));
        vColor.rgb*=1.+.22*wind*bend;
      `
      )
    s.fragmentShader = s.fragmentShader.replace(
      '#include <normal_fragment_begin>',
      '#include <normal_fragment_begin>\nnormal=normalize(viewMatrix[1].xyz);'
    )
  }
  const o = new T.Object3D(),
    patches = []
  for (let cx = -65; cx <= 65; cx += 13)
    for (let cz = -65; cz <= 65; cz += 13) {
      if (hypot(cx, cz) > 77) continue
      const grass = new T.InstancedMesh(g, mat, 840)
      let k = 0
      for (let i = 0; i < 840; i++) {
        const x = cx + 13 * (rand() - 0.5),
          z = cz + 13 * (rand() - 0.5)
        const d = path(x, z),
          n = noise(x, z)
        if (d < 0.9 + rand() * 0.84 + n * 0.22 || hypot(x, z) > 69) continue
        const h = (0.5 + rand() * 0.96 + n * 0.46) * clamp(d * 0.52)
        o.position.set(x, height(x, z) - 0.014, z)
        o.scale.set(1.08, h, 1.08)
        o.updateMatrix()
        grass.setMatrixAt(k, o.matrix)
        grass.setColorAt(
          k++,
          C('#76ad52')
            .lerp(C('#ffe274'), clamp(0.34 + n + 0.17 * sin(z) + rand() * 0.29))
            .multiplyScalar(0.92 + rand() * 0.49)
        )
      }
      grass.count = k
      grass.receiveShadow = true
      scene.add(grass)
      patches.push({ cx, cz, grass })
    }
  const blooms = new T.InstancedMesh(
    new T.IcosahedronGeometry(0.85),
    new T.MeshLambertMaterial({ emissive: 0x342015 }),
    20000
  )
  const flowers = ['#fff7da', '#fff4c5', '#ffd135', '#ff862a', '#bc93ff', '#fffbfc']
  let k = 0
  for (let i = 0; i < 750; i++) {
    const x = rand() * 130 - 65,
      z = rand() * 130 - 65
    const color = C(flowers[Math.floor(rand() * flowers.length)]).multiplyScalar(1.6)
    for (let j = 0; j < 24; j++) {
      const xx = x + rand() * 3,
        zz = z + rand() * 3
      if (path(xx, zz) < 1.26 || hypot(xx, zz) > 66) continue
      const w = 0.028 + rand() * 0.053
      o.scale.set(w, w * 0.72, w)
      o.position.set(xx, height(xx, zz) + 0.24 + 0.19 * rand(), zz)
      o.updateMatrix()
      blooms.setMatrixAt(k, o.matrix)
      blooms.setColorAt(k++, color)
    }
  }
  blooms.count = k
  scene.add(blooms)
  return (p) => {
    for (const { cx, cz, grass } of patches) grass.visible = (p.x - cx) ** 2 + (p.z - cz) ** 2 < 45 ** 2
  }
}
function leaves(scene) {
  const n = 212,
    m = new T.Object3D()
  const leaves = new T.InstancedMesh(new T.OctahedronGeometry(1), new T.MeshBasicMaterial(), n)
  const seeds = Array.from({ length: n }, (_, i) => {
    leaves.setColorAt(i, C(['#fff0a3', '#f48c20', '#e94112', '#fffbd9'][i % 4]))
    return [rand() * 39, rand() * 12, rand() * 39, 0.017 + 0.05 * rand()]
  })
  scene.add(leaves)
  leaves.frustumCulled = false
  const wrap = (x, k) => x - 39 * Math.round((x - k) / 39)
  return (t, p) => {
    seeds.forEach(([a, b, c, r], i) => {
      const x = wrap(a + t * 1.34, p.x),
        z = wrap(c + 0.4 * t, p.z)
      const y = (b + ((t * -0.49) % 12) + 12) % 12
      m.position.set(x, y + height(x, z) + 0.23 * sin(i + 2 * t), z)
      m.rotation.set(t * 2 + b, t + a, t + c)
      m.scale.set(r, r * 0.21, r * 1.7)
      m.updateMatrix()
      leaves.setMatrixAt(i, m.matrix)
    })
    leaves.instanceMatrix.needsUpdate = true
  }
}
export function makeLand(scene) {
  const clock = { value: 0 },
    options = { height, path, sites, block }
  const view = sky(scene, clock)
  turf(scene)
  makePath(scene, options)
  const grass = meadow(scene, clock),
    wind = leaves(scene)
  const trees = makeGrove(scene, options),
    ruins = makeRuins(scene, options)
  return (t, camera, active, duelSite) => {
    clock.value = t
    view(camera)
    grass(camera.position)
    wind(t, camera.position)
    trees(t)
    ruins(t, active, camera, duelSite)
  }
}
