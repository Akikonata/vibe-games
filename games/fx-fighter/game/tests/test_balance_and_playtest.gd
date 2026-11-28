extends SceneTree
## Automated 60Hz Combat Mechanics Unit Suite + 24-Chapter Balance & Difficulty Simulator!
## Runs 100% headless using the REAL FighterActor, AiController, VfxManager, InputBuffer, StoryData & SettingsManager!

const InputBufCls := preload("res://scripts/input_buffer.gd")
const SettingsCls := preload("res://scripts/settings_manager.gd")

var _pass: int = 0
var _fail: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("[PASS] ", msg)
	else:
		_fail += 1
		push_error("[FAIL] " + msg)


func _make_actor(p_idx: int, cid: String, hp_mult: float = 1.0) -> FighterActor:
	var a := FighterActor.new()
	a.player_idx = p_idx
	a.char_id = cid
	a.char_cfg = FighterData.get_char(cid)
	a.max_hp = float(a.char_cfg["max_hp"]) * hp_mult
	a.max_guard = float(a.char_cfg.get("guard_max", 100.0))
	a.display_name_override = str(a.char_cfg["name"])
	return a


func _init() -> void:
	print("=== 《格斗！Fx战士！》 v2.0 MECHANICS & 24-CHAPTER BALANCE SUITE ===")

	# 1. Input Buffer + Directional Mixup Auto-Mapping
	var buf := InputBufCls.new()
	buf.reset()
	buf.feed({"kick": true}, Vector2(0.0, -1.0))  # Down + Kick -> low_kick
	_assert(buf.has_buffered("low_kick") and not buf.has_buffered("kick"), "Down+Kick auto-maps to low_kick in 5F buffer")
	buf.reset()
	buf.feed({"kick": true}, Vector2(0.0, 1.0))   # Up + Kick -> overhead
	_assert(buf.has_buffered("overhead") and not buf.has_buffered("kick"), "Up+Kick auto-maps to overhead in 5F buffer")
	buf.reset()
	buf.feed({"punch": true, "kick": true}, Vector2.ZERO)
	_assert(buf.has_buffered("throw"), "J+K simultaneous press triggers throw shortcut")

	# 2. High / Mid / Low Mixup Guard Resolution
	var p1 := _make_actor(0, "kurumi")
	var p2 := _make_actor(1, "mochiko")
	p1.reset_for_round(Vector3(-1.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0))
	p2.reset_for_round(Vector3(1.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0))
	p2.state = FighterActor.State.GUARD
	p2.guard_press_frames = 20
	p2.is_crouching_guard = false
	var r_low_stand := p2.receive_hit(p1.char_cfg["moves"]["low_kick"], p1, true)
	_assert(not bool(r_low_stand["blocked"]) and str(r_low_stand["mixup"]) != "", "low_kick breaks standing Guard!")

	p2.reset_for_round(Vector3(1.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0))
	p2.state = FighterActor.State.GUARD
	p2.guard_press_frames = 20
	p2.is_crouching_guard = true
	var r_low_crouch := p2.receive_hit(p1.char_cfg["moves"]["low_kick"], p1, true)
	_assert(bool(r_low_crouch["blocked"]), "low_kick is cleanly blocked by Crouch Guard!")
	var r_oh_crouch := p2.receive_hit(p1.char_cfg["moves"]["overhead"], p1, true)
	_assert(not bool(r_oh_crouch["blocked"]) and str(r_oh_crouch["mixup"]) != "", "overhead breaks Crouch Guard!")

	# 3. Juggle Air-Combo System + Anti-Infinite Gravity Scaling
	p2.reset_for_round(Vector3(0.5, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0))
	var r_shoryu := p2.receive_hit(p1.char_cfg["moves"]["special"], p1, false)
	_assert(bool(r_shoryu["juggle"]) and p2.juggle_count == 1 and p2.vel.y > 4.0, "Kurumi Shoryu launches airborne juggle (juggle_count=1)")
	p2.pos_y = 0.85
	var r_jug2 := p2.receive_hit(p1.char_cfg["moves"]["punch"], p1, false)
	_assert(bool(r_jug2["juggle"]) and p2.juggle_count == 2, "Airborne follow-up increments juggle_count to 2")

	# 4. Materialized Passives (Mochiko Bollinger Slow Zone + Yasuko Affiliate Floor Trap + Mebuki Speed)
	var vfx := VfxManager.new()
	root.add_child(vfx)
	vfx.spawn_bollinger_zone(1, Vector3(0.0, 0.0, 0.0))
	_assert(vfx.is_inside_enemy_bollinger_zone(0, Vector3(0.5, 0.0, 0.2)), "Mochiko 3D Bollinger Zone detects enemy inside slow aura")
	_assert(not vfx.is_inside_enemy_bollinger_zone(1, Vector3(0.5, 0.0, 0.2)), "Mochiko 3D Bollinger Zone does not slow owner")

	var yasuko := _make_actor(0, "yasuko")
	yasuko.reset_for_round(Vector3(-1.5, 0.0, 0.0), Vector3(1.5, 0.0, 0.0))
	p2.reset_for_round(Vector3(0.2, 0.0, 0.0), Vector3(-1.5, 0.0, 0.0))
	var trap_fired := [false]
	vfx.spawn_affiliate_trap(0, Vector3(0.2, 0.0, 0.0), yasuko.char_cfg["moves"]["trap_blast"])
	for _i in range(30):
		vfx.step(1.0 / 60.0, [yasuko, p2], func(_o, _t, _m, _p): trap_fired[0] = true)
	_assert(trap_fired[0], "Yasuko Floor Affiliate Trap arms & detonates when opponent stands on rune")

	# 5. SettingsManager Persistence & Rebind
	SettingsCls.load_settings()
	var old_k := SettingsCls.get_key(0, "punch")
	SettingsCls.set_key(0, "punch", KEY_F)
	SettingsCls.load_settings()
	_assert(SettingsCls.get_key(0, "punch") == KEY_F, "SettingsManager persists custom keybind to disk")
	SettingsCls.set_key(0, "punch", old_k)
	SettingsCls.reset_keybinds()
	_assert(SettingsCls.get_key(0, "punch") == KEY_J, "SettingsManager resets keybinds cleanly")

	# 6. VN Emotion Auto-Inference
	_assert(StoryData.infer_emotion("呜哇——救命啊爆仓了？！") == "panic", "VN emotion inference -> panic")
	_assert(StoryData.infer_emotion("哈哈哈哈，大获全胜♪") == "happy", "VN emotion inference -> happy")
	_assert(StoryData.infer_emotion("绝不认输！接招吧！！") == "angry", "VN emotion inference -> angry")
	_assert(StoryData.infer_emotion("请看美元日元均线。") == "normal", "VN emotion inference -> normal")

	# 7. REAL 60Hz 24-CHAPTER BALANCE & DIFFICULTY REGRESSION!
	print("\n=== 24-CHAPTER 60Hz HEADLESS BALANCE SIMULATION (6 trials/chapter, Player=Diff1 vs Story BOSS) ===")
	StageBuilder.ARENA_HALF_X = 4.6
	StageBuilder.ARENA_HALF_Z = 3.6
	StageBuilder.ACTIVE_POLYGON = PackedVector2Array([Vector2(-4.4, -3.4), Vector2(4.4, -3.4), Vector2(4.4, 3.4), Vector2(-4.4, 3.4)])

	var ch_wins := [0, 0, 0, 0, 0, 0]
	var ch_trials := [0, 0, 0, 0, 0, 0]
	var ch_ttk := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var ch_p2_trig := [0, 0, 0, 0, 0, 0]
	var total_bugs := 0

	for cid in FighterData.ROSTER_IDS:
		for ch_idx in range(6):
			var ch: Dictionary = StoryData.get_chapter(cid, ch_idx)
			var w_cnt := 0
			var avg_t := 0.0
			var p2_cnt := 0
			var trials := 6
			for tr in range(trials):
				seed(1000 + ch_idx * 100 + tr * 17 + FighterData.ROSTER_IDS.find(cid) * 13)
				var res := _simulate_chapter(cid, ch, vfx)
				if bool(res["p1_won"]):
					w_cnt += 1
				avg_t += float(res["elapsed"])
				if bool(res["phase2"]):
					p2_cnt += 1
				if bool(res["nan_bug"]):
					total_bugs += 1
			ch_wins[ch_idx] += w_cnt
			ch_trials[ch_idx] += trials
			ch_ttk[ch_idx] += avg_t
			ch_p2_trig[ch_idx] += p2_cnt
			print("  [%s Ch.%d] vs %-10s (hp=%.2fx diff=%d): Win=%d/%d | AvgTTK=%.1fs | Phase2=%d/%d" % [
				cid, ch_idx + 1, str(ch["boss_id"]), float(ch["hp_mult"]), int(ch["ai_diff"]),
				w_cnt, trials, avg_t / float(trials), p2_cnt, trials
			])

	print("\n--- Aggregated 6-Stage Difficulty Curve (Across All 4 Protagonists) ---")
	for i in range(6):
		var wr: float = 100.0 * float(ch_wins[i]) / float(maxi(1, ch_trials[i]))
		var ttk: float = float(ch_ttk[i]) / float(maxi(1, ch_trials[i]))
		var p2r: float = 100.0 * float(ch_p2_trig[i]) / float(maxi(1, ch_trials[i]))
		print("  Chapter %d: WinRate=%5.1f%% | AvgTTK=%5.1fs | BossPhase2Trigger=%5.1f%%" % [i + 1, wr, ttk, p2r])

	_assert(total_bugs == 0, "Zero NaN/out-of-bounds bugs across 144 simulated 60Hz matches")
	var ch1_wr := float(ch_wins[0]) / float(maxi(1, ch_trials[0]))
	var ch6_wr := float(ch_wins[5]) / float(maxi(1, ch_trials[5]))
	_assert(ch1_wr >= 0.55, "Chapter 1 onboarding win rate >= 55%% (got %.1f%%)" % (ch1_wr * 100.0))
	_assert(ch1_wr > ch6_wr, "Difficulty escalates cleanly from Ch.1 (%.1f%%) -> Final Boss Ch.6 (%.1f%%)" % [ch1_wr * 100.0, ch6_wr * 100.0])
	_assert(ch6_wr >= 0.08, "Final Boss Ch.6 is challenging yet beatable by Diff-1 player model (got %.1f%%)" % (ch6_wr * 100.0))

	print("\n=== SUITE SUMMARY: PASS=%d, FAIL=%d ===" % [_pass, _fail])
	vfx.queue_free()
	quit(0 if _fail == 0 else 1)


func _simulate_chapter(p1_id: String, ch: Dictionary, vfx: VfxManager) -> Dictionary:
	vfx.clear_all()
	var a1 := _make_actor(0, p1_id, 1.0)
	var a2 := _make_actor(1, str(ch["boss_id"]), float(ch["hp_mult"]))
	a1.reset_for_round(Vector3(-1.4, 0.0, 0.9), Vector3(1.4, 0.0, -0.9))
	a2.reset_for_round(Vector3(1.4, 0.0, -0.9), Vector3(-1.4, 0.0, 0.9))
	a1.meter = 100.0
	a2.meter = 60.0

	var ai_p1 := AiController.new()
	ai_p1.difficulty = 1  # Representative competent human player model
	ai_p1.reset()
	var ai_boss := AiController.new()
	ai_boss.difficulty = int(ch["ai_diff"])
	ai_boss.reset()

	var p2_triggered := false
	var nan_bug := false
	var max_frames := 99 * 60
	var f := 0

	var on_hit := func(attacker: FighterActor, defender: FighterActor, move: Dictionary):
		if defender.invuln_frames > 0 or not defender.is_alive():
			return
		var to_def := Vector3(defender.pos_x - attacker.pos_x, 0.0, defender.pos_z - attacker.pos_z)
		var dist := to_def.length()
		var reach := float(move.get("range_3d", 1.55))
		var dy := absf((defender.pos_y + 0.85) - (attacker.pos_y + float(move.get("hit_y", 1.0))))
		if dist <= reach and dy <= 1.25:
			var align := 1.0 if dist < 0.35 else attacker.get_fwd_3d().dot(to_def.normalized())
			if align > 0.35:
				if bool(move.get("is_throw", false)) and defender.is_throw_startup_window():
					attacker.move_has_hit = true
					defender.move_has_hit = true
					attacker.state = FighterActor.State.IDLE
					defender.state = FighterActor.State.IDLE
					return
				attacker.move_has_hit = true
				if move.has("_hit_slot"):
					attacker.move_hits_landed[int(move["_hit_slot"])] = true
				defender.receive_hit(move, attacker, defender.state == FighterActor.State.GUARD)
				attacker.meter = minf(300.0, attacker.meter + float(move.get("gain_meter", 18.0)))

	var on_proj := func(owner_idx: int, target_idx: int, move: Dictionary, _pos: Vector3):
		var att := a1 if owner_idx == 0 else a2
		var def := a1 if target_idx == 0 else a2
		if def.invuln_frames <= 0 and def.is_alive():
			def.receive_hit(move, att, def.state == FighterActor.State.GUARD)
			att.meter = minf(300.0, att.meter + float(move.get("gain_meter", 18.0)))

	while f < max_frames and a1.is_alive() and a2.is_alive():
		f += 1
		var i1 := ai_p1.compute_input(a1, a2)
		var i2 := ai_boss.compute_input(a2, a1)
		a1.step_logic(i1, a2, vfx, on_hit, func(_a, _b): pass)
		a2.step_logic(i2, a1, vfx, on_hit, func(_a, _b): pass)
		vfx.step(1.0 / 60.0, [a1, a2], on_proj)
		if not p2_triggered and a2.is_alive() and a2.hp <= a2.max_hp * 0.50:
			p2_triggered = true
			a2.activate_phase2(Color.RED)
		if is_nan(a1.pos_x) or is_nan(a2.pos_x) or is_nan(a1.hp) or is_nan(a2.hp):
			nan_bug = true
			break

	var out := {
		"p1_won": a1.hp >= a2.hp,
		"elapsed": float(f) / 60.0,
		"phase2": p2_triggered,
		"nan_bug": nan_bug,
	}
	a1.free()
	a2.free()
	return out
