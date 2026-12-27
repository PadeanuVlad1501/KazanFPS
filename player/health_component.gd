class_name HealthComponent
extends Node
signal health_changed(base_hp: float, bonus_hp: float)
signal died(victim_id: int, source_id: int, weapon_id: StringName)

@export var max_base_hp: float = 100.0
@export var regeneration_delay: float = 5.0
@export var regeneration_rate: float = 15.0
var player_id: int = 0
var base_hp: float = 100.0
var bonus_hp: float = 0.0
var bonus_capacity: float = 0.0
var alive: bool = true
var damage_age: float = 0.0
# Monotonic actual damage for presentation; not affected by heal or modifier removal.
var damage_taken_total: float = 0.0
var protection_remaining: float = 0.0
var poison_remaining: float = 0.0
var poison_dps: float = 0.0
var poison_source: int = 0
var poison_weapon: StringName = &""

func replace_modifiers(modifiers: WeaponModifiers) -> void:
	bonus_capacity = maxf(0.0, modifiers.bonus_health)
	bonus_hp = bonus_capacity if alive else 0.0
	health_changed.emit(base_hp, bonus_hp)

func reset_for_spawn(modifiers: WeaponModifiers, protection: float) -> void:
	alive = true
	base_hp = max_base_hp
	bonus_capacity = maxf(0.0, modifiers.bonus_health)
	bonus_hp = bonus_capacity
	damage_age = 0.0
	protection_remaining = maxf(0.0, protection)
	poison_remaining = 0.0
	poison_dps = 0.0
	poison_source = 0
	poison_weapon = &""
	health_changed.emit(base_hp, bonus_hp)

func end_protection() -> void:
	protection_remaining = 0.0

func receive(hit: DamageEvent) -> bool:
	if not alive or protection_remaining > 0.0 or hit == null or not is_finite(hit.amount) or hit.amount <= 0.0:
		return false
	_apply(hit.amount, hit.source_id, hit.weapon_id)
	if alive and is_finite(hit.poison_duration) and is_finite(hit.poison_dps) and hit.poison_duration > 0.0 and hit.poison_dps > 0.0:
		poison_remaining = hit.poison_duration
		poison_dps = hit.poison_dps
		poison_source = hit.source_id
		poison_weapon = hit.weapon_id
	return true

func _apply(amount: float, source_id: int, weapon_id: StringName) -> void:
	if not alive:
		return
	var before := base_hp + bonus_hp
	var from_bonus := minf(bonus_hp, amount)
	bonus_hp -= from_bonus
	base_hp = maxf(0.0, base_hp - (amount - from_bonus))
	damage_taken_total += maxf(0.0, before - base_hp - bonus_hp)
	damage_age = 0.0
	health_changed.emit(base_hp, bonus_hp)
	if base_hp <= 0.0:
		alive = false
		poison_remaining = 0.0
		died.emit(player_id, source_id, weapon_id)

func environmental_death() -> void:
	if alive:
		_apply(base_hp + bonus_hp, 0, &"environment")

func tick(delta: float) -> void:
	if not alive or delta <= 0.0:
		return
	protection_remaining = maxf(0.0, protection_remaining - delta)
	if poison_remaining > 0.0:
		var dt := minf(delta, poison_remaining)
		poison_remaining -= dt
		_apply(poison_dps * dt, poison_source, poison_weapon)
		damage_age = 0.0
		return
	var previous_age := damage_age
	damage_age += delta
	if damage_age >= regeneration_delay and (base_hp < max_base_hp or bonus_hp < bonus_capacity):
		var regen_dt := minf(delta, maxf(0.0, damage_age - maxf(previous_age, regeneration_delay)))
		var healing := regeneration_rate * regen_dt
		var base_fill := minf(max_base_hp - base_hp, healing)
		base_hp += base_fill
		bonus_hp = minf(bonus_capacity, bonus_hp + healing - base_fill)
		health_changed.emit(base_hp, bonus_hp)
