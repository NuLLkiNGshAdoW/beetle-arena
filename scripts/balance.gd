extends RefCounted

const SPAWN_BASE_INTERVAL := 1.45
const SPAWN_MIN_INTERVAL := 0.34
const BOSS_INTERVAL_MINUTES := 2.0
const HAZARD_INTERVAL_SECONDS := 28.0
const SWARM_START_MINUTES := 2.5
const MAX_HP_SCALE := 3.5
const MAX_SPAWN_BATCH := 4

const XP_NORMAL := 10
const XP_FAST := 12
const XP_SHOOTER := 18
const XP_ARMORED := 25
const XP_TANK := 28
const XP_BOSS := 140

const COIN_NORMAL := 1
const COIN_BOSS := 11


static func get_enemy_hp_scale(minutes: float) -> float:
	var scale := 1.0 + maxf(0.0, minutes) * 0.22
	return minf(MAX_HP_SCALE, scale)


static func get_spawn_interval(minutes: float) -> float:
	var interval := maxf(SPAWN_MIN_INTERVAL, SPAWN_BASE_INTERVAL - minutes * 0.20)
	return interval


static func get_spawn_batch(minutes: float) -> int:
	var batch := 1 + int(floor(minutes / 1.8))
	return mini(MAX_SPAWN_BATCH, maxi(1, batch))


static func get_enemy_coin_reward(xp_value: int) -> int:
	if xp_value >= XP_BOSS:
		return COIN_BOSS
	return COIN_NORMAL
