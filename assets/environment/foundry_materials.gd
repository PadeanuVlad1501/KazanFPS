class_name FoundryMaterials
extends RefCounted
## Original 32/64 px procedural paint/steel tiles. Generated once on map creation,
## no per-frame processing, external textures, or custom shaders.

const TILE_SIZE: int = 64
const COLORS := {
	&"concrete": Color(0.30, 0.34, 0.36),
	&"steel": Color(0.28, 0.34, 0.38),
	&"dark": Color(0.14, 0.19, 0.22),
	&"grate": Color(0.34, 0.40, 0.43),
	&"rust": Color(0.54, 0.30, 0.18),
	&"teal": Color(0.20, 0.43, 0.47),
	&"hazard": Color(0.91, 0.61, 0.18),
	&"silver": Color(0.51, 0.58, 0.59),
	&"amber_lamp": Color(1.0, 0.56, 0.19),
	&"cyan_lamp": Color(0.33, 0.95, 1.0),
	&"furnace": Color(1.0, 0.30, 0.08),
}


static func build() -> Dictionary[StringName, StandardMaterial3D]:
	var result: Dictionary[StringName, StandardMaterial3D] = {}
	var index := 0
	for key: StringName in COLORS:
		var mat := StandardMaterial3D.new()
		mat.resource_name = String(key)
		mat.roughness = 0.94
		mat.metallic = 0.0
		if key in [&"amber_lamp", &"cyan_lamp", &"furnace"]:
			mat.albedo_color = COLORS[key]
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		else:
			mat.albedo_texture = _tile(key, COLORS[key], 401 + index)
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
			var value := color * rng.randf_range(0.91, 1.09)
			match kind:
				&"concrete":
					if x <= 1 or y <= 1:
						value = color.darkened(0.30)
					elif x == 2 or y == 2:
						value = color.lightened(0.06)
				&"steel", &"rust", &"teal", &"silver", &"dark":
					if x <= 1 or y <= 1:
						value = color.darkened(0.40)
					elif x == 2 or y == 2:
						value = color.lightened(0.10)
					var bolt_x := mini(absi(x - 5), absi(x - 58))
					var bolt_y := mini(absi(y - 5), absi(y - 58))
					if bolt_x + bolt_y <= 2:
						value = color.lightened(0.27)
				&"grate":
					# Painted, opaque steel tread pattern, not transparent costly grating.
					if x % 8 <= 1 and y % 16 < 13:
						value = color.darkened(0.45)
					elif x % 8 == 2 and y % 16 < 13:
						value = color.lightened(0.13)
				&"hazard":
					if posmod(x + y, 32) < 16:
						value = Color(0.10, 0.13, 0.15)
			value.a = 1.0
			img.set_pixel(x, y, value)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
