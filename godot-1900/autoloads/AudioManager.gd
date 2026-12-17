extends Node
## Tamamen kod ile üretilen ses: arayüz/olay efektleri ve çağa göre değişen döngüsel müzik.
## Harici ses dosyası gerekmez. M tuşu sesi kapatır/açar.

const RATE: int = 22050
## Çağ başına: [kök nota (MIDI), akor dizisi (yarım ton aralıkları), tempo (sn/akor), dalga türü]
const ERA_MUSIC: Array[Dictionary] = [
	{ "root": 57, "chords": [[0, 4, 7], [5, 9, 12], [7, 11, 14], [0, 4, 7]], "beat": 3.2, "wave": "organ" },
	{ "root": 55, "chords": [[0, 3, 7], [8, 12, 15], [5, 8, 12], [7, 10, 14]], "beat": 3.0, "wave": "organ" },
	{ "root": 52, "chords": [[0, 3, 7, 10], [5, 8, 12, 15], [8, 12, 15, 19], [7, 10, 14, 17]], "beat": 3.4, "wave": "pad" },
	{ "root": 50, "chords": [[0, 7, 12, 16], [-3, 4, 9, 12], [-5, 2, 7, 11], [-7, 0, 5, 9]], "beat": 3.6, "wave": "pad" },
]

var muted: bool = false
var _music: AudioStreamPlayer
var _sfx: Dictionary = {}
var _tracks: Array[AudioStreamWAV] = []
var _thread: Thread
var _era: int = -1
var _players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in 6:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -17.0
	add_child(_music)
	_build_sfx()
	Settings.apply_all.call_deferred()
	_thread = Thread.new()
	_thread.start(_build_music)
	get_tree().node_added.connect(_on_node_added)
	GameManager.notification.connect(_on_notification)
	GameManager.month_passed.connect(func(_y: int, _m: int) -> void: _update_era())
	GameManager.game_ended.connect(func(won: bool, _t: String, _x: String) -> void: play("victory" if won else "defeat"))
	MilitaryManager.army_spawned.connect(func(_id: int) -> void: play("march"))
	MilitaryManager.city_captured.connect(func(_c: int, _n: int, _o: int) -> void: play("war"))
	TechManager.tech_researched.connect(func(f: int, _t: String) -> void:
		if f == GameManager.PLAYER_ID:
			play("tech"))


func _exit_tree() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		muted = not muted
		AudioServer.set_bus_mute(0, muted)
		GameManager.notify("Ses: %s" % ("kapalı" if muted else "açık"), "info")


## Ayarlar menüsünden: 0..1 doğrusal ses düzeyleri.
func set_volumes(music: float, sfx: float) -> void:
	_music.volume_db = -17.0 + linear_to_db(maxf(music, 0.0001))
	for p: AudioStreamPlayer in _players:
		p.volume_db = -8.0 + linear_to_db(maxf(sfx, 0.0001))


func play(sfx_name: String) -> void:
	if not _sfx.has(sfx_name):
		return
	for p: AudioStreamPlayer in _players:
		if not p.playing:
			p.stream = _sfx[sfx_name]
			p.play()
			return


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).pressed.connect(func() -> void: play("click"))


func _on_notification(_text: String, level: String) -> void:
	match level:
		"good": play("good")
		"bad": play("bad")
		"warn": play("alert")


func _update_era() -> void:
	var e: int = clampi(TechManager.get_era_index(), 0, ERA_MUSIC.size() - 1)
	if e != _era and _tracks.size() > e:
		_era = e
		_music.stream = _tracks[e]
		_music.play()


func _process(_delta: float) -> void:
	# Müzik iş parçacığı bitince başlat.
	if _era == -1 and _thread and not _thread.is_alive() and _tracks.size() == ERA_MUSIC.size():
		_thread.wait_to_finish()
		_update_era()
		if _era == -1:
			_era = 0
			_music.stream = _tracks[0]
			_music.play()


# --- Sentez ------------------------------------------------------------------------

static func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w: AudioStreamWAV = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


static func _hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


## notes: [[frekans, başlangıç sn, süre, ses, dalga]]
static func _render(notes: Array, length: float) -> PackedFloat32Array:
	var n: int = int(length * RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	for note: Array in notes:
		var f: float = note[0]
		var i0: int = int(float(note[1]) * RATE)
		var cnt: int = int(float(note[2]) * RATE)
		var vol: float = note[3]
		var kind: String = note[4]
		var att: float = 0.02 if kind == "click" else (0.35 if kind == "pad" else 0.08)
		for k: int in cnt:
			var t: float = float(k) / RATE
			var d: float = float(cnt) / RATE
			var env: float = minf(t / att, 1.0) * minf((d - t) / (d * 0.45 if kind != "click" else d), 1.0)
			if kind == "click" or kind == "ping":
				env = minf(t / 0.004, 1.0) * exp(-t * (30.0 if kind == "click" else 7.0))
			var ph: float = TAU * f * t
			var v: float = sin(ph)
			match kind:
				"organ": v = sin(ph) * 0.6 + sin(ph * 2.0) * 0.25 + sin(ph * 3.0) * 0.12
				"pad": v = sin(ph) * 0.6 + sin(ph * 1.005) * 0.4 + sin(ph * 2.0) * 0.1
				"drum": v = sin(TAU * f * exp(-t * 6.0) * 0.3 * (1.0 + t * 0.0) + 0.0) * 1.0
			out[(i0 + k) % n] += v * env * vol
	return out


func _build_sfx() -> void:
	_sfx["click"] = _wav(_render([[880.0, 0.0, 0.06, 0.5, "click"], [1320.0, 0.0, 0.05, 0.25, "click"]], 0.08))
	_sfx["good"] = _wav(_render([[660.0, 0.0, 0.25, 0.4, "ping"], [880.0, 0.09, 0.3, 0.4, "ping"]], 0.45))
	_sfx["bad"] = _wav(_render([[220.0, 0.0, 0.3, 0.5, "ping"], [165.0, 0.12, 0.4, 0.5, "ping"]], 0.6))
	_sfx["alert"] = _wav(_render([[740.0, 0.0, 0.18, 0.4, "ping"], [740.0, 0.2, 0.18, 0.4, "ping"]], 0.45))
	_sfx["tech"] = _wav(_render([[523.0, 0.0, 0.25, 0.35, "ping"], [659.0, 0.1, 0.25, 0.35, "ping"], [784.0, 0.2, 0.35, 0.35, "ping"], [1047.0, 0.3, 0.5, 0.35, "ping"]], 0.9))
	_sfx["march"] = _wav(_render([[110.0, 0.0, 0.2, 0.6, "ping"], [110.0, 0.25, 0.2, 0.5, "ping"], [147.0, 0.5, 0.3, 0.6, "ping"]], 0.85))
	_sfx["war"] = _wav(_render([[70.0, 0.0, 0.5, 0.9, "ping"], [55.0, 0.25, 0.6, 0.9, "ping"], [45.0, 0.55, 0.8, 0.9, "ping"]], 1.4))
	_sfx["victory"] = _wav(_render([[392.0, 0.0, 0.4, 0.4, "organ"], [523.0, 0.35, 0.4, 0.4, "organ"], [659.0, 0.7, 0.4, 0.4, "organ"], [784.0, 1.05, 1.2, 0.45, "organ"]], 2.4))
	_sfx["defeat"] = _wav(_render([[330.0, 0.0, 0.5, 0.4, "organ"], [262.0, 0.5, 0.5, 0.4, "organ"], [196.0, 1.0, 1.4, 0.45, "organ"]], 2.6))


func _build_music() -> void:
	for era: Dictionary in ERA_MUSIC:
		var beat: float = era["beat"]
		var chords: Array = era["chords"]
		var length: float = beat * chords.size()
		var notes: Array = []
		for ci: int in chords.size():
			var start: float = ci * beat
			var chord: Array = chords[ci]
			for semis: int in chord:
				notes.append([_hz(float(era["root"] + semis)), start, beat * 1.05, 0.16, era["wave"]])
			notes.append([_hz(float(era["root"] + int(chord[0]) - 12)), start, beat, 0.22, "pad"])
			# Yavaş arpej
			for ai: int in 4:
				var s: int = chord[ai % chord.size()]
				notes.append([_hz(float(era["root"] + s + 12)), start + ai * beat * 0.25, beat * 0.5, 0.07, "ping"])
		var data: PackedFloat32Array = _render(notes, length)
		var peak: float = 0.01
		for v: float in data:
			peak = maxf(peak, absf(v))
		for i: int in data.size():
			data[i] = data[i] / peak * 0.8
		_tracks.append(_wav(data, true))
