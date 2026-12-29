import * as T from 'three'

const vec = (...xyz) => new T.Vector3(...xyz)
const up = vec(0, 1, 0)
const gold = 0xf8bd53,
  bronze = 0xa65422,
  dark = 0x231831,
  white = 0xfff6cd
const metal = new T.MeshStandardMaterial({ vertexColors: true, roughness: 0.43, metalness: 0.21 })
const light = new T.MeshBasicMaterial({ vertexColors: true })
const prototypes = new Map()

// Bake the small details into two vertex-coloured meshes per rigid part.
// World and codex actors share the geometry but animate their own sockets.
function part(name, build, flex = false) {
  if (!prototypes.has(name)) {
    const shape = new T.Group()
    const batches = [metal, light].map((material) => ({ material, positions: [], normals: [], colors: [] }))
    const matrix = new T.Matrix4(),
      color = new T.Color(),
      v = vec()
    function add(g, hex, x, y, z, rx = 0, ry = 0, rz = 0, lit = false) {
      const { positions, normals, colors } = batches[+lit]
      matrix.makeRotationFromEuler(new T.Euler(rx, ry, rz)).setPosition(x, y, z)
      color.setHex(hex)
      const { position, normal } = g.attributes
      for (let i = 0; i < (g.index?.count ?? position.count); i++) {
        const j = g.index ? g.index.getX(i) : i
        v.fromBufferAttribute(position, j).applyMatrix4(matrix)
        positions.push(v.x, v.y, v.z)
        v.fromBufferAttribute(normal, j).transformDirection(matrix)
        normals.push(v.x, v.y, v.z)
        colors.push(color.r, color.g, color.b)
      }
      g.dispose()
    }
    function rod(y1, y2, r1, r2, hex, x = 0, z = 0) {
      add(new T.CylinderGeometry(r2, r1, y2 - y1, 10), hex, x, (y1 + y2) / 2, z)
    }
    function gem(x, y, z, w, h, d, hex, tilt = 0, lit = false) {
      add(new T.OctahedronGeometry().scale(w, h, d), hex, x, y, z, 0, 0, tilt, lit)
    }
    // Blade and bow limbs have a diamond cross section. Each station is
    // [height along length, lateral offset, half width, half thickness].
    function bevel(profile, hex, lit = false) {
      const points = [],
        indices = []
      for (const [y, x, w, d] of profile) {
        const k = points.length / 3
        points.push(x + w, y, 0, x, y, d, x - w, y, 0, x, y, -d)
        if (k)
          for (let i = 0; i < 4; i++) {
            const a = k + i,
              b = k + ((i + 1) % 4)
            indices.push(a - 4, a, b, a - 4, b, b - 4)
          }
      }
      const g = new T.BufferGeometry()
      g.setAttribute('position', new T.Float32BufferAttribute(points, 3))
      g.setIndex(indices)
      const flat = g.toNonIndexed()
      flat.computeVertexNormals()
      add(flat, hex, 0, 0, 0, 0, 0, 0, lit)
      g.dispose()
    }
    build({ add, gem, rod, bevel })
    for (const { material, positions, normals, colors } of batches) {
      if (!positions.length) continue
      const g = new T.BufferGeometry()
      for (const [attr, data] of [
        ['position', positions],
        ['normal', normals],
        ['color', colors]
      ]) {
        g.setAttribute(attr, new T.Float32BufferAttribute(data, 3))
      }
      if (flex) {
        // Bend the limbs back toward the archer and shorten the bow's span.
        const bent = g.attributes.position.clone()
        for (let i = 0; i < bent.count; i++) {
          const y = bent.getY(i)
          const bend = Math.pow(Math.max(0, Math.abs(y) - 0.15) / 0.68, 2)
          bent.setX(i, bent.getX(i) - 0.12 * bend)
          bent.setY(i, y - Math.sign(y) * 0.071 * bend)
        }
        g.morphAttributes.position = [bent]
      }
      const mesh = new T.Mesh(g, material)
      mesh.castShadow = material === metal
      shape.add(mesh)
    }
    prototypes.set(name, shape)
  }
  return prototypes.get(name).clone()
}

function longbow() {
  return part(
    'bow',
    ({ rod, gem, bevel }) => {
      rod(-0.15, 0.15, 0.023, 0.023, dark)
      for (let i = -3; i <= 3; i++) rod(i * 0.03, i * 0.03 + 0.007, 0.026, 0.026, bronze)
      for (const side of [-1, 1]) {
        const ys = (a, b) => (side < 0 ? [-b, -a] : [a, b])
        rod(...ys(0.108, 0.15), 0.033, 0.033, gold)
        const limb = [
          [0.13, 0, 0.034, 0.027],
          [0.22, 0.03, 0.048, 0.033],
          [0.36, 0.036, 0.035, 0.027],
          [0.5, -0.009, 0.029, 0.022],
          [0.66, -0.123, 0.023, 0.019],
          [0.77, -0.174, 0.024, 0.016],
          [0.865, -0.18, 0.016, 0.014],
          [0.945, -0.123, 0.001, 0.001]
        ]
        function band(hex, shift, width, depth, lit = false) {
          const stations = limb.map(([y, x, w, d]) => [y * side, x + w * shift, w * width, d * depth])
          bevel(side > 0 ? stations : stations.reverse(), hex, lit)
        }
        band(gold, 0, 1, 1)
        band(0x6f2a17, 0.03, 0.72, 1.36)
        band(0x52ffcf, -0.13, 0.17, 1.62, true)
        gem(0.08, side * 0.246, 0, 0.032, 0.121, 0.034, gold, side * -0.43)
        gem(-0.024, side * 0.228, 0, 0.044, 0.089, 0.039, 0x0c4a44)
        gem(-0.028, side * 0.222, 0, 0.029, 0.063, 0.047, 0x81ffda, 0, true)
        gem(-0.177, side * 0.813, 0, 0.026, 0.044, 0.026, gold)
      }
    },
    true
  )
}
function quiver() {
  return part('quiver', ({ rod, gem }) => {
    rod(-0.27, 0.27, 0.068, 0.09, 0x633324)
    rod(-0.28, -0.22, 0.057, 0.076, gold)
    rod(0.211, 0.27, 0.093, 0.098, gold)
    rod(-0.06, 0.167, 0.082, 0.091, 0x005954)
    rod(0.238, 0.256, 0.099, 0.1, bronze)
    rod(0.271, 0.275, 0.083, 0.084, dark)
    gem(0, 0.045, -0.09, 0.053, 0.117, 0.022, gold)
    gem(0, 0.045, -0.107, 0.026, 0.067, 0.012, 0x87ffdf, 0, true)
    for (let i = 0; i < 6; i++) {
      const x = 0.057 * Math.cos(i * 1.97),
        z = 0.057 * Math.sin(i * 1.97),
        y = 0.53 + (i % 3) * 0.047
      rod(0.27, y, 0.007, 0.007, 0xae7843, x, z)
      gem(x, y - 0.063, z, 0.023, 0.071, 0.019, i % 2 ? 0x009370 : white)
      rod(y - 0.018, y, 0.011, 0.011, gold, x, z)
    }
  })
}
function arrow() {
  return part('arrow', ({ rod, gem }) => {
    rod(0, 0.91, 0.01, 0.008, 0x834912)
    rod(0.845, 0.905, 0.017, 0.017, gold)
    gem(0, 0.931, 0, 0.032, 0.087, 0.026, 0xb0ffdb, 0, true)
    gem(0, 0.093, 0, 0.029, 0.084, 0.014, white)
  })
}
function staff() {
  return part('staff', ({ rod, gem, add }) => {
    rod(-0.63, 0.685, 0.022, 0.026, 0x372252)
    rod(-0.565, -0.111, 0.013, 0.018, 0x9d537a)
    for (let i = -3; i <= 3; i++) rod(i * 0.04, i * 0.04 + 0.011, 0.029, 0.029, bronze)
    for (const y of [-0.593, -0.18, 0.17, 0.48, 0.57, 0.626]) rod(y, y + 0.026, 0.036, 0.033, gold)
    rod(0.208, 0.456, 0.013, 0.009, 0xfdde84, 0, -0.019)
    gem(0, -0.648, 0, 0.039, 0.109, 0.039, gold)
    gem(0, 0.678, 0, 0.098, 0.17, 0.077, gold)
    gem(0, 0.686, 0, 0.082, 0.126, 0.081, 0x543588)
    add(new T.TorusGeometry(0.19, 0.017, 7, 32), gold, 0, 0.898, 0)
    add(new T.TorusGeometry(0.157, 0.009, 6, 32), 0x9063ea, 0, 0.898, 0)
    for (const s of [-1, 1]) {
      gem(0.171 * s, 0.973, 0, 0.043, 0.198, 0.041, gold, -s * 0.35)
      gem(0.192 * s, 1.028, 0, 0.023, 0.083, 0.05, 0xeebaff, -s * 0.35, true)
      gem(0.09 * s, 0.74, 0, 0.042, 0.139, 0.041, gold, -s * 0.67)
    }
    gem(0, 1.11, 0, 0.033, 0.062, 0.037, white)
  })
}
function crystal() {
  return part('crystal', ({ gem }) => {
    gem(0, 0, 0, 0.1, 0.175, 0.088, 0x9a48e9)
    gem(0, 0, 0, 0.11, 0.124, 0.098, 0xc0a9ff, 0, true)
    gem(0, 0, 0, 0.088, 0.086, 0.117, 0xfff4ff, 0, true)
    for (const s of [-1, 1]) gem(s * 0.136, 0, 0, 0.018, 0.033, 0.021, 0xffefab, 0, true)
  })
}
function dagger() {
  return part('dagger', ({ rod, gem, bevel }) => {
    rod(-0.13, 0.134, 0.02, 0.019, dark)
    gem(0, -0.128, 0, 0.035, 0.058, 0.039, gold)
    for (let i = -2; i <= 2; i++) rod(0.04 * i, 0.04 * i + 0.016, 0.023, 0.023, 0xb5326a)
    for (const s of [-1, 1]) gem(s * 0.066, 0.124, 0, 0.029, 0.105, 0.033, gold, -s * 0.97)
    const blade = [
      [0.12, 0, 0.029, 0.021],
      [0.185, -0.013, 0.073, 0.029],
      [0.286, 0, 0.047, 0.023],
      [0.421, 0.033, 0.028, 0.017],
      [0.576, 0.099, 0.001, 0.001]
    ]
    bevel(blade, 0xf6e4ff)
    bevel(
      blade.map(([y, x, w, d]) => [y, x, w * 0.74, d * 1.41]),
      0x442452
    )
    bevel(
      blade.map(([y, x, w, d]) => [y, x, w * 0.22, d * 1.61]),
      0xff5284,
      true
    )
    gem(0, 0.124, 0, 0.051, 0.077, 0.039, 0x9e3053)
    gem(0, 0.123, 0, 0.029, 0.047, 0.045, 0xffb5b0, 0, true)
  })
}

// A soft light bloom tied to the weapon, independent from world-space hit effects.
let glowMap
function glow(color) {
  if (!glowMap) {
    const canvas = document.createElement('canvas')
    canvas.width = canvas.height = 64
    const ctx = canvas.getContext('2d')
    const g = ctx.createRadialGradient(32, 32, 0, 32, 32, 32)
    g.addColorStop(0, '#fff')
    g.addColorStop(0.23, '#ffffffaa')
    g.addColorStop(0.52, '#ffffff22')
    g.addColorStop(1, '#ffffff00')
    ctx.fillStyle = g
    ctx.fillRect(0, 0, 64, 64)
    glowMap = new T.CanvasTexture(canvas)
  }
  return new T.Sprite(
    new T.SpriteMaterial({ map: glowMap, color, blending: T.AdditiveBlending, depthWrite: false })
  )
}

const cord = new T.CylinderGeometry(0.004, 0.004, 1, 5)
const thread = new T.MeshBasicMaterial({ color: 0xffefb2 })
function equipBow(root, bone) {
  const bow = longbow(),
    nocked = arrow(),
    pack = quiver()
  const strings = [new T.Mesh(cord, thread), new T.Mesh(cord, thread)]
  const charge = glow(0x5dffd4)
  nocked.add(charge)
  charge.position.y = 0.935
  root.add(bow, nocked, pack, ...strings)
  const left = bone('LeftHand'),
    right = bone('RightHand'),
    hip = bone('Hips')
  const chest = bone('Spine2'),
    leftShoulder = bone('LeftArm'),
    rightShoulder = bone('RightArm')
  const hold = vec(),
    pull = vec(),
    tip = vec(),
    aim = vec(),
    spine = vec(),
    shoulder = vec(),
    away = vec(),
    sideways = vec()
  const aimPose = new T.Quaternion().setFromEuler(new T.Euler(0, -Math.PI / 2, 0.09, 'YXZ'))
  const restPose = new T.Quaternion().setFromEuler(new T.Euler(-0.24, -1.48, -0.62, 'YXZ'))
  const local = (joint, v) => root.worldToLocal(joint.getWorldPosition(v))
  function update(id, u) {
    const full = id === 'bow_overdraw',
      loading = full || id === 'shooting_arrow'
    const release = full ? 0.74 : 0.64
    const draw = full
      ? T.MathUtils.smoothstep(u, 0, 0.12)
      : loading
        ? T.MathUtils.smoothstep(u, 0.31, 0.5) * (1 - T.MathUtils.smoothstep(u, 0.78, 0.99))
        : 0
    const visible = !['dash', 'death'].includes(id)
    bow.visible = visible
    nocked.visible = visible && loading && u >= (full ? 0.07 : 0.31) && u < release
    // Follow the chest's twist even when the hips are moving in the opposite direction.
    local(leftShoulder, sideways).sub(local(rightShoulder, shoulder)).normalize()
    local(chest, pack.position)
    spine.copy(pack.position).sub(local(hip, shoulder)).normalize()
    away.crossVectors(sideways, spine).normalize()
    pack.position.addScaledVector(away, -0.261).addScaledVector(sideways, -0.045)
    pack.quaternion.setFromUnitVectors(up, spine.addScaledVector(sideways, -0.57).normalize())
    root.worldToLocal(left.localToWorld(hold.set(0, 0.084, 0.017)))
    root.worldToLocal(right.localToWorld(pull.set(0, 0.084, 0.017)))
    bow.position.copy(hold)
    bow.quaternion.copy(restPose).slerp(aimPose, draw)
    // The bow is built in XY, +X pointing to the target when raised.
    aim.set(1, 0, 0).applyQuaternion(bow.quaternion)
    const relax = loading ? 1 - T.MathUtils.smoothstep(u, release, release + 0.039) : 0
    const weight = full ? relax : loading ? T.MathUtils.smoothstep(u, 0.29, 0.4) * relax : 0
    const notch = shoulder.copy(hold).addScaledVector(aim, -0.175).lerp(pull, weight)
    const flex = T.MathUtils.smoothstep(hold.distanceTo(notch), 0.26, 0.85)
    for (const limb of bow.children) limb.morphTargetInfluences[0] = flex
    charge.scale.setScalar(full ? 0.32 + flex * u * 0.88 : 0.14 + flex * 0.15)
    for (let i = 0; i < 2; i++) {
      const s = strings[i]
      s.visible = visible
      tip
        .set(-0.18 - 0.12 * flex, (i ? 1 : -1) * (0.83 - 0.071 * flex), 0)
        .applyQuaternion(bow.quaternion)
        .add(hold)
      s.position.lerpVectors(tip, notch, 0.5)
      tip.sub(notch)
      s.scale.y = tip.length()
      s.quaternion.setFromUnitVectors(up, tip.normalize())
    }
    nocked.position.copy(notch)
    nocked.quaternion.setFromUnitVectors(up, tip.subVectors(hold, notch).normalize())
  }
  return { update, muzzle: () => bow.localToWorld(vec(0.135, 0.026, 0)) }
}

function equipStaff(root, bone) {
  const pole = staff(),
    jewel = crystal(),
    palm = bone('RightHand')
  root.add(pole)
  pole.add(jewel)
  const halo = glow(0xb577ff)
  jewel.add(halo)
  const direction = vec()
  function update(id, u, t) {
    pole.visible = id !== 'dash' && id !== 'death'
    root.worldToLocal(palm.localToWorld(pole.position.set(0, 0.083, 0.019)))
    const cast = id === 'fireball' || id === 'magic_2h_blast'
    const push = cast
      ? T.MathUtils.smoothstep(u, 0.26, 0.54) * (1 - T.MathUtils.smoothstep(u, 0.69, 0.94))
      : 0
    const running = id === 'run' || id === 'chase'
    direction.set(running ? -0.49 : -0.21 - 0.17 * pole.position.x, 1, running ? -0.87 : 0.15 + push * 1.4)
    pole.quaternion.setFromUnitVectors(up, direction.normalize())
    jewel.position.y = 0.907 + 0.012 * Math.sin(3 * t)
    jewel.rotation.y = t * 1.7 + (cast ? u * Math.PI * 2 : 0)
    jewel.scale.setScalar(1 + 0.12 * push)
    halo.scale.setScalar(0.61 + push * 0.6 + 0.08 * Math.sin(3 * t))
  }
  return { update, muzzle: () => jewel.getWorldPosition(vec()) }
}
function equipDaggers(bone) {
  const knives = ['RightHand', 'LeftHand'].map((name, i) => {
    const socket = bone(name),
      knife = dagger()
    socket.add(knife)
    knife.position.set(0, 0.086, 0.016)
    knife.scale.setScalar(1 / socket.getWorldScale(vec()).x)
    knife.quaternion.setFromUnitVectors(up, vec(i ? 1 : -1, 0.16, 0.025).normalize())
    return knife
  })
  return {
    update(id) {
      for (const k of knives) k.visible = id !== 'dash'
    }
  }
}

export function equipment(key, root, bone) {
  if (key === 'archer') return equipBow(root, bone)
  if (key === 'mage') return equipStaff(root, bone)
  if (key === 'rogue') return equipDaggers(bone)
}
