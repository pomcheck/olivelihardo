extends Node

const SAMPLE_RATE: int = 22050
const VOICES_PER_EFFECT: int = 4
const EFFECT_NAMES: Array[StringName] = [
	&"aggro", &"attack", &"hit", &"respawn",
	&"alert", &"puff", &"teleport", &"pop", &"whoosh", &"slam",
	# Tells der Möbel-Fallen (immer gleich, nie von Deko-Möbeln):
	&"creak", &"click", &"clack", &"whir", &"thump",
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
