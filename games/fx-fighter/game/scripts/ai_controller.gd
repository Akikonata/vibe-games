extends RefCounted
class_name AiController
## Phase 5 Mature True-3D BOSS & Training Dummy AI Controller (v2.0) for 《格斗！Fx战士！》
## Supports:
##   - High / Mid / Low Mixups (uses low_kick & overhead at Diff >= 1, reactively crouch-guards lows!)
##   - Story BOSS AI with Phase 2 Rage Mode, Gatling combos, throw tech, anti-guard throws, corner escape
##   - Training Dummy modes: CPU_FIGHT, STAND, GUARD_ALL, COUNTER_JAB

enum DummyMode {
	CPU_FIGHT,
	STAND,
	GUARD_ALL,
	COUNTER_JAB,
}

var difficulty: int = 1
var dummy_mode: DummyMode = DummyMode.CPU_FIGHT
var _decision_cd: int = 0
var _desired_vec: Vector3 = Vector3.ZERO
var _guard_hold_frames: int = 0
var _crouch_guard_hold: bool = false
var _combo_queue: Array[String] = []
var _strafe_sign: float = 1.0


func reset() -> void:
	_decision_cd = 16
	_desired_vec = Vector3.ZERO
	_guard_hold_frames = 0
	_crouch_guard_hold = false
	_combo_queue.clear()
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0


func compute_input(self_actor: FighterActor, player: FighterActor) -> Dictionary:
	var inp := {
		"move_vec": Vector3.ZERO,
		"guard": false,
		"crouch_guard": false,
		"dodge": false,
		"jump": false,
		"punch": false,
		"kick": false,
		"low_kick": false,
		"overhead": false,
		"special": false,
		"super": false,
		"throw": false,
		"nanpin": false,
	}

	if dummy_mode == DummyMode.STAND:
		return inp
	if dummy_mode == DummyMode.GUARD_ALL:
		inp["guard"] = true
		if player.state == FighterActor.State.ATTACK and str(player.active_move.get("hit_level", "mid")) == "low":
			inp["crouch_guard"] = true
		return inp
	if dummy_mode == DummyMode.COUNTER_JAB:
		if self_actor.state == FighterActor.State.HITSTUN or self_actor.state == FighterActor.State.GUARD:
			return inp
		var dp := Vector3(player.pos_x - self_actor.pos_x, 0.0, player.pos_z - self_actor.pos_z)
		if dp.length() < 1.65:
			inp["punch"] = true
		else:
			inp["guard"] = true
		return inp

	var p2_boost: bool = self_actor.phase2_active
	var eff_diff: int = clampi(difficulty + (1 if p2_boost else 0), 0, 3)

	var delta_p := Vector3(player.pos_x - self_actor.pos_x, 0.0, player.pos_z - self_actor.pos_z)
	var dist: float = delta_p.length()
	var dir_to_p: Vector3 = delta_p.normalized() if dist > 0.01 else Vector3.FORWARD
	var side_dir: Vector3 = dir_to_p.cross(Vector3.UP).normalized() * _strafe_sign
	var archetype: String = str(self_actor.char_cfg.get("archetype", "shoto"))

	# 1. Wakeup Quick Roll when knocked down
	if self_actor.state == FighterActor.State.KNOCKDOWN and self_actor.stun_frames <= 14:
		var roll_p: float = 0.06 + float(eff_diff) * 0.11
		if randf() < roll_p:
			inp["dodge"] = true
			inp["move_vec"] = side_dir
			return inp

	# 2. Reactive Throw Tech when player grabs close!
	if player.is_throw_startup_window() and dist < 1.65 and self_actor.can_act():
		var tech_table: Array[float] = [0.05, 0.15, 0.30, 0.46]
		if randf() < tech_table[eff_diff] * 0.32:
			inp["throw"] = true
			return inp

	# 3. Reactive Guard (Stand vs Crouch for Low!) or Quickstep Dodge
	var block_table: Array[float] = [0.16, 0.38, 0.58, 0.72]
	var block_prob: float = block_table[eff_diff]
	if _guard_hold_frames > 0:
		_guard_hold_frames -= 1
		inp["guard"] = true
		inp["crouch_guard"] = _crouch_guard_hold
		return inp
	if player.state == FighterActor.State.ATTACK and dist < 2.45 and self_actor.can_act():
		if randf() < block_prob * 0.13:
			if eff_diff >= 1 and randf() < (0.45 if p2_boost else 0.32):
				inp["dodge"] = true
				inp["move_vec"] = side_dir
			else:
				_guard_hold_frames = randi_range(8, 16)
				var p_lvl := str(player.active_move.get("hit_level", "mid"))
				_crouch_guard_hold = (p_lvl == "low" and randf() < (0.35 + float(eff_diff) * 0.15))
				inp["guard"] = true
				inp["crouch_guard"] = _crouch_guard_hold
			return inp

	# 4. Gatling Combo Follow-Up Chain on Hit!
	if self_actor.state == FighterActor.State.ATTACK and self_actor.move_has_hit:
		var cancel_table: Array[float] = [0.18, 0.46, 0.70, 0.84]
		var cancel_prob: float = cancel_table[eff_diff]
		if _combo_queue.size() > 0 and randf() < cancel_prob:
			var act: String = _combo_queue.pop_front()
			inp[act] = true
			return inp
		if self_actor.meter >= 150.0 and dist < 2.8 and randf() < cancel_prob * (0.42 if p2_boost else 0.25):
			inp["super"] = true
			return inp
		if self_actor.can_nanpin_cancel() and eff_diff >= 2 and randf() < cancel_prob * 0.20:
			inp["nanpin"] = true
			return inp

	# 5. Neutral & Offensive Decision Tick
	_decision_cd -= 1
	if _decision_cd <= 0:
		var tmin_table: Array[int] = [26, 15, 10, 7]
		var tmax_table: Array[int] = [42, 26, 17, 12]
		_decision_cd = randi_range(tmin_table[eff_diff], tmax_table[eff_diff])
		if randf() < 0.38:
			_strafe_sign = -_strafe_sign

		# Corner Awareness
		var self_r := Vector2(self_actor.pos_x, self_actor.pos_z).length()
		if self_r > minf(StageBuilder.ARENA_HALF_X, StageBuilder.ARENA_HALF_Z) * 0.82 and randf() < 0.42:
			var to_ctr := Vector3(-self_actor.pos_x, 0.0, -self_actor.pos_z).normalized()
			inp["dodge"] = true
			inp["move_vec"] = (to_ctr + side_dir * 0.6).normalized()
			return inp

		var ideal_dist: float = 1.50
		if archetype == "zoner":
			ideal_dist = 3.15
		elif archetype == "rushdown":
			ideal_dist = 1.25
		elif archetype == "mixup":
			ideal_dist = 1.65

		var aggro_table: Array[float] = [0.30, 0.54, 0.72, 0.86]
		var aggro: float = aggro_table[eff_diff]

		# Anti-Turtle: Throw OR High/Low Mixup when player guards!
		if player.state == FighterActor.State.GUARD and dist < 1.62 and randf() < aggro * 0.58:
			if player.is_crouching_guard and randf() < 0.55:
				inp["overhead"] = true
			elif not player.is_crouching_guard and randf() < 0.48:
				inp["low_kick"] = true
			else:
				inp["throw"] = true
			return inp

		if dist < 1.58 and randf() < aggro:
			var r := randf()
			_combo_queue.clear()
			if self_actor.meter >= 150.0 and r < (0.26 if p2_boost else 0.14):
				inp["super"] = true
			elif r < 0.36:
				inp["punch"] = true
				_combo_queue = ["punch", "kick", "special"]
			elif r < 0.52 and eff_diff >= 1:
				inp["low_kick"] = true
				_combo_queue = ["special"]
			elif r < 0.64 and eff_diff >= 1:
				inp["overhead"] = true
				_combo_queue = ["special"]
			elif r < 0.78:
				inp["throw"] = true
			elif r < 0.90:
				inp["kick"] = true
				_combo_queue = ["special"]
			else:
				inp["special"] = true
			return inp
		elif dist < 2.15 and randf() < aggro * 0.84:
			var r := randf()
			_combo_queue.clear()
			if r < 0.38:
				inp["kick"] = true
				_combo_queue = ["special"]
			elif r < 0.58 and eff_diff >= 1:
				inp["low_kick"] = true
				_combo_queue = ["special"]
			elif r < 0.82:
				inp["special"] = true
			else:
				inp["dodge"] = true
				inp["move_vec"] = (dir_to_p + side_dir * 0.7).normalized()
			return inp
		elif archetype == "zoner" and dist >= 2.2 and randf() < aggro * 0.86:
			if self_actor.meter >= 150.0 and dist < 3.9 and randf() < 0.25:
				inp["super"] = true
			else:
				inp["special"] = true
			return inp
		elif (archetype == "rushdown" or p2_boost) and dist >= 2.0 and dist < 3.6 and randf() < aggro * 0.60:
			inp["special"] = true
			return inp

		if dist > ideal_dist + 0.42:
			_desired_vec = (dir_to_p * 0.85 + side_dir * 0.45).normalized()
		elif dist < ideal_dist - 0.42:
			_desired_vec = (-dir_to_p * 0.75 + side_dir * 0.65).normalized()
		else:
			_desired_vec = side_dir * (0.9 if randf() < 0.78 else 0.0)

	inp["move_vec"] = _desired_vec
	return inp
