import * as T from 'three'
import { height } from './land.js'

const { sin, cos, PI, hypot, min, max, ceil } = Math
const tau = 2 * PI
const up = new T.Vector3(0, 1, 0)
const ice = new T.OctahedronGeometry(1)
const stone = new T.IcosahedronGeometry(1, 1)
// Pull each triangular rock face slightly apart to expose the molten core.
const crust = stone.clone()
const vertices = crust.attributes.position
const center = new T.Vector3(),
  vertex = new T.Vector3()
for (let i = 0; i < vertices.count; i += 3) {
  center.set(0, 0, 0)
  for (let k = i; k < i + 3; k++) center.add(vertex.fromBufferAttribute(vertices, k))
  center.divideScalar(3)
  for (let k = i; k < i + 3; k++) {
    vertex.fromBufferAttribute(vertices, k).lerp(center, 0.14)
    vertices.setXYZ(k, vertex.x, vertex.y, vertex.z)
  }
}
const tube = new T.CylinderGeometry(1, 1, 1, 10, 1, true)
const halo = new T.TorusGeometry(1, 0.05, 6, 40)
const shared = new Set([ice, stone, tube, halo, crust])

// Shared soft falloff for both poisonous haze and emissive cores.
const mist = document.createElement('canvas')
mist.width = mist.height = 96
const ctx = mist.getContext('2d')
const gradient = ctx.createRadialGradient(48, 48, 0, 48, 48, 48)
for (const [r, opacity] of [
  [0, 1],
  [0.2, 0.76],
  [0.58, 0.23],
  [1, 0]
])
  gradient.addColorStop(r, 'rgba(255,255,255,' + opacity + ')')
ctx.fillStyle = gradient
ctx.fillRect(0, 0, 96, 96)
const mistMap = new T.CanvasTexture(mist)

function sprite(parent, color, size, haze = false) {
  const material = new T.SpriteMaterial({
    map: mistMap,
    color,
    transparent: true,
    depthWrite: false,
    blending: haze ? T.NormalBlending : T.AdditiveBlending
  })
  const s = new T.Sprite(material)
  s.scale.setScalar(size)
  parent.add(s)
  return s
}

function mesh(parent, geometry, color, opacity = 1) {
  const m = new T.Mesh(
    geometry,
    new T.MeshBasicMaterial({
      color,
      opacity,
      transparent: opacity < 1,
      depthWrite: opacity === 1
    })
  )
  parent.add(m)
  return m
}

// One draw call for all crystals, drifting spores or flying embers.
function shards(parent, count, color) {
  const particles = new T.InstancedMesh(ice, new T.MeshBasicMaterial(), count)
  const item = new T.Object3D()
  const tint = new T.Color(color)
  particles.frustumCulled = false
  particles.instanceMatrix.setUsage(T.DynamicDrawUsage)
  for (let i = 0; i < count; i++)
    particles.setColorAt(i, tint.clone().lerp(new T.Color(0xffffff), [0, 0.24, 0.05, 0.7][i % 4]))
  parent.add(particles)
  return (fn) => {
    for (let i = 0; i < count; i++) {
      fn(item, i)
      item.updateMatrix()
      particles.setMatrixAt(i, item.matrix)
    }
    particles.instanceMatrix.needsUpdate = true
  }
}

// The shader uses world units so telegraphs and hit tests share a boundary.
// For an arrow lane the local +Y axis points from the attacker to the target.
const vertexShader = `
  varying vec2 at;
  uniform vec2 span;
  void main() {
    at = (uv - .5) * span;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.);
  }`
const fragmentShader = `
  varying vec2 at;
  uniform vec2 span;
  uniform float u, radius;
  uniform int kind;
  uniform vec3 tint;
  float band(float d, float width) {
    float aa = clamp(fwidth(d) * .52, .005, .06);
    return 1. - smoothstep(width-aa, width+aa, abs(d));
  }
  void main() {
    float r = length(at);
    float edge = radius-r;
    float a = atan(at.y, at.x + .00001);
    float alpha, hot;
    if (kind == 1) {
      float y = at.y + .5 * span.y;
      float side = abs(at.x) / span.x;
      float frame = min(.5 * span.x - abs(at.x), .5 * span.y - abs(at.y));
      float trace = y - u * span.y;
      float arrow = band(fract((y + abs(at.x)*.75)*.63 - u*1.7)-.5, .062);
      arrow *= (1.-smoothstep(.28,.36,side)) * smoothstep(.08,.24,frame);
      hot = .85*arrow + .6*band(frame-.06,.016) + .45*band(trace,.075);
      alpha = .23 + .15*u + .6*band(frame,.105) + .14*step(trace,0.) + hot;
    } else if (kind == 2) {
      float d = r-radius*u;
      hot = band(d,.089) + .38 * band(d-.31,.024);
      alpha = (1.-smoothstep(.04,.45,abs(d))) * .92 + hot;
    } else if (kind == 3) {
      float swirl = sin(a*5. - u*9. + r*6.) * sin(a*3. + u*5. - r*5.);
      hot = .7 * band(edge-.08, .039) + .15 * band(edge-.29, .018);
      alpha = (.31 + hot + swirl*.15 + .46*band(edge, .135)) * smoothstep(0.,.04,edge);
      alpha *= 1.-smoothstep(.89,1.,u);
    } else {
      float progress = radius*u - r;
      float ticks = smoothstep(.59,.73,cos(a*20.-u*4.)) * band(edge-.17,.048);
      hot = .62*band(progress,.035) + .42*band(edge-.055,.016) + ticks*.63;
      alpha = .21 + .17*u + .15*step(0.,progress) + .5*band(edge,.095) + hot;
      alpha *= smoothstep(0.,.035,edge);
    }
    if (alpha < .005) discard;
    gl_FragColor = vec4(mix(tint, vec3(1.), clamp(hot,0.,1.)), min(alpha,1.));
    #include <colorspace_fragment>
  }`

function ground(parent, a, radius, color, kind = 0, b) {
  const dx = b ? b.x - a.x : 0,
    dz = b ? b.z - a.z : 0
  const length = hypot(dx, dz)
  const sx = length ? dx / length : 0,
    sz = length ? dz / length : 1
  const width = 2 * radius + (kind === 2 ? 0.9 : 0)
  const depth = b ? max(0.01, length) : width
  const geo = new T.PlaneGeometry(1, 1, ceil(width * 2), ceil(depth * 2))
  const { position, uv } = geo.attributes
  for (let i = 0; i < position.count; i++) {
    const lateral = (uv.getX(i) - 0.5) * width
    const along = (uv.getY(i) - (b ? 0 : 0.5)) * depth
    const x = a.x + lateral * sz + along * sx,
      z = a.z - lateral * sx + along * sz
    position.setXYZ(i, x, height(x, z) + 0.12, z)
  }
  const uniforms = {
    kind: { value: kind },
    tint: { value: new T.Color(color) },
    radius: { value: radius },
    u: { value: 0 },
    span: { value: new T.Vector2(width, depth) }
  }
  const material = new T.ShaderMaterial({
    uniforms,
    vertexShader,
    fragmentShader,
    side: T.DoubleSide,
    transparent: true,
    depthWrite: false
  })
  material.forceSinglePass = true
  parent.add(new T.Mesh(geo, material))
  return (u) => (uniforms.u.value = u)
}

export function huntEffects(scene) {
  function effect(build) {
    const root = new T.Group()
    const update = build(root)
    update(0)
    scene.add(root)
    return {
      update,
      remove() {
        root.removeFromParent()
        root.traverse((o) => {
          if (o.isInstancedMesh) o.dispose()
          if (o.isMesh && !shared.has(o.geometry)) o.geometry.dispose()
          o.material?.dispose()
        })
        root.clear()
      }
    }
  }
  const lane = (a, b, width, color) => effect((root) => ground(root, a, width / 2, color, 1, b))
  const circle = (a, r, color) => effect((root) => ground(root, a, r, color))

  function wave({ x, z }, r, color) {
    return effect((root) => {
      const floor = ground(root, { x, z }, r, color, 2)
      const n = ceil(11 * r)
      const crystals = shards(root, n, color)
      return (u) => {
        floor(u)
        crystals((o, i) => {
          const angle = (tau * i) / n,
            distance = r * u
          const px = x + sin(angle) * distance,
            pz = z + cos(angle) * distance
          const h = min(1, distance) * (0.28 + 0.1 * sin(i * 74.2 + u * 8))
          o.position.set(px, height(px, pz) + 0.19, pz)
          o.rotation.set(0.54, angle, 0.18 * sin(i * 16), 'YXZ')
          o.scale.set(0.32 * h, h, 0.46 * h)
        })
      }
    })
  }

  function cloud({ x, z }, r, color) {
    return effect((root) => {
      const floor = ground(root, { x, z }, r, color, 3)
      const puffs = Array.from({ length: 8 }, () => sprite(root, color, 1.3 * r, true))
      const spores = shards(root, 32, color)
      return (u) => {
        floor(u)
        const fade = min(1, (1 - u) * 8)
        puffs.forEach((s, i) => {
          const a = i * 2.4 + u * 2.7,
            d = r * (0.19 + 0.073 * i)
          const px = x + sin(a) * d,
            pz = z + cos(a) * d
          s.position.set(px, height(px, pz) + 0.38 + 0.18 * sin(9 * u + i), pz)
          s.material.opacity = 0.36 * fade
        })
        spores((o, i) => {
          const a = 2.4 * i + u * 1.3,
            d = r * (0.18 + 0.8 * ((i * 0.719) % 1))
          const px = x + sin(a) * d,
            pz = z + cos(a) * d
          const t = (i * 0.32 + u * 2) % 1
          o.position.set(px, height(px, pz) + 0.17 + 1.23 * t, pz)
          o.rotation.y = i + u * 6
          o.scale.setScalar(0.087 * sin(PI * t) * fade)
        })
      }
    })
  }

  function meteor({ x, z }, r, color) {
    return effect((root) => {
      const floor = ground(root, { x, z }, r, color)
      const ball = new T.Group()
      root.add(ball)
      mesh(ball, stone, color).scale.setScalar(0.95)
      const shell = new T.Mesh(
        crust,
        new T.MeshStandardMaterial({ color: 0x451720, emissive: 0x601108, flatShading: true })
      )
      ball.add(shell)
      sprite(ball, color, 7.2)
      const fire = shards(ball, 19, color)
      const size = min(0.62, r * 0.31)
      return (u) => {
        floor(u)
        const y = 8 * (1 - u * u)
        ball.position.set(x + 0.23 * y, height(x, z) + y, z)
        ball.scale.setScalar(size)
        shell.rotation.set(4 * u, 3 * u, 0)
        fire((o, i) => {
          const f = (i * 0.718 + 3 * u) % 1,
            t = 2.4 * i,
            d = 0.78 * (1 - f)
          o.position.set(sin(t) * d + f, 0.27 + 4.5 * f, cos(t) * d)
          o.rotation.z = -0.23
          o.scale.set(0.29 * d, 1.54 * d, 0.29 * d)
        })
      }
    })
  }

  function ray(a, b, color) {
    return effect((root) => {
      const core = mesh(root, tube, 0xfffef6, 0.87)
      core.renderOrder = 2
      const beam = mesh(root, tube, color, 0.8)
      const glow = mesh(root, tube, color, 0.17)
      const start = sprite(root, color, 2.2),
        end = sprite(root, color, 2.2)
      const vector = new T.Vector3()
      const motes = shards(root, 15, color)
      return (u) => {
        start.position.set(a.x, height(a.x, a.z) + 1.1, a.z)
        end.position.set(b.x, height(b.x, b.z) + 1.1, b.z)
        vector.subVectors(end.position, start.position)
        const length = vector.length()
        if (length < 1e-5) vector.copy(up)
        else vector.divideScalar(length)
        const width = 0.1 + 0.016 * sin(28 * u)
        for (const part of [core, beam, glow]) {
          part.position.lerpVectors(start.position, end.position, 0.5)
          part.quaternion.setFromUnitVectors(up, vector)
          const w = width * (part === core ? 0.54 : part === beam ? 1 : 2.5)
          part.scale.set(w, length, w)
        }
        motes((o, i) => {
          const t = (i / 15 + u * 2) % 1,
            angle = t * 22 + i * 0.87
          o.position
            .set(0.2 * sin(angle), 0, 0.2 * cos(angle))
            .applyQuaternion(core.quaternion)
            .addScaledVector(vector, t * length)
            .add(start.position)
          o.quaternion.copy(core.quaternion)
          o.scale.set(0.045, 0.145, 0.045)
        })
      }
    })
  }

  function bolt(a, color) {
    return effect((root) => {
      const core = mesh(root, stone, 0xfff8e5, 0.9)
      core.renderOrder = 2
      const mantle = mesh(root, ice, color, 0.77)
      const ribbon = mesh(root, halo, color)
      sprite(root, color, 2.17)
      return (u) => {
        root.position.set(a.x, height(a.x, a.z) + 1, a.z)
        core.scale.setScalar(0.14 + 0.018 * sin(30 * u))
        mantle.scale.setScalar(0.26)
        mantle.rotation.set(11 * u, 8 * u, 0)
        ribbon.scale.setScalar(0.33)
        ribbon.rotation.set(8 * u, 0.4, 12 * u)
      }
    })
  }
  return { lane, circle, wave, cloud, meteor, ray, bolt }
}
