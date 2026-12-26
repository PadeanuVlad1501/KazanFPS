extends Node3D
## Visual diagnostic, not actual gameplay. Only exercises the test-only probe.

@onready var service: BootstrapMockCombatService = $MockCombatService
@onready var output: Label = $CanvasLayer/Panel/Margin/VBox/Output
@onready var button: Button = $CanvasLayer/Panel/Margin/VBox/RunProbe
var probe: BootstrapProbeWeapon
var ctx: BootstrapMockWeaponContext


func _ready() -> void:
	ctx = BootstrapMockWeaponContext.new()
	ctx.combat = service
	ctx.projectile_parent = self
	ctx.raycast_fixture = {"target_id": 2, "position": Vector3(0, 1, -3), "collider": null, "normal": Vector3.BACK}
	probe = BootstrapProbeWeapon.new()
	add_child(probe)
	button.pressed.connect(_run_probe)
	_run_probe()


func _run_probe() -> void:
	probe.reset_for_spawn()
	probe.equip(ctx)
	service.accepted_damage.clear()
	ctx.attack_reports = 0
	var f := InputFrame.new()
	f.primary_pressed = true
	probe.step_input(f, 1.0 / 60.0)
	probe.unequip()
	var catalog := WeaponCatalog.new()
	var slots: PackedStringArray = []
	for slot in range(1, 5):
		var instance := catalog.instantiate_weapon(slot)
		if instance == null:
			slots.append("%d: invalid" % slot)
			continue
		slots.append("%d: %s (%s)" % [slot, instance.weapon_id, "placeholder" if instance is NullWeapon else "scene"])
		instance.free()
	output.text = "Contract probe (mock, not combat)\nAttack reports: %d | Damage requests accepted by mock: %d\nRemaining probe rounds: %d\n\n%s" % [ctx.attack_reports, service.accepted_damage.size(), probe.ammo, "\n".join(slots)]
