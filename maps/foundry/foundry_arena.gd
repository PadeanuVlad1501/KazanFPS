class_name FoundryArena
extends MatchArena
## Original 60 x 45 m industrial arena. Floor coordinates are meters, Y is up.
## All solids have aligned visible geometry and collision on the world layer.

const WIDTH: float = 60.0
const DEPTH: float = 45.0
const GALLERY_Y: float = 3.0
const GANTRY_Y: float = 4.8
const WALL_Y: float = 9.0
var geometry: FoundryGeometry
var markers: Array[Marker3D] = []
# Authored dual-use route data: the test verifies the actual capsule clearance,
# supporting surfaces and both directions along these waypoints.
var routes: Dictionary[String, PackedVector3Array] = {}
var spawn_routes: Array[PackedVector3Array] = []


func _ready() -> void:
	geometry = FoundryGeometry.new()
	geometry.name = "Geometry"
	add_child(geometry)
	geometry.begin()
	_shell()
	_galleries()
	_gantry()
	_machinery()
	_industrial_details()
	_spawn_pockets()
	_lighting()
	geometry.finish()


func _box(id: String, at: Vector3, size: Vector3, mat: StringName, solid: bool = true) -> void:
	geometry.box(id, at, size, mat, solid)


func _shell() -> void:
	_box("Slab", Vector3(0, -0.5, 0), Vector3(WIDTH, 1, DEPTH), &"concrete")
	_box("NorthWall", Vector3(0, WALL_Y / 2, -DEPTH / 2), Vector3(WIDTH, WALL_Y, 0.6), &"steel")
	_box("SouthWall", Vector3(0, WALL_Y / 2, DEPTH / 2), Vector3(WIDTH, WALL_Y, 0.6), &"steel")
	_box("WestWall", Vector3(-WIDTH / 2, WALL_Y / 2, 0), Vector3(0.6, WALL_Y, DEPTH), &"steel")
	_box("EastWall", Vector3(WIDTH / 2, WALL_Y / 2, 0), Vector3(0.6, WALL_Y, DEPTH), &"steel")
	# Facade cladding, high beams, switches and wall fixtures: shallow visual
	# details flush to the wall's colliding surface.
	for sx in [-1, 1]:
		var color: StringName = &"rust" if sx < 0 else &"teal"
		var lamp: StringName = &"amber_lamp" if sx < 0 else &"cyan_lamp"
		for z in [-17.0, -9.0, 0.0, 9.0, 17.0]:
			_box("WallRib", Vector3(sx * 29.56, 4.5, z), Vector3(.25, 9, .55), &"dark")
			_box("WallPanel", Vector3(sx * 29.66, 3.0, z + 2.0), Vector3(.10, 3.9, 3.2), color, false)
			_box("WallLamp", Vector3(sx * 29.57, 6.8, z), Vector3(.11, .26, 2.2), lamp, false)
		_box("WallSkirt", Vector3(sx * 29.65, .42, 0), Vector3(.12, .8, 44), &"dark", false)
	for sz in [-1, 1]:
		for x in [-24.0, -16.0, -8.0, 0.0, 8.0, 16.0, 24.0]:
			_box("EndWallRib", Vector3(x, 4.5, sz * 22.06), Vector3(.5, 9, .25), &"dark")
			_box("EndWallLight", Vector3(x + 2, 6.8, sz * 22.08), Vector3(2.4, .26, .12), &"amber_lamp" if x < 0 else &"cyan_lamp", false)
		_box("EndSkirt", Vector3(0, .42, sz * 22.15), Vector3(59, .8, .12), &"dark", false)
	# Distinct industrial roofline. Beams are above all reachable routes.
	for z in [-11.0, 11.0]:
		_box("OverheadIBeam", Vector3(0, 8.7, z), Vector3(59, .45, .35), &"dark")
		_box("BeamFlangeTop", Vector3(0, 8.94, z), Vector3(59, .12, .78), &"silver")
		_box("BeamFlangeBottom", Vector3(0, 8.46, z), Vector3(59, .12, .78), &"silver")
	# Perimeter circulation is unobstructed; recessed-looking flat stripe guides.
	for sx in [-1, 1]:
		_box("LaneStripe", Vector3(sx * 27.8, .012, 0), Vector3(.13, .02, 39), &"hazard", false)
	for sz in [-1, 1]:
		_box("LaneStripe", Vector3(0, .012, sz * 20.7), Vector3(54, .02, .13), &"hazard", false)
	routes["north_loop"] = PackedVector3Array([Vector3(-26, 0, -19.5), Vector3(0, 0, -19.5), Vector3(26, 0, -19.5)])
	routes["south_loop"] = PackedVector3Array([Vector3(-26, 0, 19.5), Vector3(0, 0, 19.5), Vector3(26, 0, 19.5)])
	routes["west_loop"] = PackedVector3Array([Vector3(-26, 0, -19.5), Vector3(-26, 0, 19.5)])
	routes["east_loop"] = PackedVector3Array([Vector3(26, 0, -19.5), Vector3(26, 0, 19.5)])


func _galleries() -> void:
	for sx in [-1, 1]:
		var name_side := "West" if sx < 0 else "East"
		var color: StringName = &"rust" if sx < 0 else &"teal"
		var lamp: StringName = &"amber_lamp" if sx < 0 else &"cyan_lamp"
		var x: float = sx * 17.0
		# 7 x 9 m terrace with open undercroft. Rails leave both ramp mouths
		# and the central connector entrance fully open.
		_box(name_side + "Gallery", Vector3(x, GALLERY_Y - .24, 0), Vector3(7, .48, 9), &"grate")
		for dx in [-2.9, 2.9]:
			for z in [-3.6, 3.6]:
				_box("GalleryColumn", Vector3(x + dx, 1.26, z), Vector3(.55, 2.52, .55), &"dark")
		_box("OuterRail", Vector3(x + sx * 3.42, GALLERY_Y + .35, 0), Vector3(.16, .7, 9), color)
		_box("OuterRailCap", Vector3(x + sx * 3.42, GALLERY_Y + .72, 0), Vector3(.18, .06, 9), &"hazard", false)
		for sz in [-1, 1]:
			_box("InnerRail", Vector3(x - sx * 3.42, GALLERY_Y + .35, sz * 3.45), Vector3(.16, .7, 2.1), color)
			_box("GalleryFaceStrip", Vector3(x + sx * 3.52, GALLERY_Y - .22, sz * 2.2), Vector3(.04, .16, 2.8), lamp, false)
			var start := Vector3(x, 0, sz * 13.5)
			var end := Vector3(x, GALLERY_Y, sz * 4.5)
			geometry.ramp(name_side + ("NorthRamp" if sz < 0 else "SouthRamp"), start, end, 7.0, &"grate", true)
			_ramp_rails(start, end, 7.0, color)
			routes[name_side.to_lower() + ("_north_ramp" if sz < 0 else "_south_ramp")] = PackedVector3Array([
				Vector3(x, 0, sz * 19.5), start, end, Vector3(x, GALLERY_Y, 0),
			])
			# Visual hazard strip on the flat approach, no physical seam.
			_box("RampThreshold", start + Vector3(0, .012, sz * .45), Vector3(6.6, .02, .28), &"hazard", false)
		_label(name_side + " sign", Vector3(x + sx * 12.52, 5.9, 0), Vector3(-sx, 0, 0), "01  CASTING" if sx < 0 else "02  COOLING", Color(1.0, .67, .28) if sx < 0 else Color(.43, .95, 1.0))
		# Two lateral undercroft exits and the inner/outer ground loop links.
		routes[name_side.to_lower() + "_undercroft"] = PackedVector3Array([Vector3(sx * 25.8, 0, 0), Vector3(x, 0, 0), Vector3(sx * 10, 0, 0)])


func _gantry() -> void:
	_box("CentralControlDeck", Vector3(0, GANTRY_Y - .23, 0), Vector3(15, .46, 4.8), &"grate")
	for sz in [-1, 1]:
		_box("GantryGuard", Vector3(0, GANTRY_Y + .35, sz * 2.32), Vector3(15, .7, .16), &"dark")
		_box("GantryEdgeLamp", Vector3(0, GANTRY_Y - .18, sz * 2.42), Vector3(14.8, .11, .04), &"amber_lamp", false)
	for sx in [-1, 1]:
		var lower := Vector3(sx * 13.5, GALLERY_Y, 0)
		var upper := Vector3(sx * 7.5, GANTRY_Y, 0)
		geometry.ramp("GantryConnector", lower, upper, 4.8, &"grate")
		_ramp_rails(lower, upper, 4.8, &"dark")
		routes[("west" if sx < 0 else "east") + "_gantry"] = PackedVector3Array([Vector3(sx * 17.0, GALLERY_Y, 0), lower, upper, Vector3(sx * 4.8, GANTRY_Y, 0)])
		# Staggered low consoles provide elevated cover without closing the path.
		_box("ControlConsole", Vector3(sx * 2.8, GANTRY_Y + .56, sx * 1.42), Vector3(2.0, 1.12, 1.2), &"steel")
		_box("ConsoleDisplay", Vector3(sx * 2.8, GANTRY_Y + .83, sx * .806), Vector3(1.35, .29, .025), &"cyan_lamp", false)
	routes["gantry_crossing"] = PackedVector3Array([Vector3(-4.8, GANTRY_Y, 0), Vector3(0, GANTRY_Y, 0), Vector3(4.8, GANTRY_Y, 0)])


func _ramp_rails(start: Vector3, end: Vector3, width: float, material: StringName) -> void:
	var forward := Vector3(end.x - start.x, 0, end.z - start.z).normalized()
	var side := Vector3(-forward.z, 0, forward.x) * (width * .5 - .12)
	for sign_side in [-1, 1]:
		var offset: Vector3 = side * float(sign_side) + Vector3.UP * .66
		geometry.ramp("RampGuard", start + offset, end + offset, .20, material, false, .66)


func _machinery() -> void:
	# A solid furnace supports the gantry. Its hot seam is painted geometry,
	# not a damage surface or a real light source.
	geometry.cylinder("FurnaceBase", Vector3(0, .38, 0), 3.7, .76, &"dark", true, 10)
	geometry.cylinder("FurnaceCore", Vector3(0, 2.45, 0), 3.1, 4.13, &"rust", true, 10)
	geometry.cylinder("FurnaceRing", Vector3(0, 3.12, 0), 3.13, .30, &"dark", false, 10)
	geometry.cylinder("FurnaceGlow", Vector3(0, 2.82, 0), 3.14, .16, &"furnace", false, 10)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var x: float = sx * 6.6
			var z: float = sz * 7.5
			_box("PressBase", Vector3(x, .36, z), Vector3(3.2, .72, 3.0), &"dark")
			_box("PressHousing", Vector3(x, 1.47, z), Vector3(2.9, 2.2, 2.7), &"steel")
			_box("PressCasing", Vector3(x, 1.60, z + sz * 1.36), Vector3(2.55, 1.75, .03), &"teal" if sx > 0 else &"rust", false)
			_box("PressWarning", Vector3(x, 1.0, z - sz * 1.365), Vector3(2.62, .2, .035), &"hazard", false)
			geometry.cylinder("PressCap", Vector3(x, 2.86, z), .74, .6, &"silver")
			# A short low cover block creates nearby melee bends, with a clear
			# 4+ m exit to either side and open long sightlines at the rim.
			_box("IngotStack", Vector3(sx * 10.1, .75, sz * 12.9), Vector3(2.9, 1.5, 2.6), &"rust" if sx < 0 else &"teal")
			_box("IngotBand", Vector3(sx * 10.1, 1.515, sz * 12.9), Vector3(2.7, .03, .55), &"hazard", false)
	# Two uninterrupted inner longitudinal lanes (far enough apart to flank).
	for sx in [-1, 1]:
		routes[("west" if sx < 0 else "east") + "_inner_lane"] = PackedVector3Array([Vector3(sx * 8.8, 0, -19.5), Vector3(sx * 8.8, 0, -15.1), Vector3(sx * 12.2, 0, -15.1), Vector3(sx * 12.2, 0, -10.0), Vector3(sx * 10.5, 0, -5.0), Vector3(sx * 10, 0, 0), Vector3(sx * 10.5, 0, 5.0), Vector3(sx * 12.2, 0, 10.0), Vector3(sx * 12.2, 0, 15.1), Vector3(sx * 8.8, 0, 15.1), Vector3(sx * 8.8, 0, 19.5)])
	# Mid cross lanes bypass the furnace on its north and south.
	for sz in [-1, 1]:
		routes["mid_" + ("north" if sz < 0 else "south")] = PackedVector3Array([Vector3(-10.5, 0, sz * 4.4), Vector3(0, 0, sz * 4.4), Vector3(10.5, 0, sz * 4.4)])



func _industrial_details() -> void:
	# Round storage vessels break up the end halls and make the industrial
	# silhouettes legible from a distance. Each has a solid octagonal hull.
	for sx in [-1, 1]:
		var color: StringName = &"rust" if sx < 0 else &"teal"
		var lamp: StringName = &"amber_lamp" if sx < 0 else &"cyan_lamp"
		for sz in [-1, 1]:
			var x: float = sx * 5.2
			var z: float = sz * 16.3
			geometry.cylinder("VesselFoot", Vector3(x, .18, z), 1.48, .36, &"dark")
			geometry.cylinder("StorageVessel", Vector3(x, 1.49, z), 1.25, 2.26, color)
			geometry.cylinder("VesselShoulder", Vector3(x, 2.68, z), 1.12, .22, &"dark")
			geometry.cylinder("VesselValve", Vector3(x, 2.94, z), .42, .30, &"silver")
			geometry.cylinder("VesselBand", Vector3(x, 1.85, z), 1.27, .16, lamp, false)
			# Flush floor navigation stripe marks the approach without a raised
			# invisible bump. The neutral gray ground remains easy to read.
			_box("VesselHazard", Vector3(x, .012, z + sz * 1.8), Vector3(3.1, .02, .22), &"hazard", false)
			# Vertical wall-side piping has real collision; bends and fittings are
			# integrated inside the perimeter volume, never in the route.
			var pipe_at := Vector3(sx * 29.0, 4.12, sz * 11.6)
			geometry.cylinder("ServicePipe", pipe_at, .36, 7.7, &"silver")
			for y in [1.0, 4.0, 7.5]:
				geometry.cylinder("PipeCoupling", Vector3(pipe_at.x, y, pipe_at.z), .44, .23, &"dark")
			# High wall-mounted distribution box with louvers and status lights.
			_box("DistributionBox", Vector3(sx * 29.35, 5.4, sz * 15.0), Vector3(.65, 1.8, 2.5), &"dark")
			_box("DistributionFace", Vector3(sx * 29.01, 5.4, sz * 15.0), Vector3(.025, 1.52, 2.26), color, false)
			for i in range(5):
				_box("Louver", Vector3(sx * 28.99, 5.05 + i * .15, sz * 15.0), Vector3(.04, .055, 1.86), &"dark", false)
			_box("StatusLight", Vector3(sx * 28.98, 6.0, sz * 15.7), Vector3(.05, .16, .45), lamp, false)
		# High continuous color-coded channels on the side wall.
		_box("ServiceDuct", Vector3(sx * 29.35, 7.55, 0), Vector3(.65, .60, 42), &"dark")
		_box("DuctIndicator", Vector3(sx * 29.01, 7.55, 0), Vector3(.025, .09, 40), lamp, false)
	for sz in [-1, 1]:
		_label("Transfer sign", Vector3(0, 5.65, sz * 22.09), Vector3(0, 0, -sz), "03  TRANSFER" if sz < 0 else "04  RETURN", Color(.76, .87, .92))
	# Strong color-coded paths in the outer circulation lanes.
	for sx in [-1, 1]:
		for z in [-17.2, 0.0, 17.2]:
			var lamp: StringName = &"amber_lamp" if sx < 0 else &"cyan_lamp"
			_box("RouteBeacon", Vector3(sx * 28.6, .014, z), Vector3(.28, .025, 1.25), lamp, false)

func _spawn_pockets() -> void:
	for sx in [-1, 1]:
		var color: StringName = &"rust" if sx < 0 else &"teal"
		# Long shielded flank corridors. The baffles do not touch the perimeter:
		# two ways around each end, a 5+ m outer corridor, 2+ m inner corridor.
		for sz in [-1, 1]:
			_box("FlankBaffle", Vector3(sx * 23, 1.65, sz * 8.6), Vector3(.8, 3.3, 7.4), &"steel")
			_box("BafflePanel", Vector3(sx * 23.42, 1.65, sz * 8.6), Vector3(.04, 2.5, 6.8), color, false)
			_box("BaffleCap", Vector3(sx * 23, 3.32, sz * 8.6), Vector3(.8, .04, 7), &"hazard", false)
			# Offset screen near end pockets, leaves two open escape routes.
			_box("EndScreen", Vector3(sx * 13.5, 1.42, sz * 16.6), Vector3(5.1, 2.84, .8), &"steel")
			_box("EndScreenEdge", Vector3(sx * 13.5, 2.83, sz * 16.6), Vector3(4.9, .04, .75), &"hazard", false)
			_spawn(Vector3(sx * 26, 0, sz * 8.6), Vector3(0, 0, -sz), sx, [Vector3(sx * 26, 0, sz * 19.5)])
			_spawn(Vector3(sx * 26, 0, sz * 17.7), Vector3(-sx * .65, 0, -sz * .76), sx, [Vector3(sx * 26, 0, sz * 19.5)])
			_spawn(Vector3(sx * 13.5, 0, sz * 19.4), Vector3(-sx, 0, 0), sx, [Vector3(sx * 19, 0, sz * 19.5), Vector3(sx * 26, 0, sz * 19.5)])
		# Extra flank spawns are intentionally offset from the undercroft entrances.
		_spawn(Vector3(sx * 27.0, 0, 2.1), Vector3(0, 0, -1), sx, [Vector3(sx * 26, 0, 0), Vector3(sx * 26, 0, -19.5)])
		_spawn(Vector3(sx * 27.0, 0, -2.1), Vector3(0, 0, 1), sx, [Vector3(sx * 26, 0, 0), Vector3(sx * 26, 0, 19.5)])


func _spawn(feet: Vector3, forward: Vector3, side: int, exits: Array[Vector3]) -> void:
	var marker := Marker3D.new()
	marker.name = "Spawn%02d" % (markers.size() + 1)
	marker.transform = Transform3D(Basis.looking_at(forward.normalized(), Vector3.UP), feet + Vector3.UP * .08)
	marker.set_meta(&"team", 1 if side < 0 else 2)
	add_child(marker)
	markers.append(marker)
	spawn_points.append(marker.global_transform)
	spawn_teams.append(1 if side < 0 else 2)
	var route := PackedVector3Array([feet])
	route.append_array(PackedVector3Array(exits))
	spawn_routes.append(route)


func _label(id: String, at: Vector3, facing: Vector3, text: String, color: Color) -> void:
	var sign_node := Label3D.new()
	sign_node.name = id
	sign_node.text = text
	sign_node.font_size = 92
	sign_node.pixel_size = .014
	sign_node.outline_size = 5
	sign_node.modulate = color
	sign_node.position = at
	sign_node.basis = Basis.looking_at(-facing, Vector3.UP)
	sign_node.shaded = false
	sign_node.no_depth_test = false
	add_child(sign_node)


func _lighting() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.085, .12, .16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.72, .82, .94)
	env.ambient_light_energy = .83
	env_node.environment = env
	add_child(env_node)
	var key := DirectionalLight3D.new()
	key.name = "FoundrySkylight"
	key.rotation_degrees = Vector3(-62, -32, 0)
	key.light_color = Color(.89, .93, 1.0)
	key.light_energy = .95
	key.shadow_enabled = false
	add_child(key)
	# Four bounded contrasting pools, no realtime shadows/post-processing.
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var lamp := OmniLight3D.new()
			lamp.name = "CastingAmber" if sx < 0 else "CoolingCyan"
			lamp.position = Vector3(sx * 16.0, 5.9, sz * 6.8)
			lamp.light_color = Color(1.0, .56, .26) if sx < 0 else Color(.30, .84, 1.0)
			lamp.light_energy = 1.0
			lamp.omni_range = 12.0
			lamp.omni_attenuation = 1.6
			lamp.shadow_enabled = false
			add_child(lamp)
