extends Area3D

@export var checkpoint_name: String = "Checkpoint"

var _pole: MeshInstance3D
var _flag: MeshInstance3D
var _flag_material: StandardMaterial3D
var _active_tween: Tween


func _ready() -> void:
	add_to_group("checkpoints")
	body_entered.connect(_on_body_entered)
	_create_flag()
	_start_idle_animation()


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player") or not body.has_method("set_checkpoint"):
		return

	body.call("set_checkpoint", global_position + Vector3.UP * 0.15, checkpoint_name)


func _create_flag() -> void:
	var pole_material := StandardMaterial3D.new()
	pole_material.albedo_color = Color(0.16, 0.14, 0.11, 1.0)
	pole_material.metallic = 0.25

	_flag_material = StandardMaterial3D.new()
	_flag_material.albedo_color = Color(0.88, 0.08, 0.05, 1.0)
	_flag_material.roughness = 0.8

	_pole = MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.045
	pole_mesh.bottom_radius = 0.045
	pole_mesh.height = 2.2
	_pole.mesh = pole_mesh
	_pole.material_override = pole_material
	_pole.position = Vector3(0.0, 1.1, 0.0)
	add_child(_pole)

	_flag = MeshInstance3D.new()
	var flag_mesh := BoxMesh.new()
	flag_mesh.size = Vector3(0.9, 0.55, 0.04)
	_flag.mesh = flag_mesh
	_flag.material_override = _flag_material
	_flag.position = Vector3(0.48, 1.78, 0.0)
	_flag.rotation.z = -0.08
	add_child(_flag)


func _start_idle_animation() -> void:
	var idle_tween := create_tween().set_loops()
	idle_tween.tween_property(_flag, "rotation:z", 0.08, 0.55)
	idle_tween.tween_property(_flag, "rotation:z", -0.08, 0.55)


func set_active(is_active: bool) -> void:
	_flag_material.albedo_color = (
		Color(0.25, 0.82, 0.42, 1.0)
		if is_active
		else Color(0.88, 0.08, 0.05, 1.0)
	)
	if _active_tween != null and _active_tween.is_running():
		_active_tween.kill()
	_active_tween = create_tween()
	var pulse_scale: Vector3 = Vector3(1.35, 1.35, 1.35) if is_active else Vector3.ONE
	_active_tween.tween_property(_flag, "scale", pulse_scale, 0.18)
	_active_tween.tween_property(_flag, "scale", Vector3.ONE, 0.28)