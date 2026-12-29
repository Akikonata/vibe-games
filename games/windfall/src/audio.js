const score = new URL('../assets/windfall.mp3', import.meta.url)

export function createAudio() {
  let ctx, master, noise, music, player, musicGain
  let offset = 0,
    start = 0,
    paused = false,
    muted = false
  const last = new Map()

  function startMusic() {
    if (!music || player || paused || muted) return
    const now = ctx.currentTime
    const volume = ctx.createGain()
    musicGain = volume.gain
    musicGain.setValueAtTime(0, now)
    musicGain.setTargetAtTime(0.28, now, 0.09)
    player = ctx.createBufferSource()
    player.buffer = music
    player.loop = true
    player.connect(volume).connect(master)
    start = now
    player.start(now, offset)
    player.onended = () => volume.disconnect()
  }

  function pause(value) {
    paused = value
    if (!paused) return startMusic()
    if (!player) return
    offset = (offset + ctx.currentTime - start) % music.duration
    musicGain.setTargetAtTime(0, ctx.currentTime, 0.015)
    player.stop(ctx.currentTime + 0.08)
    player = null
  }

  function mute(value) {
    muted = value
    if (master) master.gain.setTargetAtTime(muted ? 0 : 1, ctx.currentTime, 0.01)
    if (!muted) startMusic()
  }

  // Create the context synchronously on a user gesture (including iOS).
  function unlock() {
    const Context = window.AudioContext || window.webkitAudioContext
    if (!Context) return
    if (!ctx) {
      ctx = new Context()
      master = ctx.createGain()
      master.gain.value = muted ? 0 : 1
      const limiter = ctx.createDynamicsCompressor()
      limiter.threshold.value = -8
      limiter.knee.value = 6
      limiter.ratio.value = 12
      master.connect(limiter).connect(ctx.destination)

      noise = ctx.createBuffer(1, ctx.sampleRate, ctx.sampleRate)
      const samples = noise.getChannelData(0)
      for (let i = 0; i < samples.length; i++) samples[i] = Math.random() * 2 - 1

      fetch(score)
        .then((response) => response.arrayBuffer())
        .then((data) => ctx.decodeAudioData(data))
        .then((buffer) => {
          music = buffer
          startMusic()
        })
        .catch((error) => console.warn('配乐载入失败，保留游戏音效', error))
    }
    if (ctx.state !== 'running') ctx.resume().catch(() => {})
  }

  // Each layer sweeps either an oscillator or a noise filter in Hz.
  function layer(type, from, to, duration, level, attack = 0.003, delay = 0) {
    const t = ctx.currentTime + delay
    const env = ctx.createGain()
    env.gain.setValueAtTime(0, t)
    env.gain.linearRampToValueAtTime(level, t + attack)
    env.gain.exponentialRampToValueAtTime(0.00001, t + duration)
    env.connect(master)
    let source, sweep
    if (type === 'bandpass' || type === 'lowpass') {
      source = ctx.createBufferSource()
      source.buffer = noise
      source.loop = true
      const filter = ctx.createBiquadFilter()
      filter.type = type
      filter.Q.value = 0.9
      sweep = filter.frequency
      source.connect(filter).connect(env)
      source.start(t, Math.random())
    } else {
      source = ctx.createOscillator()
      source.type = type
      sweep = source.frequency
      source.connect(env)
      source.start(t)
    }
    sweep.setValueAtTime(from, t)
    sweep.exponentialRampToValueAtTime(to, t + duration * 0.7)
    source.stop(t + duration)
    source.onended = () => env.disconnect()
  }

  function play(name) {
    if (!ctx || muted || ctx.state !== 'running') return
    // A single sweep can hit multiple enemies on the same frame.
    const now = ctx.currentTime
    if (now - (last.get(name) ?? -1) < (name === 'step' ? 0.145 : 0.045)) return
    last.set(name, now)
    const v = 0.92 + Math.random() * 0.16
    switch (name) {
      case 'awaken':
        layer('lowpass', 2100, 68, 0.88, 0.62, 0.08)
        layer('sine', 123, 33, 0.95, 0.38, 0.055)
        layer('bandpass', 480, 4500, 0.91, 0.35, 0.55)
        break
      case 'icicle':
        layer('bandpass', 8500, 1450, 0.46, 0.4)
        layer('sine', 2800 * v, 510, 0.37, 0.085)
        layer('triangle', 3100, 470, 0.31, 0.072, 0.012, 0.043)
        break
      case 'quake':
        layer('lowpass', 2600, 62, 0.82, 0.7)
        layer('sine', 132, 38, 0.62, 0.31)
        layer('bandpass', 1510 * v, 92, 0.47, 0.32, 0.023, 0.14)
        break
      case 'gust':
        layer('bandpass', 476, 5700, 0.46, 0.52, 0.17)
        layer('bandpass', 5100, 445, 0.43, 0.43, 0.035, 0.16)
        layer('triangle', 290, 95, 0.32, 0.1)
        break
      case 'bow':
      case 'pierce':
        layer('triangle', 610 * v, 126, 0.16, 0.1)
        layer('bandpass', 6800, 1400, 0.23, 0.31)
        if (name === 'pierce') {
          layer('sine', 1660, 248, 0.38, 0.11, 0.025)
          layer('bandpass', 4600, 2200, 0.29, 0.095)
        }
        break
      case 'flame':
        layer('lowpass', 1850, 300, 0.45, 0.51, 0.054)
        layer('triangle', 566, 62, 0.4, 0.1)
        break
      case 'ignite':
      case 'nova':
        layer('lowpass', 1890, 96, 0.53, 0.58)
        layer('sine', 155, 41, 0.43, 0.29)
        if (name === 'nova') layer('triangle', 1400 * v, 255, 0.34, 0.105)
        break
      case 'blink':
        layer('bandpass', 532, 8200, 0.2, 0.35)
        layer('sine', 150, 912, 0.11, 0.16)
        break
      case 'slash':
        layer('bandpass', 850 * v, 4900, 0.26, 0.41, 0.052)
        layer('lowpass', 750, 105, 0.34, 0.58, 0.068)
        layer('triangle', 390 * v, 75, 0.24, 0.085, 0.047)
        break
      case 'hit':
        layer('bandpass', 5100, 630, 0.13, 0.4)
        layer('sine', 184 * v, 43, 0.23, 0.35)
        layer('triangle', 1460 * v, 760, 0.21, 0.09)
        break
      case 'hurt':
        layer('lowpass', 2500, 210, 0.3, 0.45)
        layer('triangle', 160, 42, 0.45, 0.4)
        layer('sine', 96, 44, 0.33, 0.26, 0.008, 0.14)
        break
      case 'dash':
        layer('bandpass', 2900, 270, 0.47, 0.36, 0.032)
        layer('lowpass', 920, 160, 0.51, 0.51, 0.06)
        break
      case 'skill':
        layer('bandpass', 370, 4700, 0.8, 0.43, 0.16)
        layer('sine', 205, 45, 0.63, 0.4, 0.013, 0.14)
        layer('triangle', 420, 1780, 0.76, 0.095, 0.09)
        layer('bandpass', 3900, 510, 0.84, 0.36, 0.044, 0.16)
        break
      case 'step':
        layer('lowpass', 610 * v, 220, 0.13, 0.21)
        layer('bandpass', 3300 * v, 1750, 0.18, 0.052, 0.025)
        break
      case 'kill':
        layer('lowpass', 1400, 220, 0.5, 0.31, 0.03)
        layer('sine', 820 * v, 1720, 0.45, 0.057, 0.023, 0.07)
        break
      case 'heal':
        layer('sine', 520, 1230, 0.44, 0.096, 0.033)
        layer('sine', 1900, 2160, 0.74, 0.05, 0.05, 0.08)
        break
      case 'seal':
      case 'victory':
        layer('bandpass', 650, 5100, 1.4, 0.16, 0.3)
        layer('sine', 590, 586, 2, 0.11, 0.015, 0.21)
        layer('sine', 1331, 1328, 1.2, 0.041, 0.009, 0.21)
        if (name === 'victory') {
          layer('lowpass', 1450, 150, 1.9, 0.44, 0.16)
          layer('sine', 294, 293, 3, 0.19, 0.031, 0.21)
        }
        break
      case 'lost':
        layer('lowpass', 940, 85, 1.7, 0.6, 0.05)
        layer('triangle', 134, 35, 1.8, 0.21, 0.075)
        break
      case 'click':
        layer('sine', 870, 1180, 0.094, 0.067)
        layer('bandpass', 2710, 1710, 0.055, 0.14)
        break
      case 'warning':
        layer('triangle', 165, 298, 0.42, 0.12, 0.032)
        layer('bandpass', 810, 2110, 0.43, 0.16, 0.09)
        break
    }
  }

  return { unlock, mute, pause, play }
}
