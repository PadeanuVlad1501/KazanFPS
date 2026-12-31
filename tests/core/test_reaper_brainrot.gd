extends RefCounted

var _checks: int = 0
var _failures: Array[String] = []

func run(tree: SceneTree) -> Dictionary:
	var catalog := WeaponCatalog.new()
	_check(catalog.get_weapon_id(1) == &"reaper", "Catalog identifies the scythe as reaper in slot 1")
	var game := KazanLocalGame.new()
	tree.root.add_child(game)
	game.settings.use_graybox_fixture = true
	game.settings.respawn_delay = 1.0
	game.settings.spawn_protection = 0.0
	game.settings.kill_limit = 5
	game.join_device(10)
	game.join_device(11)
	game.loadouts[1] = 1
	_check(not game.brainrot_check.button_pressed, "Lobby toggle defaults off")
	if _check(game.start_match(), "Two-player match starts with the toggle off"):
		_check(_overlay(game, 1) == null and _overlay(game, 2) == null, "Disabled setting installs no overlays")
		game._return_lobby()
	game.brainrot_check.button_pressed = true
	game.join_device(12)
	game.join_device(13)
	if _check(game.start_match(), "Four-player match starts with the toggle on"):
		_test_match(game)
	game.free()
	return {"checks": _checks, "failures": _failures}

func _test_match(game: KazanLocalGame) -> void:
	var first := _overlay(game, 1)
	var second := _overlay(game, 2)
	var third := _overlay(game, 3)
	var fourth := _overlay(game, 4)
	if not _check(first != null and second != null and third != null and fourth != null, "One overlay per occupied tile"):
		return
	var p1 := game.match_node.players[1]
	var p2 := game.match_node.players[2]
	_check(first.get_parent() == game.views.cameras[1].get_viewport().get_parent().get_parent()
		and second.get_parent() == game.views.cameras[2].get_viewport().get_parent().get_parent(),
		"Each overlay shares the tile of the corresponding SubViewport")
	first.set_anchors_preset(Control.PRESET_TOP_LEFT)
	first.size = Vector2(640, 359)
	var bounds := Rect2(Vector2.ZERO, first.size)
	_check(bounds.encloses(first.equip_banner.get_rect()) and bounds.encloses(first.death_banner.get_rect()),
		"Both text panels fit inside a four-player tile after its first layout")
	_check(first.equip_banner.visible and first.equip_banner.text == "ATENȚIE: SLĂBICIUNE RISING ⚠", "Initial Reaper loadout shows the exact warning")
	_check(_quiet(second) and _quiet(third) and _quiet(fourth), "Initial equip is isolated to P1")
	first._process(1.75)
	_check(first.equip_banner.visible, "Equip warning remains visible before two seconds")
	_check(not p1.inventory.try_switch(1), "Selecting the equipped slot is a no-op")
	first._process(0.25)
	_check(_quiet(first), "Equip warning expires at two seconds and a no-op did not restart it")

	_check(p1.inventory.try_switch(2), "P1 can switch away from Reaper")
	_check(not p1.inventory.try_switch(1) and _quiet(first), "Cooldown rejection leaves warning hidden")
	p1.inventory.tick(60.0)
	_check(p1.inventory.try_switch(1) and first.equip_banner.visible, "A later successful Reaper equip triggers a fresh warning")
	_check(p2.inventory.force_equip(1) and second.equip_banner.visible, "Another player gets their own warning on a shop-style equip")
	first._process(2.0)
	_check(_quiet(first) and second.equip_banner.visible, "One player's timer does not advance another player's warning")
	p2.inventory.force_equip(2)
	second._process(2.0)
	_check(_kill(game, 2, 1, &"reaper") and _quiet(second), "A Reaper kill does not trigger the overlay on a victim using another weapon")

	_check(_kill(game, 1, 3, &"chimera"), "Reaper user dies from a different weapon")
	_check(first.death_banner.visible and first.death_banner.text == "SLAB SLAB SLAB SLAB — LMAO LMAO LMAO LMAO",
		"Reaper death shows the exact text regardless of the attacker's weapon")
	_check(_quiet(second) and _quiet(third) and _quiet(fourth), "Death overlay only affects the Reaper user's tile")
	_check(is_zero_approx(first.death_banner.modulate.a), "Death overlay starts transparent")
	first._process(0.06)
	_check(is_equal_approx(first.death_banner.modulate.a, 0.5), "Death overlay fades in")
	first._process(0.94)
	_check(is_equal_approx(first.death_banner.modulate.a, 1.0), "Death overlay holds steady")
	p1.respawn(p1.global_transform, 0.0)
	_check(first.equip_banner.visible and first.death_banner.visible, "A short respawn triggers a fresh equip without cutting the death effect short")
	first._process(0.375)
	_check(is_equal_approx(first.death_banner.modulate.a, 0.5), "Death overlay fades out near the end")
	first._process(0.125)
	_check(not first.death_banner.visible and first.equip_banner.visible, "Death effect expires at 1.5 seconds and the spawn warning continues")
	first._process(1.5)
	_check(_quiet(first), "Respawn warning also expires")

	game.match_node.rules.scores[3] = 4
	_check(_kill(game, 1, 3, &"chimera") and game.ended, "A Reaper death can still end the match normally")
	game._rematch()
	var fresh := _overlay(game, 1)
	_check(fresh != null and fresh != first and not first.is_inside_tree(), "Rematch uses a fresh overlay tree")
	if fresh != null:
		_check(fresh.equip_banner.visible and not fresh.death_banner.visible, "Rematch shows only the new initial equip warning")
	game._return_lobby()
	_check(game.views == null and game.lobby.visible and game.brainrot_check.button_pressed, "Returning to the lobby removes effects and retains the selected toggle")
	game.brainrot_check.button_pressed = false
	if _check(game.start_match(), "Match restarts after disabling the lobby toggle"):
		_check(_overlay(game, 1) == null, "Disabling the toggle removes the effect for the next match")

func _overlay(game: KazanLocalGame, slot: int) -> ReaperBrainrotHud:
	if game.views == null or not game.views.huds.has(slot):
		return null
	return game.views.huds[slot].get_parent().get_node_or_null("ReaperBrainrotHud") as ReaperBrainrotHud

func _quiet(overlay: ReaperBrainrotHud) -> bool:
	return not overlay.equip_banner.visible and not overlay.death_banner.visible

func _kill(game: KazanLocalGame, victim: int, attacker: int, weapon_id: StringName) -> bool:
	var hit := DamageEvent.new()
	hit.amount = 200.0
	hit.source_id = attacker
	hit.weapon_id = weapon_id
	return game.match_node.combat.try_apply_damage(victim, hit)

func _check(condition: bool, description: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(description)
	return condition
