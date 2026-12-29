import * as T from 'three'
import { height, blocks, makeLand } from './land.js'

export function renderer() {
  const scene = new T.Scene(),
    camera = new T.PerspectiveCamera(53, 1, 0.06, 400)
  scene.fog = new T.Fog(0xc3e1e6, 18, 108)
  const view = new T.WebGLRenderer({ antialias: true, powerPreference: 'high-performance', alpha: false })
  view.shadowMap.enabled = true
  view.shadowMap.type = T.PCFSoftShadowMap
  const canvas = view.domElement
  document.querySelector('#game').appendChild(canvas)
  const sun = new T.DirectionalLight(0xffedce, 2.14)
  scene.add(new T.HemisphereLight(0xe1f4ff, 0xd4af98, 1.86), sun, sun.target)
  sun.castShadow = true
  sun.shadow.mapSize.set(2048, 2048)
  Object.assign(sun.shadow.camera, { left: -22, right: 22, top: 22, bottom: -22, near: 0.1, far: 92 })
  sun.shadow.camera.updateProjectionMatrix()
  sun.shadow.bias = -0.00036
  sun.shadow.normalBias = 0.028
  const land = makeLand(scene)
  function resize() {
    camera.aspect = innerWidth / innerHeight
    view.setPixelRatio(Math.min(devicePixelRatio, 1.6, Math.sqrt(2500000 / (innerWidth * innerHeight))))
    view.setSize(innerWidth, innerHeight)
    camera.updateProjectionMatrix()
  }
  resize()
  window.addEventListener('resize', resize)
  const target = new T.Vector3(),
    desired = new T.Vector3()
  let distance = 4.65,
    duel = 0
  function draw(dt, t, p, cam, active, shake = 0) {
    const { yaw, pitch } = cam,
      rightX = Math.cos(yaw),
      rightZ = Math.sin(yaw)
    const portrait = camera.aspect < 0.9
    const offset = portrait ? 0.04 : 0.39
    duel = T.MathUtils.damp(duel, cam.duelSite == null ? 0 : 1, 5, dt)
    target.set(
      p.x + offset * rightX,
      height(p.x, p.z) + 1.36 + 0.32 * duel + (p.jumpY || 0) * 0.33,
      p.z + offset * rightZ
    )
    const outX = -rightZ * Math.cos(pitch),
      outZ = rightX * Math.cos(pitch),
      outY = Math.sin(pitch)
    let aim = cam.zoom + (portrait ? 0.65 : 0) + duel * 0.55
    // Sweep a camera boom toward the player when a column or trunk is behind them.
    for (const b of blocks) {
      const dx = b.x - target.x,
        dz = b.z - target.z
      const d = dx * -rightZ + dz * rightX
      if (d < 0.16 || d > aim + b.r || target.y + outY * d > height(b.x, b.z) + b.h + 0.16) continue
      const side = dx * rightX + dz * rightZ
      if (Math.abs(side) > b.r + 0.18) continue
      aim = Math.min(aim, Math.max(1.3, (d - Math.sqrt((b.r + 0.18) ** 2 - side ** 2)) / Math.cos(pitch)))
    }
    distance = T.MathUtils.damp(distance, aim, aim < distance ? 30 : 6, dt)
    desired.set(outX, outY, outZ).multiplyScalar(distance).add(target)
    desired.y = Math.max(desired.y, height(desired.x, desired.z) + 0.48)
    if (shake) {
      desired.x += (Math.random() - 0.5) * shake
      desired.y += (Math.random() - 0.5) * shake
    }
    camera.position.copy(desired)
    camera.lookAt(target)
    sun.target.position.set(Math.round(p.x * 2) / 2, Math.round(target.y), Math.round(p.z * 2) / 2)
    sun.position.set(-26, 38, 16).add(sun.target.position)
    land(t, camera, active, cam.duelSite)
    view.render(scene, camera)
  }
  return { scene, camera, canvas, draw, view }
}
