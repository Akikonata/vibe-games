extends Node
class_name AudioManager
## Zero-Dependency Procedural Arcade Fighting Audio Engine (v2.0):
##   - 6 Distinct Stage-Themed Looping BGM Tracks + Title / Story / Boss Phase 2
##   - Surface-Specific Footsteps (`step_wood_soft`, `step_rug_soft`, `step_marble_crisp`, `step_wet_asphalt`)
##   - Wall-Break Glass Debris Shatter, Low-HP/BPM Heartbeat, Affiliate Trap Detonation, Arcade Announcer Fanfares!
##   - Full drop-in override support via `res://assets/audio/<name>.ogg` or `.wav`.

const SAMPLE_RATE: int = 22050

var _sfx_bank: Dictionary = {}
var _bgm_bank: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _bgm_player: AudioStreamPlayer
var _cur_bgm: String = ""

var sfx_volume: float = 0.82
var bgm_volume: float = 0.42
var muted: bool = false


func _ready() -> void:
	for i in range(12):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)
	_bgm_player = AudioStreamPlayer.new()
	add_child(_bgm_player)
	_build_sfx_bank()
	_build_bgm_bank()
	_apply_volumes()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()


func set_bgm_volume(v: float) -> void:
	bgm_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()


func set_muted(flag: bool) -> void:
	muted = flag
	_apply_volumes()


func _apply_volumes() -> void:
	var b_vol := 0.0001 if (muted or bgm_volume <= 0.005) else bgm_volume * 0.52
	if _bgm_player:
		_bgm_player.volume_db = linear_to_db(b_vol)


func play_sfx(name: String, pitch_jitter: float = 0.06, vol_mult: float = 1.0) -> void:
	if muted or sfx_volume <= 0.005:
		return
	var stream: AudioStream = _sfx_bank.get(name)
	if stream == null:
		return
	var p: AudioStreamPlayer = _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	p.stream = stream
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.volume_db = linear_to_db(maxf(0.001, sfx_volume * vol_mult))
	p.play()


func play_bgm(track: String) -> void:
	if track == _cur_bgm and _bgm_player.playing:
		return
	_cur_bgm = track
	var stream: AudioStream = _bgm_bank.get(track)
	if stream == null:
		stream = _bgm_bank.get("stage_rooftop")
	if stream == null:
		_bgm_player.stop()
		return
	_bgm_player.stream = stream
	_apply_volumes()
	_bgm_player.play()


func _load_optional_override(key: String) -> AudioStream:
	for ext in ["ogg", "wav"]:
		var p := "res://assets/audio/%s.%s" % [key, ext]
		if ResourceLoader.exists(p):
			return load(p) as AudioStream
	return null


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		var v := clampi(int(roundf(samples[i] * 32767.0)), -32767, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav


func _synth_hit(dur: float, f_start: float, f_end: float, noise_amt: float, punch_gain: float = 0.85) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f_start * 13.0)
	for i in range(n):
		var t := float(i) / float(n)
		var freq := lerpf(f_start, f_end, pow(t, 0.45))
		ph += TAU * freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 2.2)
		var tone := sin(ph) * 0.72 + sin(ph * 2.0) * 0.22
		var nz := rng.randf_range(-1.0, 1.0) * noise_amt * pow(1.0 - t, 3.2)
		out[i] = clampf((tone * env + nz) * punch_gain, -0.98, 0.98)
	return _make_wav(out)


func _synth_chime(freqs: Array[float], dur: float, gain: float = 0.65) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(n)
		var env := minf(1.0, t * 40.0) * pow(1.0 - t, 2.0)
		var acc := 0.0
		var sec := float(i) / float(SAMPLE_RATE)
		for f in freqs:
			acc += sin(TAU * f * sec)
		out[i] = clampf((acc / maxf(1.0, float(freqs.size()))) * env * gain, -0.95, 0.95)
	return _make_wav(out)


func _synth_arpeggio(notes: Array[float], step_dur: float, gain: float = 0.72) -> AudioStreamWAV:
	var n_step := int(step_dur * SAMPLE_RATE)
	var n := n_step * notes.size()
	var out := PackedFloat32Array()
	out.resize(n)
	for ni in range(notes.size()):
		var f: float = notes[ni]
		for j in range(n_step):
			var t := float(j) / float(n_step)
			var env := minf(1.0, t * 22.0) * pow(1.0 - t, 1.3)
			var sec := float(j) / float(SAMPLE_RATE)
			var s := (sin(TAU * f * sec) * 0.72 + sin(TAU * f * 2.0 * sec) * 0.28) * env * gain
			out[ni * n_step + j] = clampf(s, -0.95, 0.95)
	return _make_wav(out)


func _synth_whoosh(dur: float, f_lo: float, f_hi: float, gain: float = 0.55) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := sin(PI * t) * pow(1.0 - t, 0.6)
		var raw := rng.randf_range(-1.0, 1.0)
		var cutoff := clampf(lerpf(f_lo, f_hi, t) / float(SAMPLE_RATE), 0.02, 0.45)
		lp += cutoff * (raw - lp)
		out[i] = clampf(lp * env * gain * 2.2, -0.95, 0.95)
	return _make_wav(out)


func _synth_shatter(dur: float = 0.46) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var pings := [2400.0, 3150.0, 4120.0, 5200.0]
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / float(SAMPLE_RATE)
		var nz := rng.randf_range(-1.0, 1.0) * pow(1.0 - t, 1.8) * 0.55
		var glass := 0.0
		for k in range(pings.size()):
			var delay := float(k) * 0.04
			if sec > delay:
				var dt_p := sec - delay
				glass += sin(TAU * float(pings[k]) * dt_p) * exp(-dt_p * 14.0) * 0.28
		out[i] = clampf((nz + glass) * 0.92, -0.96, 0.96)
	return _make_wav(out)


func _build_sfx_bank() -> void:
	var defs := {
		"swing_light": _synth_whoosh(0.11, 700.0, 2600.0, 0.42),
		"swing_heavy": _synth_whoosh(0.19, 320.0, 1450.0, 0.62),
		"hit_light": _synth_hit(0.12, 310.0, 68.0, 0.56, 0.86),
		"hit_heavy": _synth_hit(0.24, 225.0, 38.0, 0.74, 0.98),
		"hit_counter": _synth_hit(0.36, 580.0, 44.0, 0.82, 1.00),
		"block": _synth_hit(0.09, 640.0, 320.0, 0.25, 0.65),
		"just_guard": _synth_chime([1318.5, 1975.5, 2637.0], 0.32, 0.80),
		"guard_crush": _synth_hit(0.42, 420.0, 38.0, 0.92, 0.98),
		"throw_grab": _synth_hit(0.14, 340.0, 140.0, 0.35, 0.76),
		"throw_tech": _synth_chime([880.0, 1318.5, 1760.0], 0.22, 0.78),
		"dodge": _synth_whoosh(0.16, 450.0, 1900.0, 0.55),
		"just_dodge": _synth_chime([987.8, 1480.0, 2217.5], 0.36, 0.75),
		"wall_splat": _synth_hit(0.24, 150.0, 38.0, 0.78, 0.94),
		"wall_break": _synth_shatter(0.50),
		"super_flash": _synth_chime([220.0, 440.0, 659.25, 880.0, 1318.5], 0.56, 0.90),
		"phase2": _synth_arpeggio([293.66, 440.0, 587.33, 880.0], 0.11, 0.85),
		"ko": _synth_hit(0.62, 180.0, 28.0, 0.65, 1.0),
		"trap_blast": _synth_hit(0.26, 680.0, 90.0, 0.72, 0.88),
		"heartbeat": _synth_hit(0.18, 92.0, 44.0, 0.08, 0.55),
		# Surface-Specific Footsteps!
		"step_wood_soft": _synth_hit(0.055, 220.0, 95.0, 0.28, 0.34),
		"step_rug_soft": _synth_hit(0.050, 140.0, 65.0, 0.22, 0.24),
		"step_marble_crisp": _synth_hit(0.048, 520.0, 180.0, 0.32, 0.32),
		"step_wet_asphalt": _synth_whoosh(0.085, 1200.0, 3600.0, 0.38),
		# Arcade Announcer Fanfare Stings!
		"announcer_round": _synth_arpeggio([523.25, 659.25, 783.99], 0.09, 0.68),
		"announcer_fight": _synth_arpeggio([587.33, 880.0, 1174.66], 0.075, 0.82),
		"announcer_ko": _synth_arpeggio([880.0, 659.25, 440.0, 220.0], 0.10, 0.84),
		"announcer_victory": _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.11, 0.78),
		# UI & VN
		"ui_click": _synth_chime([920.0, 1380.0], 0.06, 0.45),
		"ui_confirm": _synth_chime([659.25, 987.77, 1318.5], 0.14, 0.58),
		"ui_back": _synth_chime([523.25, 392.0], 0.11, 0.50),
		"vn_blip": _synth_chime([840.0], 0.032, 0.22),
	}
	for k in defs.keys():
		var ov := _load_optional_override(k)
		_sfx_bank[k] = ov if ov != null else defs[k]


func _build_bgm_bank() -> void:
	# 9 distinct looping tracks including 6 bespoke stage-themed BGM arrangements!
	var tracks := {
		"title": _synth_bgm_loop(126.0, [523.25, 659.25, 783.99, 1046.5, 880.0, 783.99, 659.25, 587.33], [130.81, 130.81, 174.61, 196.0], 0.34, false),
		"story": _synth_bgm_loop(94.0, [523.25, 587.33, 659.25, 783.99, 659.25, 587.33, 523.25, 440.0], [130.81, 110.0, 174.61, 196.0], 0.24, false),
		"stage_dorm": _synth_bgm_loop(134.0, [523.25, 659.25, 783.99, 659.25, 880.0, 783.99, 659.25, 587.33], [130.81, 146.83, 174.61, 196.0], 0.34, true),
		"stage_cafe": _synth_bgm_loop(122.0, [587.33, 739.99, 880.0, 739.99, 987.77, 880.0, 739.99, 659.25], [146.83, 196.0, 164.81, 220.0], 0.30, false),
		"stage_shinjuku": _synth_bgm_loop(148.0, [440.0, 523.25, 659.25, 783.99, 659.25, 587.33, 523.25, 493.88], [110.0, 130.81, 146.83, 164.81], 0.38, true),
		"stage_exchange": _synth_bgm_loop(154.0, [659.25, 783.99, 987.77, 880.0, 783.99, 659.25, 587.33, 659.25], [164.81, 164.81, 146.83, 196.0], 0.38, true),
		"stage_karaoke": _synth_bgm_loop(142.0, [587.33, 698.46, 880.0, 1046.5, 880.0, 698.46, 783.99, 659.25], [146.83, 174.61, 196.0, 220.0], 0.36, true),
		"stage_rooftop": _synth_bgm_loop(160.0, [587.33, 698.46, 880.0, 783.99, 698.46, 659.25, 587.33, 523.25], [146.83, 146.83, 116.54, 130.81], 0.40, true),
		"battle": _synth_bgm_loop(150.0, [587.33, 698.46, 880.0, 783.99, 698.46, 659.25, 587.33, 523.25], [146.83, 146.83, 116.54, 130.81], 0.38, true),
		"boss_phase2": _synth_bgm_loop(172.0, [659.25, 783.99, 987.77, 1046.5, 987.77, 783.99, 739.99, 659.25], [164.81, 164.81, 130.81, 146.83], 0.42, true),
	}
	for k in tracks.keys():
		var ov := _load_optional_override("bgm_" + k)
		_bgm_bank[k] = ov if ov != null else tracks[k]


func _synth_bgm_loop(bpm: float, melody: Array[float], bass: Array[float], gain: float, rock_drums: bool) -> AudioStreamWAV:
	var beat_sec := 60.0 / bpm
	var steps := 16
	var step_sec := beat_sec * 0.5
	var total_sec := step_sec * float(steps)
	var n := int(total_sec * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(bpm * 7.0)
	for i in range(n):
		var sec := float(i) / float(SAMPLE_RATE)
		var step_f := sec / step_sec
		var step_i := int(step_f) % steps
		var st_t := fmod(step_f, 1.0)
		var mf: float = melody[step_i % melody.size()]
		var bf: float = bass[(step_i / 4) % bass.size()]

		var lead_env := minf(1.0, st_t * 25.0) * pow(1.0 - st_t, 1.45)
		var lead := (sin(TAU * mf * sec) * 0.65 + (0.35 if sin(TAU * mf * sec) > 0.0 else -0.35)) * lead_env * 0.36
		var bass_env := pow(1.0 - fmod(step_f * 0.5, 1.0), 0.7)
		var bass_s := sin(TAU * bf * sec) * 0.45 * bass_env

		var drum := 0.0
		if rock_drums:
			if step_i % 4 == 0 and st_t < 0.35:
				var kt := st_t / 0.35
				drum += sin(TAU * lerpf(125.0, 42.0, kt) * st_t * step_sec) * (1.0 - kt) * 0.55
			if step_i % 4 == 2 and st_t < 0.25:
				drum += rng.randf_range(-1.0, 1.0) * (1.0 - st_t / 0.25) * 0.32
			if step_i % 2 == 1 and st_t < 0.12:
				drum += rng.randf_range(-1.0, 1.0) * (1.0 - st_t / 0.12) * 0.12

		out[i] = clampf((lead + bass_s + drum) * gain, -0.92, 0.92)
	return _make_wav(out, true)
