import { height, sites, path, radius } from './land.js'

const tau = Math.PI * 2
// Rasterize the same height field used by collision, so every road on the chart is walkable.
export function atlas() {
  const chart = document.createElement('canvas')
  const size = (chart.width = chart.height = 640)
  const c = chart.getContext('2d')
  c.fillStyle = '#355867'
  c.fillRect(0, 0, size, size)
  const tones = ['#496e5b', '#648359', '#83a064', '#9baf64', '#b6bc79', '#d5c888', '#e0cf9a']
  for (let i = 0; i < size; i++)
    for (let j = 0; j < size; j++) {
      const x = i * 0.25 - 80,
        z = j * 0.25 - 80,
        r = Math.hypot(x, z)
      if (r > 70) continue
      const h = height(x, z) + 0.27 * Math.sin(x * 1.4 + z * 0.63) + Math.random() * 0.15
      const d = path(x, z)
      c.fillStyle =
        r > 68
          ? '#b7a370'
          : d < 1.23
            ? '#f2d99b'
            : d < 1.74
              ? '#b3a263'
              : tones[Math.min(6, Math.max(0, Math.floor(6 - (h + 2) * 1.1)))]
      c.fillRect(i, j, 1, 1)
    }
  for (let i = 0; i < 2100; i++) {
    const x = Math.random() * 134 - 67,
      z = Math.random() * 134 - 67
    if (Math.hypot(x, z) > 65 || path(x, z) < 4 || height(x, z) < 1.64) continue
    c.fillStyle = i % 5 ? '#204c4677' : '#8441266b'
    c.beginPath()
    c.arc((x + 80) * 4, (z + 80) * 4, Math.random() * 6 + 1, 0, tau)
    c.fill()
  }
  return function draw(canvas, g, full = false) {
    const c = canvas.getContext('2d'),
      p = g.p
    const r = canvas.width / 2,
      range = full ? radius + 6 : 41,
      scale = r / range
    const x0 = full ? 0 : p.x,
      z0 = full ? 0 : p.z,
      u = r / 100
    c.save()
    c.translate(r, r)
    c.fillStyle = '#2d4a52'
    c.fillRect(-r, -r, r * 2, r * 2)
    c.drawImage(chart, (-80 - x0) * scale, (-80 - z0) * scale, 160 * scale, 160 * scale)
    c.scale(u, u)
    function point(a, edge = false) {
      const x = ((a.x - x0) * 100) / range,
        z = ((a.z - z0) * 100) / range
      const f = edge ? Math.max(1, Math.hypot(x, z) / 90) : 1
      return [x / f, z / f]
    }
    const fog = c.createRadialGradient(0, 0, 3, 0, 0, 101)
    fog.addColorStop(0, '#1e353100')
    fog.addColorStop(0.74, '#21333424')
    fog.addColorStop(1, '#1a302caa')
    if (!full) {
      c.fillStyle = fog
      c.fillRect(-100, -100, 200, 200)
    }
    function shape(list, color, border = '#4b3624', width = 1) {
      c.beginPath()
      list.forEach(([x, y]) => c.lineTo(x, y))
      c.closePath()
      c.lineWidth = width
      c.strokeStyle = border
      c.fillStyle = color
      c.fill()
      c.stroke()
    }
    c.save()
    c.translate(...point(p))
    c.rotate(g.cam.yaw)
    c.fillStyle = '#fffbd053'
    c.beginPath()
    c.moveTo(0, 0)
    c.arc(0, 0, full ? 16 : 36, -2.29, -0.85)
    c.fill()
    c.restore()
    for (const m of g.mobs)
      if (m.hp && !m.boss && (full || Math.hypot(m.x - p.x, m.z - p.z) < 30)) {
        c.beginPath()
        c.arc(...point(m), full ? 1.32 : 3.4, 0, tau)
        c.fillStyle = m.aggro ? '#ff3c1b' : '#e34827'
        c.fill()
        c.lineWidth = full ? 0.48 : 1.25
        c.strokeStyle = '#501709'
        c.stroke()
      }
    for (const cache of g.caches)
      if (!cache.open && (full || Math.hypot(p.x - cache.x, p.z - cache.z) < 24)) {
        c.save()
        c.translate(...point(cache))
        if (full) c.scale(0.57, 0.57)
        shape(
          [
            [-5, -4],
            [5, -4],
            [5, 4],
            [-5, 4]
          ],
          '#ffd168',
          '#482716',
          1.6
        )
        c.fillStyle = '#69431c'
        c.fillRect(-5, -1, 10, 1)
        c.fillRect(-1, -1, 2, 3)
        c.restore()
      }
    sites.forEach((a, i) => {
      if (!full && i === 3 && g.active.filter(Boolean).length < 3 && Math.hypot(p.x - a.x, p.z - a.z) > 39)
        return
      c.save()
      c.translate(...point(a, true))
      const k = full ? 0.56 : 1
      c.scale(k, k)
      shape(
        [
          [0, -10],
          [8, 0],
          [0, 10],
          [-8, 0]
        ],
        g.active[i] ? '#1ed3bd' : i === 3 ? '#a33314' : '#ffc541',
        '#5d3e17',
        1.65
      )
      shape(
        [
          [0, -6],
          [4, 0],
          [0, 6],
          [-4, 0]
        ],
        '#604527',
        '#ffffdf',
        1.7
      )
      if (full) {
        c.font = 'bold 8px sans-serif'
        c.textAlign = 'center'
        c.lineWidth = 2.2
        c.strokeStyle = '#302e20'
        c.strokeText(a.name, 0, -15)
        c.fillStyle = '#fffae3'
        c.fillText(a.name, 0, -15)
      }
      c.restore()
    })
    c.save()
    c.translate(...point(p))
    c.rotate(Math.PI - p.yaw)
    if (full) c.scale(0.55, 0.55)
    shape(
      [
        [0, -12],
        [8, 9],
        [0, 5],
        [-8, 9]
      ],
      '#ffffff',
      '#15383d',
      2.35
    )
    c.restore()
    c.restore()
  }
}
