class_name BallisticDecoy
extends Node3D
## Primitive copy of the owner's body that runs straight ahead. Purely visual:
## no collider, so it never blocks movement or shots and is never a scoring
## target. Lives in the shared projectile/world container (cleared each round).

const LINGER_AFTER_STOP: float = 0.6
var owner_id: int = 0
var direction: Vector3 = Vector3.FORWARD
var speed: float = 7.0
var remaining: float = 5.0
var stopped: bool = false
var vertical_speed: float = 0.0
var body: Node3D
var _age: float = 0.0


func configure(source_id: int, source_visual: Node3D, forward: Vector3, run_speed: float, lifetime: float) -> void:
	owner_id = source_id
	direction = forward if not forward.is_zero_approx() else Vector3.FORWARD
	speed = maxf(0.0, run_speed)
	remaining = maxf(0.05, lifetime)
	if is_instance_valid(source_visual):
		body = source_visual.duplicate() as Node3D
		body.visible = true
		body.rotation = Vector3.ZERO
		body.scale = Vector3.ONE
		body.position = Vector3.ZERO
		_world_visible(body)
		add_child(body)


static func _world_visible(node: Node) -> void:
	# Layer 1 = world: every camera (including opponents) can see the decoy.
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = 1
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).transparency = 0.0
	for child in node.get_children():
		_world_visible(child)


func _physics_process(delta: float) -> void:
	remaining -= delta
	_age += delta
	if remaining <= 0.0 or global_position.y < -10.0:
		queue_free()
		return
	if stopped:
		return
	var space := get_world_3d().direct_space_state
	var chest := global_position + Vector3.UP * 1.0
	var step := direction * speed * delta
	var probe := PhysicsRayQueryParameters3D.create(chest, chest + direction * (step.length() + 0.45), 1)
	if not space.intersect_ray(probe).is_empty():
		stopped = true
		remaining = minf(remaining, LINGER_AFTER_STOP)
		return
	global_position += step
	var down := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.6, global_position + Vector3.DOWN * 1.5, 1)
	var floor_hit := space.intersect_ray(down)
	if floor_hit.is_empty():
		vertical_speed -= 22.0 * delta
		global_position.y += vertical_speed * delta
	else:
		vertical_speed = 0.0
		global_position.y = (floor_hit["position"] as Vector3).y
	if is_instance_valid(body):
		# Cheap run bob so it reads as a moving operator rather than a statue.
		body.position.y = absf(sin(_age * 11.0)) * 0.08
