extends Node
# Процедурные звуки без внешних файлов.
# Узел нужно добавить в сцену один раз: add_child(Sfx.new()).
# Дальше из любого места: Sfx.play("shoot")

const SaveData = preload("res://scripts/save_data.gd")

const RATE := 22050
const POOL_SIZE := 10
const BOSS_DEATH_SOUND_PATHS: Array[String] = [
	"res://assets/audio/insect/insect0.ogg",
	"res://assets/audio/insect/insect1.ogg",
	"res://assets/audio/insect/insect2.ogg",
	"res://assets/audio/insect/insect3.ogg",
	"res://assets/audio/insect/insect4.ogg",
	"res://assets/audio/insect/insect5.ogg",
]
# Минимальный интервал между одинаковыми звуками (мс), чтобы не было каши
const COOLDOWNS := {"shoot": 60, "hit": 45, "kill": 50, "gem": 40, "spit": 80}

static var instance = null
static var _streams := {}
static var _boss_death_streams: Array[AudioStreamOggVorbis] = []

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveData.ensure()
	instance = self
	if _streams.is_empty():
		_build_streams()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.volume_db = -5.0
		add_child(p)
		_players.append(p)


func _exit_tree() -> void:
	if instance == self:
		instance = null


static func play(sound: String) -> void:
	if not is_instance_valid(instance):
		return
	instance._play(sound)


func _play(sound: String) -> void:
	if not SaveData.sound_on or not _streams.has(sound):
		return
	var now := Time.get_ticks_msec()
	var gap: int = COOLDOWNS.get(sound, 0)
	if now - int(_last.get(sound, -100000)) < gap:
		return
	_last[sound] = now
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = (
		_boss_death_streams.pick_random()
		if sound == "boss_death" and not _boss_death_streams.is_empty()
		else _streams[sound]
	)
	p.volume_db = -9.0 if sound == "boss_death" else -5.0
	p.pitch_scale = 1.0 if sound == "levelup" else randf_range(0.92, 1.08)
	p.play()


static func _build_streams() -> void:
	_streams["shoot"] = _to_stream(_synth(950.0, 380.0, 0.07, 0.16, 1, 0.1))
	_streams["hit"] = _to_stream(_synth(320.0, 120.0, 0.05, 0.22, 2, 0.6))
	_streams["kill"] = _to_stream(_synth(420.0, 90.0, 0.16, 0.30, 0, 0.35))
	_streams["gem"] = _to_stream(_synth(900.0, 1500.0, 0.07, 0.20, 0, 0.0))
	_streams["hurt"] = _to_stream(_synth(180.0, 55.0, 0.28, 0.40, 2, 0.3))
	_streams["spit"] = _to_stream(_synth(250.0, 520.0, 0.12, 0.20, 2, 0.4))
	_streams["click"] = _to_stream(_synth(700.0, 500.0, 0.04, 0.20, 0, 0.0))
	_streams["gameover"] = _to_stream(_synth(330.0, 50.0, 0.7, 0.40, 2, 0.15))
	var up := PackedFloat32Array()
	up.append_array(_synth(523.0, 523.0, 0.09, 0.22, 1, 0.0))
	up.append_array(_synth(659.0, 659.0, 0.09, 0.22, 1, 0.0))
	up.append_array(_synth(784.0, 784.0, 0.09, 0.22, 1, 0.0))
	up.append_array(_synth(1046.0, 1046.0, 0.2, 0.22, 1, 0.0))
	_streams["levelup"] = _to_stream(up)
	_streams["boss_death"] = _streams["levelup"]

	for path in BOSS_DEATH_SOUND_PATHS:
		var stream := AudioStreamOggVorbis.load_from_file(path)
		if stream == null:
			push_error("Could not load insect sound: %s" % path)
			continue
		_boss_death_streams.append(stream)


# wave: 0 = синус, 1 = квадрат, 2 = пила; noise 0..1 подмешивает шум
static func _synth(f0: float, f1: float, dur: float, vol: float, wave: int, noise: float) -> PackedFloat32Array:
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		phase += lerpf(f0, f1, t) / float(RATE)
		var s := 0.0
		match wave:
			0:
				s = sin(TAU * phase)
			1:
				s = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			_:
				s = 2.0 * fmod(phase, 1.0) - 1.0
		s = s * (1.0 - noise) + randf_range(-1.0, 1.0) * noise
		var env := minf(1.0, float(i) / (float(RATE) * 0.003)) * pow(1.0 - t, 1.6)
		out[i] = s * env * vol
	return out


static func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w
