// games/cylinder-blocks/src/systems/audioManager.js
// Web Audio 治愈原木玩具合成音效：旋塔木齿轮哒哒声、积木咔哒落槽声、五声音阶消层琶音与轻快八音盒 BGM

const PENTATONIC = [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5, 1174.66];

export class AudioManager {
  constructor() {
    this.ctx = null;
    this.sfxEnabled = true;
    this.bgmEnabled = false;
    this.bgmTimer = null;
    this.bgmStep = 0;
  }

  _ensureCtx() {
    if (!this.ctx && typeof window !== 'undefined') {
      const AudioCtx = window.AudioContext || window.webkitAudioContext;
      if (AudioCtx) this.ctx = new AudioCtx();
    }
    if (this.ctx && this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
    return this.ctx;
  }

  setSfx(enabled) {
    this.sfxEnabled = Boolean(enabled);
  }

  setBgm(enabled) {
    this.bgmEnabled = Boolean(enabled);
    if (this.bgmEnabled) this.startBgm();
    else this.stopBgm();
  }

  _tone(freq, duration = 0.12, type = 'triangle', gainVal = 0.14, delay = 0) {
    if (!this.sfxEnabled) return;
    const ctx = this._ensureCtx();
    if (!ctx) return;
    const now = ctx.currentTime + delay;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = type;
    osc.frequency.setValueAtTime(freq, now);
    gain.gain.setValueAtTime(0.0001, now);
    gain.gain.exponentialRampToValueAtTime(gainVal, now + 0.012);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + duration);
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(now);
    osc.stop(now + duration + 0.02);
  }

  // 旋塔棘轮轻轻“哒”一声
  playTick() {
    this._tone(420, 0.035, 'sine', 0.06);
  }

  // 旋转积木清脆音
  playRotate() {
    this._tone(580, 0.06, 'triangle', 0.09);
    this._tone(760, 0.06, 'triangle', 0.06, 0.03);
  }

  // 积木砸落原木“咔哒”音
  playDrop() {
    this._tone(210, 0.09, 'triangle', 0.18);
    this._tone(340, 0.055, 'sine', 0.11, 0.02);
  }

  // 360° 满圈爆裂（随连消层数和连击五声音阶递进上扬）
  playRingClear(rings = 1, combo = 1) {
    const baseIdx = Math.min(3, Math.max(0, combo - 1));
    const notes = Math.min(5, 2 + rings);
    for (let i = 0; i < notes; i++) {
      const f = PENTATONIC[(baseIdx + i) % PENTATONIC.length];
      this._tone(f, 0.24, 'triangle', 0.15, i * 0.055);
      this._tone(f * 2, 0.16, 'sine', 0.05, i * 0.055 + 0.01);
    }
  }

  playMallet() {
    this._tone(160, 0.11, 'square', 0.12);
    this._tone(520, 0.12, 'triangle', 0.12, 0.04);
  }

  playBomb() {
    this._tone(110, 0.25, 'sawtooth', 0.16);
    this._tone(72, 0.3, 'triangle', 0.18, 0.04);
  }

  playLaser() {
    this._tone(880, 0.16, 'sine', 0.14);
    this._tone(1320, 0.22, 'triangle', 0.12, 0.05);
  }

  playPurchase() {
    [523.25, 659.25, 783.99, 1046.5].forEach((f, i) => {
      this._tone(f, 0.2, 'triangle', 0.14, i * 0.06);
    });
  }

  playVictory() {
    [523.25, 659.25, 783.99, 1046.5, 1318.5].forEach((f, i) => {
      this._tone(f, 0.28, 'triangle', 0.16, i * 0.085);
    });
  }

  playNearMiss() {
    this._tone(392, 0.18, 'sine', 0.12, 0);
    this._tone(349.23, 0.24, 'sine', 0.12, 0.16);
  }

  startBgm() {
    if (this.bgmTimer) return;
    const melody = [523.25, 659.25, 783.99, 659.25, 587.33, 659.25, 880.0, 783.99];
    this.bgmTimer = setInterval(() => {
      if (!this.bgmEnabled) return;
      const ctx = this._ensureCtx();
      if (!ctx || ctx.state !== 'running') return;
      const f = melody[this.bgmStep % melody.length];
      this.bgmStep++;
      const now = ctx.currentTime;
      const osc = ctx.createOscillator();
      const g = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(f, now);
      g.gain.setValueAtTime(0.0001, now);
      g.gain.exponentialRampToValueAtTime(0.032, now + 0.02);
      g.gain.exponentialRampToValueAtTime(0.0001, now + 0.36);
      osc.connect(g);
      g.connect(ctx.destination);
      osc.start(now);
      osc.stop(now + 0.4);
    }, 460);
  }

  stopBgm() {
    if (this.bgmTimer) {
      clearInterval(this.bgmTimer);
      this.bgmTimer = null;
    }
  }
}
