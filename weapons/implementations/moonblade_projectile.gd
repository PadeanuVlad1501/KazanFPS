class_name MoonbladeProjectile
extends Node3D
## Delayed shared-world attack. No reference to the launching WeaponContext.
## Match owns the projectile parent and clears it on finish/rematch.

var source_id: int
var direction: Vector3
var damage: float
var speed: float
var remaining: float
var service: CombatService
var spent: bool = false


func configure(owner_id: int, forward: Vector3, amount: float, velocity: float, lifetime: float, combat: CombatService) -> void:
	source_id = owner_id
	direction = forward.normalized()
	damage = amount
	speed = velocity
	remaining = lifetime
	service = combat


func _ready() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.16
	mesh.height = 0.32
	mesh.radial_segments = 8
	mesh.rings = 3
	var body := ArsenalEffect._mesh(self, mesh, Color(1.0, 0.75, 0.25))
	body.scale = Vector3(1.0, 1.0, 2.8)
	var tail := CylinderMesh.new()
	tail.top_radius = 0.13
	tail.bottom_radius = 0.015
	tail.height = 0.72
	tail.radial_segments = 6
	tail.rings = 0
	var streak := ArsenalEffect._mesh(self, tail, Color(0.52, 0.86, 1.0))
	streak.rotation.x = -PI / 2.0
	streak.position.z = 0.43
	if not direction.is_zero_approx():
		# Local orientation only; launch position is set by the weapon.
		var up := Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
		basis = Basis.looking_at(direction, up)


func _physics_process(delta: float) -> void:
	if spent:
		return
	if not is_instance_valid(service) or direction.is_zero_approx() or remaining <= 0.0:
		_finish()
		return
	var step := minf(delta, remaining)
	var start := global_position
	var end := start + direction * speed * step
	remaining -= step
	var excluded: Array[RID] = []
	# Re-query the same segment after excluding shooter collision(s), not after
	# jumping forward; any geometry directly behind the shooter still blocks.
	for i in range(16):
		var query := PhysicsRayQueryParameters3D.create(start, end, 0xffffffff, excluded)
		query.collide_with_bodies = true
		query.collide_with_areas = true
		query.hit_from_inside = true
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			global_position = end
			if remaining <= 0.0:
				_finish()
			return
		var collider: Object = hit.get("collider")
		var target := service.resolve_target_id(collider)
		if target == source_id:
			excluded.append(hit["rid"])
			continue
		_impact(target, hit["position"])
		return
	# Fail closed on pathological chains of owner shapes.
	_finish()


func _impact(target: int, point: Vector3) -> void:
	if spent:
		return
	# Geometry or denied player hits consume the bolt; no friendly/wall penetration.
	_finish()
	if target > 0 and target != source_id and is_instance_valid(service):
		var event := DamageEvent.new()
		event.source_id = source_id
		event.weapon_id = &"moonblade"
		event.amount = damage
		event.hit_position = point
		service.try_apply_damage(target, event)
	ArsenalEffect.burst(get_parent() as Node3D, point, Color(1.0, 0.75, 0.22), 0.25)


func _finish() -> void:
	spent = true
	queue_free()
