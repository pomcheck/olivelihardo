extends Node

const SAMPLE_RATE: int = 22050
const VOICES_PER_EFFECT: int = 4
const EFFECT_NAMES: Array[StringName] = [
	&"aggro", &"attack", &"hit", &"respawn",
	&"alert", &"puff", &"teleport", &"pop", &"whoosh", &"slam",
	# Tells der Möbel-Fallen (immer gleich, nie von Deko-Möbeln):
	&"creak", &"click", &"clack", &"whir", &"thump",
	# Spielerfigur: Schritte (zwei Varianten + leise beim Schleichen), Landung, Todes-Stöhnen.
	&"step_a", &"step_b", &"step_soft", &"land", &"grunt",
	# Tells der neuen Fallen: Einkaufswagen, Holz/Glas knackt, Schublade schlägt.
	&"rattle", &"crack", &"thunk",
]
## Anzahl gleichzeitiger 3D-Stimmen für positionale Effekte (play_sfx_at).
const POSITIONAL_VOICES: int = 8
const POSITIONAL_UNIT_SIZE: float = 6.0
const BASE_VOLUME_DB: float = -4.0
const FULL_VOLUME_DISTANCE: float = 6.0
const MAX_HEARING_DISTANCE: float = 38.0
const MUSIC_TRACKS: Array[AudioStream] = [
	preload("res://Goat Simulator Main Theme.mp3"),
	preload("res://Spider-Man The Animated Series (Genesis) Music - Fun House.mp3"),
]

var _effect_players: Dictionary = {}
var _effect_streams: Dictionary = {}
var _positional_players: Array[AudioStreamPlayer3D] = []
var _next_positional: int = 0
var _music_player: AudioStreamPlayer
var _music_track_index: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for effect_name: StringName in EFFECT_NAMES:
		var voices: Array[AudioStreamPlayer] = []
		var effect_stream: AudioStreamWAV = _make_effect(effect_name)
		_effect_streams[effect_name] = effect_stream
		var effect_player: AudioStreamPlayer
		for voice_index: int in range(VOICES_PER_EFFECT):
			effect_player = AudioStreamPlayer.new()
			effect_player.name = "%sVoice%d" % [effect_name, voice_index]
			effect_player.stream = effect_stream
			effect_player.volume_db = BASE_VOLUME_DB
			add_child(effect_player)
			voices.append(effect_player)
		_effect_players[effect_name] = voices

	for voice_index: int in range(POSITIONAL_VOICES):
		var positional: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		positional.name = "PositionalVoice%d" % voice_index
		positional.unit_size = POSITIONAL_UNIT_SIZE
		positional.max_distance = MAX_HEARING_DISTANCE
		positional.volume_db = BASE_VOLUME_DB + 2.0
		add_child(positional)
		_positional_players.append(positional)

	_music_player = AudioStreamPlayer.new()
	_music_player.name = "ShowroomMusic"
	_music_player.volume_db = -9.0
	_music_player.finished.connect(_play_next_music_track)
	add_child(_music_player)
	_play_next_music_track()


func play_sfx(effect_name: StringName) -> void:
	_play_voice(effect_name, BASE_VOLUME_DB)


## Spielt einen Effekt positional an `world_position` (Pool aus AudioStreamPlayer3D):
## Tells kommen hörbar aus der Richtung des Möbels. Ältester Kanal wird notfalls ersetzt.
func play_sfx_at(effect_name: StringName, world_position: Vector3) -> void:
	if not _effect_streams.has(effect_name):
		push_warning("Unknown sound effect: %s" % effect_name)
		return
	var listener_position: Vector3 = _get_listener_position()
	if listener_position != Vector3.INF and listener_position.distance_to(world_position) > MAX_HEARING_DISTANCE:
		return
	var voice: AudioStreamPlayer3D = null
	for candidate: AudioStreamPlayer3D in _positional_players:
		if not candidate.playing:
			voice = candidate
			break
	if voice == null:
		voice = _positional_players[_next_positional]
		_next_positional = (_next_positional + 1) % _positional_players.size()
	voice.stream = _effect_streams[effect_name] as AudioStream
	voice.global_position = world_position
	voice.play()


func _get_listener_position() -> Vector3:
	var viewport: Viewport = get_viewport()
	if viewport != null:
		var camera: Camera3D = viewport.get_camera_3d()
		if camera != null:
			return camera.global_position
	var player_node: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if player_node != null:
		return player_node.global_position
	return Vector3.INF


## Wie play_sfx, aber mit leichter Zufalls-Variation von Tonhöhe/Lautstärke (z. B. Schritte),
## damit sich gleiche Geräusche nicht mechanisch anhören.
func play_sfx_varied(effect_name: StringName, volume_offset_db: float = 0.0, pitch_jitter: float = 0.06) -> void:
	if not _effect_players.has(effect_name):
		push_warning("Unknown sound effect: %s" % effect_name)
		return
	var voices: Array[AudioStreamPlayer] = _effect_players[effect_name]
	var chosen: AudioStreamPlayer = voices[0]
	for effect_player: AudioStreamPlayer in voices:
		if not effect_player.playing:
			chosen = effect_player
			break
	chosen.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	chosen.volume_db = BASE_VOLUME_DB + volume_offset_db + randf_range(-1.5, 0.5)
	chosen.play()


func _play_voice(effect_name: StringName, volume_db: float) -> void:
	if not _effect_players.has(effect_name):
		push_warning("Unknown sound effect: %s" % effect_name)
		return

	var voices: Array[AudioStreamPlayer] = _effect_players[effect_name]
	for effect_player: AudioStreamPlayer in voices:
		if not effect_player.playing:
			effect_player.volume_db = volume_db
			effect_player.play()
			return
	voices[0].volume_db = volume_db
	voices[0].play()


func _play_next_music_track() -> void:
	_music_player.stream = MUSIC_TRACKS[_music_track_index]
	_music_player.play()
	_music_track_index = (_music_track_index + 1) % MUSIC_TRACKS.size()


func _make_effect(effect_name: StringName) -> AudioStreamWAV:
	match effect_name:
		&"step_a":
			return _to_wav(_synth_step(82.0, 1700.0, 1.0, 11))
		&"step_b":
			return _to_wav(_synth_step(70.0, 1400.0, 0.95, 29))
		&"step_soft":
			return _to_wav(_synth_step(65.0, 900.0, 0.45, 47))
		&"land":
			return _to_wav(_synth_land())
		&"grunt":
			return _to_wav(_synth_grunt())
		&"rattle":
			return _to_wav(_synth_rattle())
		&"crack":
			return _to_wav(_synth_crack())
		&"thunk":
			return _to_wav(_synth_thunk())
	var duration: float = _effect_duration(effect_name)
	var frame_count: int = int(SAMPLE_RATE * duration)
	var samples: PackedByteArray = PackedByteArray()
	samples.resize(frame_count * 2)
	var noise_filter_state: float = 0.0
	for frame: int in range(frame_count):
		var time: float = float(frame) / SAMPLE_RATE
		var progress: float = time / duration
		var white_noise: float = randf_range(-1.0, 1.0)
		var sample_value: float = 0.0
		match effect_name:
			&"aggro":
				var aggro_frequency: float = lerpf(230.0, 560.0, progress)
				sample_value = sin(TAU * aggro_frequency * time) * 0.48
				sample_value += sin(TAU * aggro_frequency * 1.5 * time) * 0.2
				sample_value *= pow(1.0 - progress, 2.0)
			&"attack":
				var attack_frequency: float = lerpf(520.0, 95.0, progress)
				sample_value = sin(TAU * attack_frequency * time) * 0.48
				sample_value += randf_range(-0.2, 0.2) * (1.0 - progress)
				sample_value *= pow(1.0 - progress, 2.0)
			&"hit":
				var hit_frequency: float = lerpf(78.0, 95.0, progress)
				sample_value = sin(TAU * hit_frequency * time) * 0.48
				sample_value += randf_range(-0.2, 0.2) * (1.0 - progress)
				sample_value *= pow(1.0 - progress, 2.0)
			&"respawn":
				var respawn_frequency: float = lerpf(390.0, 880.0, progress)
				sample_value = sin(TAU * respawn_frequency * time) * 0.48
				sample_value *= pow(1.0 - progress, 2.0)
			&"alert":
				# Short rattling "?" blip: rising chirp, then a lower answer blip.
				var blip_time: float = fposmod(time, 0.11)
				var blip_progress: float = blip_time / 0.11
				var chirp: float = 520.0 + 700.0 * blip_progress + (140.0 if time > 0.11 else 0.0)
				var rattle: float = 0.65 + 0.35 * signf(sin(TAU * 62.0 * time))
				sample_value = sin(TAU * chirp * time) * 0.4 * rattle * (1.0 - blip_progress * 0.6)
				sample_value *= pow(1.0 - progress, 1.2)
			&"puff":
				# Soft cushion "fump": low thump plus a muffled noise burst.
				var puff_cutoff: float = lerpf(0.5, 0.06, minf(progress * 2.5, 1.0))
				noise_filter_state += (white_noise - noise_filter_state) * puff_cutoff
				var thump: float = sin(TAU * lerpf(150.0, 55.0, progress) * time) * 0.45 * exp(-progress * 9.0)
				var puff_attack: float = minf(time / 0.012, 1.0)
				sample_value = (noise_filter_state * 1.5 * exp(-progress * 5.0) + thump) * puff_attack
			&"teleport":
				# Downward magical sweep with vibrato, sparkle noise and a pop.
				var sweep: float = 1500.0 * exp(-3.2 * progress) + 180.0
				var vibrato: float = sin(TAU * 11.0 * time) * 0.06
				var swell: float = sqrt(maxf(sin(PI * progress), 0.0))
				noise_filter_state += (white_noise - noise_filter_state) * 0.25
				sample_value = sin(TAU * sweep * time * (1.0 + vibrato)) * 0.36 * swell
				sample_value += sin(TAU * sweep * 2.01 * time) * 0.12 * swell
				sample_value += noise_filter_state * 0.35 * exp(-progress * 7.0)
			&"pop":
				var pop_frequency: float = lerpf(1100.0, 280.0, minf(progress * 3.0, 1.0))
				sample_value = sin(TAU * pop_frequency * time) * 0.55 * exp(-progress * 8.0)
			&"whoosh":
				var whoosh_cutoff: float = lerpf(0.04, 0.4, sin(PI * progress))
				noise_filter_state += (white_noise - noise_filter_state) * whoosh_cutoff
				sample_value = noise_filter_state * 1.6 * sin(PI * progress)
			&"slam":
				var slam_frequency: float = lerpf(110.0, 38.0, minf(progress * 2.0, 1.0))
				noise_filter_state += (white_noise - noise_filter_state) * 0.3
				sample_value = sin(TAU * slam_frequency * time) * 0.7 * exp(-progress * 6.0)
				sample_value += noise_filter_state * 0.6 * exp(-progress * 14.0)
			&"creak":
				# Holz-/Federknarzen: tiefes, ruckelndes Sägezahn-Kratzen mit Tonhöhen-Drift.
				var creak_frequency: float = 95.0 + 40.0 * sin(TAU * 3.0 * time)
				var saw: float = fposmod(creak_frequency * time, 1.0) * 2.0 - 1.0
				var judder: float = 0.5 + 0.5 * signf(sin(TAU * 23.0 * time))
				noise_filter_state += (white_noise - noise_filter_state) * 0.2
				sample_value = (saw * 0.35 + noise_filter_state * 0.25) * judder
				sample_value *= sin(PI * progress)
			&"click":
				# Leises Hebel-Klicken: zwei kurze, helle Impulse.
				var click_time: float = fposmod(time, 0.07)
				sample_value = sin(TAU * 2400.0 * time) * 0.35 * exp(-click_time * 160.0)
				sample_value += white_noise * 0.15 * exp(-click_time * 220.0)
				sample_value *= 1.0 if time < 0.14 else 0.0
			&"clack":
				# Metall-Klack des Klappstuhls: kurzer, hohler Doppelschlag.
				var clack_time: float = fposmod(time, 0.09)
				sample_value = sin(TAU * 820.0 * time) * 0.45 * exp(-clack_time * 70.0)
				sample_value += sin(TAU * 1310.0 * time) * 0.2 * exp(-clack_time * 90.0)
				sample_value *= 1.0 if time < 0.18 else 0.0
			&"whir":
				# Hochdrehendes Surren (Hocker kommt auf Touren).
				var whir_frequency: float = lerpf(120.0, 520.0, progress * progress)
				var whir_phase: float = TAU * whir_frequency * time
				sample_value = (sin(whir_phase) * 0.3 + sin(whir_phase * 2.0) * 0.15) * (0.6 + 0.4 * sin(TAU * 30.0 * time))
				sample_value *= minf(progress * 4.0, 1.0) * (1.0 - progress * 0.3)
			&"thump":
				# Dumpfer Mörser-Abschuss: tiefer Schlag + gedämpftes Rauschen.
				noise_filter_state += (white_noise - noise_filter_state) * 0.08
				sample_value = sin(TAU * lerpf(90.0, 45.0, progress) * time) * 0.8 * exp(-progress * 7.0)
				sample_value += noise_filter_state * 1.2 * exp(-progress * 10.0)
			_:
				sample_value = sin(TAU * 180.0 * time) * 0.48 * pow(1.0 - progress, 2.0)
		sample_value = clampf(sample_value, -1.0, 1.0)
		samples.encode_s16(frame * 2, int(sample_value * 32767.0))

	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = samples
	return stream


# ---------------------------------------------------------------- Spieler-Geräusche

func _to_wav(buffer: PackedFloat32Array) -> AudioStreamWAV:
	var samples: PackedByteArray = PackedByteArray()
	samples.resize(buffer.size() * 2)
	for frame: int in range(buffer.size()):
		samples.encode_s16(frame * 2, int(clampf(buffer[frame], -1.0, 1.0) * 32767.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = samples
	return stream


## Turnschuh auf Fliesen: kurzer, weicher Absatz-"Tock" plus ein Hauch Reibegeräusch.
func _synth_step(thump_hz: float, scuff_cutoff: float, level: float, seed_value: int) -> PackedFloat32Array:
	var rng_local: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_local.seed = seed_value
	var count: int = int(SAMPLE_RATE * 0.12)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var low: float = 0.0
	var band_low: float = 0.0
	var high_coeff: float = 1.0 - exp(-TAU * scuff_cutoff / SAMPLE_RATE)
	var low_coeff: float = 1.0 - exp(-TAU * 250.0 / SAMPLE_RATE)
	var phase: float = 0.0
	for frame: int in range(count):
		var time: float = float(frame) / SAMPLE_RATE
		phase += TAU * thump_hz * (1.0 - time * 2.5) / SAMPLE_RATE
		var thump: float = sin(phase) * exp(-time * 38.0) * 0.55
		var noise: float = rng_local.randf_range(-1.0, 1.0)
		low += (noise - low) * high_coeff
		band_low += (low - band_low) * low_coeff
		var scuff: float = (low - band_low) * exp(-time * 55.0) * minf(time * 400.0, 1.0) * 0.6
		out[frame] = (thump + scuff) * level * 0.5
	return out


## Einkaufswagen: schnelles metallisches Klappern (kurze, hohe Impulse mit leichtem Klingen).
func _synth_rattle() -> PackedFloat32Array:
	var rng_local: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_local.seed = 71
	var duration: float = 0.6
	var count: int = int(SAMPLE_RATE * duration)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var next_hit: float = 0.0
	var hit_time: float = -1.0
	var ring_hz: float = 2200.0
	for frame: int in range(count):
		var time: float = float(frame) / SAMPLE_RATE
		if time >= next_hit:
			hit_time = time
			next_hit = time + rng_local.randf_range(0.025, 0.05)
			ring_hz = rng_local.randf_range(1700.0, 3100.0)
		var since: float = time - hit_time
		var ping: float = sin(TAU * ring_hz * since) * exp(-since * 90.0)
		var click: float = rng_local.randf_range(-1.0, 1.0) * exp(-since * 400.0)
		var envelope: float = minf(time * 30.0, 1.0) * (1.0 - time / duration)
		out[frame] = (ping * 0.35 + click * 0.3) * envelope
	return out


## Knacken (Holz/Kabel reisst): ein scharfer Knall mit kurzem Splittern danach.
func _synth_crack() -> PackedFloat32Array:
	var rng_local: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_local.seed = 113
	var count: int = int(SAMPLE_RATE * 0.35)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var band: float = 0.0
	for frame: int in range(count):
		var time: float = float(frame) / SAMPLE_RATE
		var noise: float = rng_local.randf_range(-1.0, 1.0)
		band += (noise - band) * 0.55
		var snap: float = (noise - band) * exp(-time * 70.0)
		var splinter: float = 0.0
		if time > 0.04 and rng_local.randf() < 0.012:
			splinter = rng_local.randf_range(-1.0, 1.0)
		out[frame] = (snap * 0.8 + splinter * 0.5 * exp(-time * 8.0) + sin(TAU * 140.0 * time) * exp(-time * 30.0) * 0.3) * 0.6
	return out


## Schublade schlägt auf: kurzer, hölzerner Doppelschlag.
func _synth_thunk() -> PackedFloat32Array:
	var count: int = int(SAMPLE_RATE * 0.2)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var phase: float = 0.0
	for frame: int in range(count):
		var time: float = float(frame) / SAMPLE_RATE
		phase += TAU * lerpf(210.0, 120.0, time / 0.2) / SAMPLE_RATE
		var knock: float = sin(phase) * (exp(-time * 45.0) + 0.6 * exp(-maxf(time - 0.06, 0.0) * 50.0) * float(time > 0.06))
		out[frame] = (knock + sin(phase * 3.1) * exp(-time * 70.0) * 0.3) * 0.5
	return out


## Landung nach einem Sprung: tieferer, dumpfer Aufprall.
func _synth_land() -> PackedFloat32Array:
	var count: int = int(SAMPLE_RATE * 0.22)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var low: float = 0.0
	var phase: float = 0.0
	for frame: int in range(count):
		var time: float = float(frame) / SAMPLE_RATE
		phase += TAU * lerpf(72.0, 42.0, time / 0.22) / SAMPLE_RATE
		low += (randf_range(-1.0, 1.0) - low) * 0.12
		out[frame] = (sin(phase) * exp(-time * 16.0) * 0.7 + low * exp(-time * 30.0) * 0.5) * 0.55
	return out


## Kurzes, gepresstes Stöhnen ("Ugh"): Stimmband-Pulse mit fallender Tonhöhe, gefiltert durch
## die Formanten des Vokals "uh" (Vokaltrakt), dazu etwas Atemrauschen.
func _synth_grunt() -> PackedFloat32Array:
	var duration: float = 0.55
	var count: int = int(SAMPLE_RATE * duration)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var formants: Array = [[640.0, 90.0, 1.0], [1080.0, 120.0, 0.55], [2450.0, 170.0, 0.18]]
	var states: Array = []
	for formant: Array in formants:
		var radius: float = exp(-PI * (formant[1] as float) / SAMPLE_RATE)
		var theta: float = TAU * (formant[0] as float) / SAMPLE_RATE
		states.append({"a1": 2.0 * radius * cos(theta), "a2": -radius * radius, "gain": (formant[2] as float) * (1.0 - radius), "y1": 0.0, "y2": 0.0})
	var phase: float = 0.0
	var peak: float = 0.0001
	for frame: int in range(count):
		var time: float = float(frame) / SAMPLE_RATE
		var progress: float = time / duration
		# Tonhöhe: kurzer Anstieg (Anstrengung), dann Abfall; leichtes Zittern = rauere Stimme.
		var pitch: float = lerpf(150.0, 88.0, pow(progress, 0.7)) * (1.0 + 0.04 * sin(TAU * 7.0 * time)) + randf_range(-2.0, 2.0)
		phase = fposmod(phase + pitch / SAMPLE_RATE, 1.0)
		var glottal: float = (1.0 - phase * 2.0) if phase < 0.6 else -0.2 # stumpfer Sägezahn-Puls
		var breath: float = randf_range(-1.0, 1.0) * (0.25 + 0.35 * progress)
		var envelope: float = minf(time / 0.025, 1.0) * pow(1.0 - progress, 1.6) * (0.85 + 0.15 * sin(TAU * 31.0 * time))
		var source: float = (glottal * (1.0 - 0.5 * progress) + breath) * envelope
		var voiced: float = 0.0
		for state: Dictionary in states:
			var y: float = (state["gain"] as float) * source + (state["a1"] as float) * (state["y1"] as float) + (state["a2"] as float) * (state["y2"] as float)
			state["y2"] = state["y1"]
			state["y1"] = y
			voiced += y
		out[frame] = voiced
		peak = maxf(peak, absf(voiced))
	for frame: int in range(count):
		out[frame] = out[frame] / peak * 0.8
	return out


func _effect_duration(effect_name: StringName) -> float:
	match effect_name:
		&"aggro":
			return 0.42
		&"attack":
			return 0.28
		&"hit":
			return 0.34
		&"respawn":
			return 0.48
		&"alert":
			return 0.24
		&"puff":
			return 0.32
		&"teleport":
			return 0.55
		&"pop":
			return 0.14
		&"whoosh":
			return 0.3
		&"slam":
			return 0.38
		&"creak":
			return 0.45
		&"click":
			return 0.16
		&"clack":
			return 0.2
		&"whir":
			return 0.55
		&"thump":
			return 0.3
	return 0.18
