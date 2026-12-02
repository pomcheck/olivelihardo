extends Area3D
## Notausgang: löst einmalig aus, sobald der Spieler die Zone betritt.

signal reached(player: Node3D)

var _triggered: bool = false


func _ready() -> void:
	add_to_group("exit_zone")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _triggered or not body.is_in_group("player"):
		return
	_triggered = true
	reached.emit(body)
