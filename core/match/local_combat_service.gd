class_name LocalCombatService
extends CombatService
## Match-lifetime authoritative validation. Source may be dead for launched projectiles.
var players: Dictionary[int, KazanPlayer] = {}
var rules: MatchRules
var accepting_damage: bool = false

func resolve_target_id(collider: Object) -> int:
	if collider is KazanPlayer:
		return (collider as KazanPlayer).slot_id
	return 0

func is_enemy(source_id: int, target_id: int) -> bool:
	if source_id == target_id or not players.has(source_id) or not players.has(target_id):
		return false
	return rules.settings.mode == MatchSettings.Mode.FFA or players[source_id].team_id != players[target_id].team_id

func can_target(source_id: int, target_id: int) -> bool:
	if not accepting_damage or rules == null or not rules.active or source_id == target_id or not players.has(source_id) or not players.has(target_id):
		return false
	var target := players[target_id]
	if not target.health.alive or target.health.protection_remaining > 0.0:
		return false
	return is_enemy(source_id, target_id) or rules.settings.friendly_fire

func try_apply_damage(target_id: int, hit: DamageEvent) -> bool:
	if hit == null or not can_target(hit.source_id, target_id):
		return false
	var accepted := players[target_id].health.receive(hit)
	if accepted and players[hit.source_id].health.alive:
		players[hit.source_id].hit_marker_left = 0.15
	return accepted

func ray_from(owner: KazanPlayer, origin: Vector3, direction: Vector3, distance: float) -> Dictionary:
	if not is_instance_valid(owner) or not owner.is_inside_tree() or distance <= 0.0 or direction.is_zero_approx():
		return {}
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction.normalized() * distance, 3, [owner.get_rid()])
	query.hit_from_inside = true
	var hit := owner.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		hit["target_id"] = resolve_target_id(hit.get("collider"))
	return hit

func visible_target(owner: KazanPlayer, target: KazanPlayer, origin: Vector3) -> bool:
	var point := target.global_position + Vector3.UP * (0.65 if target.crouched else 1.15)
	var diff := point - origin
	if diff.is_zero_approx():
		return false
	var hit := ray_from(owner, origin, diff, diff.length() + 0.12)
	return not hit.is_empty() and int(hit.get("target_id", 0)) == target.slot_id

func melee_query(owner: KazanPlayer, origin: Vector3, forward: Vector3, range_m: float, half_angle_deg: float) -> Array[int]:
	var result: Array[int] = []
	if forward.is_zero_approx():
		return result
	for id in players:
		if not can_target(owner.slot_id, id):
			continue
		var player := players[id]
		var diff := player.global_position + Vector3.UP * (0.65 if player.crouched else 1.15) - origin
		if diff.length() <= range_m and not diff.is_zero_approx() and forward.normalized().dot(diff.normalized()) >= cos(deg_to_rad(half_angle_deg)) and visible_target(owner, player, origin):
			result.append(id)
	return result

func aim_factor(owner: KazanPlayer, strength: float) -> float:
	if strength <= 0.0 or not accepting_damage or not owner.health.alive:
		return 1.0
	var origin := owner.aim.global_position
	var forward := -owner.aim.global_basis.z
	# A reticle already intersecting an exposed opponent counts even if the body
	# center is outside the assist cone (e.g. aiming at upper torso).
	var direct := ray_from(owner, origin, forward, 25.0)
	var direct_id := int(direct.get("target_id", 0))
	if is_enemy(owner.slot_id, direct_id) and players[direct_id].health.alive:
		return 1.0 - clampf(strength, 0.0, 1.0)
	for id in players:
		if not is_enemy(owner.slot_id, id) or not players[id].health.alive:
			continue
		var target := players[id]
		var diff := target.global_position + Vector3.UP * (0.65 if target.crouched else 1.15) - origin
		if not diff.is_zero_approx() and diff.length() <= 25.0 and forward.dot(diff.normalized()) >= cos(deg_to_rad(5.0)) and visible_target(owner, target, origin):
			return 1.0 - clampf(strength, 0.0, 1.0)
	return 1.0
