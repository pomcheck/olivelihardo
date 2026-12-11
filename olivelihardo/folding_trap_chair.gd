extends "res://furniture_enemy.gd"
class_name FoldingTrapChair
## Klappstuhl-Falle (VORBEIKOMMEN): steht unauffällig zwischen identischen Klappstühlen.
## Kleiner Trigger direkt davor -> leises "Klack" (Tell), dann schnappt er wie eine
## Klemme zu (Sitz klappt hoch + kurzer Satz nach vorne). Schaden NUR im kurzen
## Zuschnapp-Fenster. Danach bleibt er zu und klappt langsam wieder auf.

## Reichweite des Zuschnappens ab Stuhlmitte nach vorne (m).
@export var lunge_radius: float = 1.2
## Wie weit der Stuhl beim Schnappen nach vorne springt (m, nur optisch).
@export var lunge_distance: float = 0.5
## Dauer des Zuschnappens = Schadensfenster (s).
@export var snap_time: float = 0.12
## So lange bleibt er zugeklappt (s).
@export var shut_time: float = 1.6
## Dauer des langsamen Aufklappens (s).
@export var reopen_time: float = 1.2


func _init() -> void:
	tell_duration = 0.4 # "Klack" (0.35–0.5 s)
	trigger_size = Vector3(1.4, 2.0, 1.2)
	trigger_offset = Vector3(0.0, 1.0, -0.9)


func _default_visual() -> Array:
	return [&"prop_folding_chair", [Color(0.62, 0.16, 0.12)]]


func _setup() -> void:
	give_up_time = snap_time + 0.05
	cooldown_time = shut_time + reopen_time


func _on_wake() -> void:
	play_sfx(&"clack")


func _tell_process(_delta: float, t: float) -> void:
	# Ganz leichtes Zucken – nur ein Hauch, das Klacken ist der eigentliche Tell.
	visual_root.transform = _home_visual_transform
	visual_root.rotation.x = sin(t * 45.0) * 0.025


func _on_attack_start() -> void:
	super._on_attack_start()
	play_sfx(&"slam")


func _attack_process(_delta: float, t: float) -> void:
	_set_snap(clampf(t / snap_time, 0.0, 1.0))
	if t <= snap_time:
		_dangerous = true
		var front: Vector3 = home_global_transform() * Vector3(0.0, 0.0, -lunge_radius * 0.5)
		if player_within(front, lunge_radius * 0.5 + 0.35, 1.8):
			_try_hit_player()
	else:
		finish_attack()


func finish_attack() -> void:
	_enter(State.COOLDOWN) # bleibt zugeklappt


func _cooldown_process(_delta: float, t: float) -> bool:
	if t < shut_time:
		_set_snap(1.0)
		return false
	var progress: float = clampf((t - shut_time) / reopen_time, 0.0, 1.0)
	_set_snap(1.0 - ease(progress, 0.5))
	return progress >= 1.0


## amount 0 = offen (Builder-Pose), 1 = zugeschnappt: nach vorne gesprungen und geklappt.
func _set_snap(amount: float) -> void:
	visual_root.transform = _home_visual_transform
	visual_root.position += Vector3(0.0, 0.25 * amount, -lunge_distance * amount)
	visual_root.rotation.x = -1.25 * amount
	visual_root.scale = Vector3(1.0, 1.0 - 0.35 * amount, 1.0)


func _reset_custom() -> void:
	_set_snap(0.0)
	visual_root.transform = _home_visual_transform
