import * as T from 'three'
import { equipment } from './weapons.js'
import { beasts } from './bestiary.js'
import { wardens } from './wardens.js'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
import { clone } from 'three/addons/utils/SkeletonUtils.js'
import { MeshoptDecoder } from '../vendor/meshopt_decoder.mjs'

const V = (...a) => new T.Vector3(...a)
const models = {},
  clips = {}
const loader = new GLTFLoader().setMeshoptDecoder(MeshoptDecoder)
const moves = {
  idle: 'breathing_idle',
  ready: 'sword_and_shield_idle',
  run: 'standard_run',
  chase: 'sword_and_shield_run',
  lurk: 'orc_idle',
  walk: 'brutal_walk',
  guard: 'fight_idle',
  slash: 'sword_inward_slash',
  backhand: 'sword_outward_slash',
  spin: 'great_sword_spin_attack',
  dash: 'dive_roll',
  hit: 'hit_reaction',
  death: 'falling_back_death',
  punch: 'cross_punch',
  cast: 'magic_1h_forward',
  slam: 'magic_2h_slam',
  jump: 'running_jump',
  win: 'victory_idle'
}
const huntMoves = {
  horn: 'headbutt',
  volley: 'magic_1h_sweep',
  roar: 'roar',
  sow: 'casting_spell',
  leap: 'jump_attack',
  flurry: 'combo_punch',
  heal: 'magic_heal',
  rain: 'summon_spell',
  stab: 'double_dagger_stab',
  beam: 'magic_2h_beam'
}
const heroMoves = Object.fromEntries(
  [
    'shooting_arrow',
    'bow_overdraw',
    'bow_equip',
    'magic_2h_blast',
    'fireball',
    'magic_idle',
    'ninja_idle',
    'thrust_slash',
    'one_hand_sword_combo',
    'sneak_walk'
  ].map((name) => [name, name])
)
const wardenMoves = {
  frostCast: 'magic_1h_upward',
  blizzard: 'magic_spell_casting',
  uproot: 'heavy_weapon_swing',
  awaken: 'great_sword_power_up',
  sprint: 'sprint',
  cyclone: 'hurricane_kick'
}
const packs = {
  motions: moves,
  'hunt-motions': huntMoves,
  'heroes-motions': heroMoves,
  'warden-motions': wardenMoves
}
const specialists = ['archer', 'mage', 'rogue']

function bindClips(animations, actions) {
  for (const [id, name] of Object.entries(actions)) {
    const clip = animations.find((c) => c.name === name)
    if (!clip) throw new Error('Missing character animation ' + name)
    // Stop the frog at its landing recovery, before the second ground attack.
    if (id === 'leap') {
      clip.duration = 2.3
      clip.trim()
    }
    // GCD stores world up on local -Z. Gameplay owns travel and jump height.
    const root = clip.tracks.find((t) => t.name.endsWith('Hips.position'))
    if (
      actions === huntMoves ||
      actions === wardenMoves ||
      ['dash', 'spin', 'jump', 'one_hand_sword_combo', 'thrust_slash', 'sneak_walk', 'ninja_idle'].includes(
        id
      )
    ) {
      for (let i = 0; i < root.values.length; i += 3) {
        if (actions === wardenMoves) root.values[i] = 0
        root.values[i + 1] = 0
        if (id === 'jump') root.values[i + 2] = -0.87
        // Keep the crouch on takeoff and landing without adding a second jump.
        if (id === 'leap') root.values[i + 2] = Math.max(-0.88, root.values[i + 2])
      }
    }
    clips[id] = clip
  }
}
export async function loadActors(progress, onHeroes) {
  const heroes = ['wind', 'snow', ...specialists, ...Object.keys(packs)]
  const enemies = ['imp', 'elder', 'magma', ...Object.keys(wardens), ...Object.keys(beasts)]
  let done = 0
  async function batch(files) {
    let next = 0
    async function worker() {
      while (next < files.length) {
        const key = files[next++]
        const glb = await loader.loadAsync('./assets/' + key + '.glb')
        if (packs[key]) bindClips(glb.animations, packs[key])
        else models[key] = glb.scene
        progress(++done / (heroes.length + enemies.length))
      }
    }
    await Promise.all(Array.from({ length: 5 }, worker))
  }
  await batch(heroes)
  onHeroes?.()
  await batch(enemies)
}

// All geometry is local to the grip. A single weapon follows either socket.
function sword(ice) {
  const group = new T.Group()
  const mat = (c) => new T.MeshStandardMaterial({ color: c, roughness: 0.46, metalness: 0.24 })
  const gold = mat(0xffbd44),
    dark = mat(0x192844),
    silver = mat(0xe6fbff)
  const glow = new T.MeshBasicMaterial({ color: ice ? 0x80ceff : 0x49ffe6 })
  function add(geo, m, x, y, z, rz = 0) {
    const obj = new T.Mesh(geo, m)
    obj.position.set(x, y, z)
    obj.rotation.z = rz
    obj.castShadow = true
    group.add(obj)
    return obj
  }
  function kite(w, h, d, m, x, y, z) {
    add(new T.OctahedronGeometry(1), m, x, y, z).scale.set(w, h, d)
  }
  const rod = (r, h, c, y) => add(new T.CylinderGeometry(r, r, h, 9), c, 0, y, 0)
  rod(0.025, 0.39, dark, 0)
  for (let i = 0; i < 7; i++) rod(0.028, 0.012, gold, -0.155 + i * 0.051)
  kite(0.058, 0.08, 0.051, gold, 0, -0.225, 0)
  kite(0.043, 0.054, 0.054, glow, 0, -0.23, 0)
  for (let s of [-1, 1]) {
    add(new T.BoxGeometry(0.208, 0.039, 0.053), gold, 0.105 * s, 0.18, 0, s * 0.28)
    kite(0.034, 0.092, 0.037, gold, 0.195 * s, 0.238, 0)
  }
  kite(0.081, 0.63, 0.024, silver, 0, 0.75, 0)
  add(new T.BoxGeometry(0.119, 0.59, 0.042), silver, 0, 0.55, 0)
  kite(0.059, 0.6, 0.031, dark, 0, 0.724, 0)
  add(new T.BoxGeometry(0.087, 0.53, 0.048), dark, 0, 0.52, 0)
  kite(0.019, 0.456, 0.056, glow, 0, 0.723, 0)
  kite(0.094, 0.177, 0.055, gold, 0, 0.255, 0)
  kite(0.052, 0.119, 0.063, dark, 0, 0.266, 0)
  kite(0.034, 0.076, 0.065, glow, 0, 0.266, 0)
  return group
}

function scarf(root) {
  const g = new T.PlaneGeometry(1, 1, 18, 1)
  const mat = new T.MeshStandardMaterial({
    side: T.DoubleSide,
    color: 0xd0370c,
    emissive: 0x491002,
    roughness: 1
  })
  const flag = new T.Mesh(g, mat)
  root.add(flag)
  const trim = new T.MeshStandardMaterial({ side: T.DoubleSide, color: 0xffb546, emissive: 0x7d3105 })
  flag.material = [mat, trim]
  g.clearGroups()
  g.addGroup(0, 15 * 6, 0)
  g.addGroup(15 * 6, 6, 1)
  g.addGroup(16 * 6, 12, 0)
  flag.frustumCulled = false
  return (anchor, t, running) => {
    const v = g.attributes.position
    for (let i = 0; i < 19; i++) {
      const a = i / 18,
        ripple = Math.sin(t * 5.3 - 6 * a) + 0.32 * Math.sin(t * 10 - 10 * a)
      for (let j = 0; j < 2; j++) {
        const f = a * (1 - 0.085 * j)
        v.setXYZ(
          i + 19 * j,
          anchor.x + 0.105 + f * (0.85 + Math.sin(2 * t - a) * 0.11 - (running ? 0.35 : 0)),
          anchor.y -
            0.025 +
            0.105 * j * (1 - 0.35 * f) +
            f * (0.099 * ripple - (running ? 0.13 : 0.35) + Math.sin(t * 2 - 5 * a) * 0.13),
          anchor.z - 0.134 - f * (0.24 + 0.08 * ripple + (running ? 0.64 : 0)) + 0.056 * j
        )
      }
    }
    v.needsUpdate = true
    g.computeVertexNormals()
  }
}

let shadowMap
function shadow() {
  if (!shadowMap) {
    const c = document.createElement('canvas')
    c.width = c.height = 96
    const ctx = c.getContext('2d'),
      r = ctx.createRadialGradient(48, 48, 0, 48, 48, 48)
    r.addColorStop(0, 'rgba(24,17,30,.7)')
    r.addColorStop(0.5, 'rgba(24,28,37,.35)')
    r.addColorStop(1, 'rgba(33,24,40,0)')
    ctx.fillStyle = r
    ctx.fillRect(0, 0, 96, 96)
    shadowMap = new T.CanvasTexture(c)
  }
  const obj = new T.Mesh(
    new T.PlaneGeometry(1.37, 1.16).rotateX(-Math.PI / 2),
    new T.MeshBasicMaterial({ map: shadowMap, transparent: true, depthWrite: false })
  )
  obj.position.y = 0.042
  return obj
}
export function actor(scene, key, scale = 1) {
  const group = new T.Group(),
    body = clone(models[key]),
    mixer = new T.AnimationMixer(body)
  const swordsman = key === 'snow' || key === 'wind'
  const player = swordsman || specialists.includes(key)
  const blade = swordsman ? sword(key === 'snow') : null
  const bone = (n) => body.getObjectByName('mixamorig' + n)
  // Measure sole clearance in the bind pose. The heroes have different boot heights.
  const feet = player
    ? ['RightFoot', 'LeftFoot', 'RightToeBase', 'LeftToeBase'].map((name) => {
        const joint = bone(name)
        return { joint, sole: joint.getWorldPosition(V()).y }
      })
    : []
  let lift = 0
  const ribbon = key === 'wind' ? scarf(group) : null
  const shade = shadow()
  group.scale.setScalar(scale)
  scene.add(group)
  group.add(body, shade)
  const mats = []
  body.traverse((n) => {
    if (!n.isMesh) return
    n.castShadow = true
    n.frustumCulled = false
    const m = (n.material = n.material.clone())
    m.side = T.FrontSide
    m.normalScale.setScalar(0.51)
    m.emissiveMap = m.map
    m.color.multiplyScalar(player ? 1.22 : 1.04)
    mats.push(m)
  })
  const gear = equipment(key, group, bone)
  const moveset = new Map()
  let current, id, armed, serial
  const anchor = V(),
    up = V(0, 1, 0)
  function equip(attack) {
    if (attack === armed) return
    armed = attack
    if (attack) {
      bone('RightHand').add(blade)
      blade.position.set(0, 0.085, 0.014)
      blade.scale.setScalar(1 / body.getObjectByName('Armature').scale.x)
      blade.quaternion.setFromUnitVectors(up, V(1, 0.12, 0.04).normalize())
    } else {
      group.add(blade)
      blade.scale.setScalar(1)
      blade.quaternion.setFromUnitVectors(up, V(0.58, -0.81, -0.04).normalize())
    }
  }
  function play(name, duration = 0, seq = 0) {
    if (name === id && serial === seq) return
    if (!moveset.has(name)) moveset.set(name, mixer.clipAction(clips[name]))
    const next = moveset.get(name)
    next.reset().setEffectiveWeight(1).setEffectiveTimeScale(1)
    if (duration) {
      next.setLoop(T.LoopOnce, 1)
      next.clampWhenFinished = true
      next.setDuration(duration)
    } else {
      next.setLoop(T.LoopRepeat, Infinity)
      next.clampWhenFinished = false
      if (!current && !player) next.time = Math.random() * clips[name].duration
    }
    if (current && current !== next) {
      const fade = duration ? Math.min(duration * 0.2, 0.095) : 0.14
      current.fadeOut(fade)
      next.fadeIn(fade)
    }
    next.play()
    current = next
    id = name
    serial = seq
  }
  function step(dt, t, hit = 0, windup = 0, jump = 0, terrain) {
    mixer.update(dt)
    body.position.y = jump
    if (player) {
      if (blade) equip(!['idle', 'run', 'dash', 'jump', 'death', 'win', 'cast', 'punch', 'slam'].includes(id))
      group.updateMatrixWorld(true)
      if (terrain) {
        let desired = 0
        if (!['jump', 'death', 'dash'].includes(id)) {
          for (const { joint, sole } of feet) {
            const foot = anchor.setFromMatrixPosition(joint.matrixWorld)
            desired = Math.max(desired, terrain(foot.x, foot.z) + sole - foot.y)
          }
        }
        lift = T.MathUtils.damp(lift, Math.min(0.14, desired), desired > lift ? 27 : 14, dt)
        body.position.y += lift
      }
      if (gear) gear.update(id, current ? current.time / current.getClip().duration : 0, t)
      if (blade) {
        const neck = group.worldToLocal(bone('Neck').getWorldPosition(anchor))
        if (!armed) {
          blade.position.copy(neck).add(V(-0.268, 0.017, -0.234))
          if (key === 'snow') blade.position.z -= 0.036
        }
        if (ribbon) ribbon(neck, t, id === 'run' || id === 'chase' || id === 'dash')
        blade.visible = id !== 'dash'
      }
    }
    for (const mat of mats) {
      mat.emissive.setScalar(player ? 0.24 : key === 'magma' ? 0.42 : 0.13)
      if (windup > 0) mat.emissive.add(new T.Color(1, 0.11, 0.01).multiplyScalar(windup * 0.93))
      if (hit > 0) mat.emissive.add(new T.Color(5, 2.4, 1.5).multiplyScalar(hit))
    }
  }
  return { group, body, shade, play, step, mixer, muzzle: gear?.muzzle }
}
