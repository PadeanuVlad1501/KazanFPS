class_name LargeMapMaterials
extends RefCounted
## Original 64x64 procedural retro textures and shared opaque materials for
## Freight District and Ballistic District. Generated once on map creation;
## nearest-filtered with mipmaps, no external textures, no custom shaders.

const TILE_SIZE: int = 64

const FREIGHT_PALETTE := {
	&"asphalt": Color(0.20, 0.21, 0.23),
	&"dirt_gravel": Color(0.46, 0.39, 0.30),
	&"concrete_yard": Color(0.50, 0.49, 0.45),
	&"brick_red": Color(0.56, 0.24, 0.19),
	&"corrugated_blue": Color(0.26, 0.39, 0.49),
	&"silo_cream": Color(0.73, 0.70, 0.61),
	&"timber": Color(0.52, 0.36, 0.22),
	&"rail_steel": Color(0.24, 0.27, 0.30),
	&"boxcar_rust": Color(0.64, 0.32, 0.16),
	&"boxcar_olive": Color(0.31, 0.39, 0.27),
	&"hazard_yellow": Color(0.90, 0.68, 0.16),
	&"roof_slate": Color(0.26, 0.25, 0.27),
	&"lamp_warm": Color(1.0, 0.72, 0.32),
	&"lamp_signal": Color(0.34, 0.96, 0.56),
}

const BALLISTIC_PALETTE := {
	&"plaza_stone": Color(0.76, 0.75, 0.71),
	&"street_slate": Color(0.32, 0.35, 0.39),
	&"facade_ivory": Color(0.84, 0.83, 0.79),
	&"facade_charcoal": Color(0.19, 0.22, 0.26),
	&"glass_tint": Color(0.22, 0.45, 0.55),
	&"team1_cobalt": Color(0.18, 0.46, 0.86),
	&"team2_coral": Color(0.88, 0.31, 0.24),
	&"neutral_gold": Color(0.84, 0.63, 0.20),
	&"shop_mint": Color(0.36, 0.66, 0.59),
	&"shop_ochre": Color(0.74, 0.50, 0.31),
	&"wallrun_cyan": Color(0.16, 0.78, 0.88),
	&"balcony_deck": Color(0.56, 0.60, 0.64),
	&"planter_foliage": Color(0.22, 0.49, 0.26),
	&"lamp_sky": Color(0.84, 0.96, 1.0),
}


static func build_freight() -> Dictionary[StringName, StandardMaterial3D]:
	return _build_palette(FREIGHT_PALETTE, [&"lamp_warm", &"lamp_signal"], 1101)


static func build_ballistic() -> Dictionary[StringName, StandardMaterial3D]:
	return _build_palette(BALLISTIC_PALETTE, [&"lamp_sky"], 2201)


static func _build_palette(
	palette: Dictionary,
	unshaded_keys: Array[StringName],
	seed_base: int
) -> Dictionary[StringName, StandardMaterial3D]:
	var result: Dictionary[StringName, StandardMaterial3D] = {}
	var index := 0
	for key: StringName in palette:
		var mat := StandardMaterial3D.new()
		mat.resource_name = String(key)
		mat.roughness = 0.92
		mat.metallic = 0.0
		var color: Color = palette[key]
		if key in unshaded_keys:
			mat.albedo_color = color
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		else:
			mat.albedo_texture = _tile(key, color, seed_base + index * 17)
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
			mat.texture_repeat = true
		result[key] = mat
		index += 1
	return result


static func _tile(kind: StringName, color: Color, seed_value: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var img := Image.create_empty(TILE_SIZE, TILE_SIZE, false, Image.FORMAT_RGBA8)
	for y in range(TILE_SIZE):
		for x in range(TILE_SIZE):
			var value := color * rng.randf_range(0.93, 1.07)
			match kind:
				&"asphalt", &"street_slate":
					value = color * rng.randf_range(0.88, 1.10)
					if y == 31 or y == 32:
						if x % 16 < 10:
							value = color.lightened(0.10)
				&"dirt_gravel":
					value = color * rng.randf_range(0.84, 1.15)
					if (x * 7 + y * 13) % 29 == 0:
						value = color.darkened(0.24)
				&"concrete_yard", &"plaza_stone":
					if x <= 1 or y <= 1 or x == 32 or y == 32:
						value = color.darkened(0.22)
					elif x == 2 or y == 2 or x == 33 or y == 33:
						value = color.lightened(0.06)
				&"brick_red":
					var row := y / 8
					var offset := (row % 2) * 8
					if y % 8 == 0 or (x + offset) % 16 == 0:
						value = Color(0.60, 0.56, 0.50)
					else:
						var brick_var := float(((row * 13 + (x + offset) / 16 * 7) % 5) - 2) * 0.035
						value = color.lightened(brick_var) if brick_var >= 0.0 else color.darkened(-brick_var)
				&"corrugated_blue", &"roof_slate", &"boxcar_rust", &"boxcar_olive":
					var rib := x % 8
					if rib == 0 or rib == 1:
						value = color.darkened(0.28)
					elif rib == 2 or rib == 3:
						value = color.lightened(0.10)
					if y <= 1 or y == 32:
						value = color.darkened(0.24)
				&"silo_cream", &"facade_ivory", &"shop_mint", &"shop_ochre":
					if y % 16 == 0:
						value = color.darkened(0.18)
					elif y % 16 == 1:
						value = color.lightened(0.06)
					if x == 0:
						value = color.darkened(0.12)
				&"timber":
					if y % 16 == 0:
						value = color.darkened(0.36)
					elif (x + y * 3) % 11 == 0:
						value = color.darkened(0.10)
				&"rail_steel", &"facade_charcoal", &"balcony_deck":
					if x <= 1 or y <= 1:
						value = color.darkened(0.32)
					elif x == 2 or y == 2:
						value = color.lightened(0.10)
					if kind == &"balcony_deck" and x % 8 == 0 and y % 8 < 5:
						value = color.darkened(0.16)
				&"hazard_yellow":
					if posmod(x + y, 24) < 12:
						value = Color(0.12, 0.13, 0.14)
				&"glass_tint":
					if x <= 2 or y <= 2 or x == 32 or y == 32:
						value = Color(0.15, 0.18, 0.22)
					elif posmod(x - y, 32) < 4:
						value = color.lightened(0.22)
				&"team1_cobalt", &"team2_coral", &"neutral_gold":
					if y <= 3 or y >= 60:
						value = color.lightened(0.20)
					elif y == 31 or y == 32:
						value = color.darkened(0.20)
				&"wallrun_cyan":
					# High-contrast horizontal chevron track so wallrun panels are unmistakable.
					var chevron := posmod(x + absi(y - 32), 24)
					if y < 5 or y > 58:
						value = Color(0.13, 0.17, 0.22)
					elif chevron < 6:
						value = Color(0.75, 0.98, 1.0)
					elif chevron < 10:
						value = color.darkened(0.22)
				&"planter_foliage":
					value = color * rng.randf_range(0.78, 1.22)
					if (x * 5 + y * 9) % 17 == 0:
						value = color.lightened(0.22)
			value.a = 1.0
			img.set_pixel(x, y, value)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
