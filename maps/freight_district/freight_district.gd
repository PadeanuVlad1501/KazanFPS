@tool
class_name FreightDistrictArena
extends Node3D
## Freight District — Original 100 x 84 m rural industrial rail & freight map.
## Designed for FFA and 2v2 TDM with three interlinked lanes, two-story
## walkable warehouses, a rail yard with walk-through boxcars, twin grain silos,
## elevated gantry catwalks, and 16 safe spawn markers with zero cross-team
## spawn-to-spawn sightlines.
##
## Exposes the standard match spawn interface (`spawn_points`, `spawn_teams`)
## plus child Marker3D nodes under `Spawns` so both existing LocalMatch and
## future map registries can consume it cleanly without map-side gameplay logic.

const WIDTH: float = 100.0
const DEPTH: float = 84.0
const UPPER_Y: float = 3.4
const WALL_Y: float = 10.0

var spawn_points: Array[Transform3D] = []
var spawn_teams: Array[int] = []
var markers: Array[Marker3D] = []
var geometry: LargeMapGeometry
var routes: Dictionary[String, PackedVector3Array] = {}
var spawn_routes: Array[PackedVector3Array] = []
var _built: bool = false


func _ready() -> void:
	if _built:
		return
	_built = true
	geometry = LargeMapGeometry.new()
	geometry.name = "Geometry"
	add_child(geometry)
	geometry.begin(LargeMapMaterials.build_freight())
	_build_ground_and_shell()
	_build_west_yard()
	_build_east_yard()
	_build_north_rail_yard()
	_build_center_freight_street()
	_build_south_warehouses()
	_build_lighting()
	geometry.finish()
	_collect_or_build_spawns()
	_register_routes()


func _box(id: String, at: Vector3, size: Vector3, mat: StringName, solid: bool = true) -> void:
	geometry.box(id, at, size, mat, solid)


func _build_ground_and_shell() -> void:
	# Three non-overlapping ground bands (zero Z-fighting, flush Y = 0.0 surface):
	# North Rail Yard gravel Z[-42..-16], Center Freight Street asphalt Z[-16..+16],
	# South Warehouse Yard concrete Z[+16..+42].
	_box("GroundNorthGravel", Vector3(0.0, -0.5, -29.0), Vector3(WIDTH, 1.0, 26.0), &"dirt_gravel")
	_box("GroundCenterAsphalt", Vector3(0.0, -0.5, 0.0), Vector3(WIDTH, 1.0, 32.0), &"asphalt")
	_box("GroundSouthConcrete", Vector3(0.0, -0.5, 29.0), Vector3(WIDTH, 1.0, 26.0), &"concrete_yard")

	# Continuous 10m tall perimeter compound enclosure (no escape gaps).
	_box("PerimeterNorth", Vector3(0.0, WALL_Y * 0.5, -DEPTH * 0.5 - 0.3), Vector3(WIDTH + 1.2, WALL_Y, 0.6), &"concrete_yard")
	_box("PerimeterSouth", Vector3(0.0, WALL_Y * 0.5, DEPTH * 0.5 + 0.3), Vector3(WIDTH + 1.2, WALL_Y, 0.6), &"concrete_yard")
	_box("PerimeterWest", Vector3(-WIDTH * 0.5 - 0.3, WALL_Y * 0.5, 0.0), Vector3(0.6, WALL_Y, DEPTH), &"brick_red")
	_box("PerimeterEast", Vector3(WIDTH * 0.5 + 0.3, WALL_Y * 0.5, 0.0), Vector3(0.6, WALL_Y, DEPTH), &"corrugated_blue")

	# Architectural perimeter pilasters & upper corrugated fascia (offset from main walls).
	for x: float in [-40.0, -28.0, -16.0, -4.0, 8.0, 20.0, 32.0, 44.0]:
		_box("NorthPilaster", Vector3(x, 5.0, -41.80), Vector3(0.7, 10.0, 0.36), &"rail_steel")
		_box("SouthPilaster", Vector3(x, 5.0, 41.80), Vector3(0.7, 10.0, 0.36), &"rail_steel")
	_box("NorthUpperClad", Vector3(0.0, 7.6, -41.92), Vector3(99.0, 4.4, 0.12), &"roof_slate", false)
	_box("SouthUpperClad", Vector3(0.0, 7.6, 41.92), Vector3(99.0, 4.4, 0.12), &"roof_slate", false)

	for z: float in [-32.0, -18.0, -4.0, 10.0, 24.0, 36.0]:
		_box("WestPilaster", Vector3(-49.80, 5.0, z), Vector3(0.36, 10.0, 0.7), &"rail_steel")
		_box("EastPilaster", Vector3(49.80, 5.0, z), Vector3(0.36, 10.0, 0.7), &"rail_steel")

	# Center street dashed lane markings (non-solid, 0.025m proud of asphalt).
	for x: float in [-38.0, -26.0, -14.0, 14.0, 26.0, 38.0]:
		_box("StreetLine", Vector3(x, 0.015, 0.0), Vector3(5.0, 0.03, 0.28), &"silo_cream", false)


func _build_west_yard() -> void:
	# Landmark: Twin Cream Grain Silos (West-North anchor, Team 1 home).
	geometry.cylinder("SiloNorthWest", Vector3(-39.0, 6.5, -24.5), 3.4, 13.0, &"silo_cream", true, 12)
	geometry.cylinder("SiloNWCap", Vector3(-39.0, 13.25, -24.5), 3.6, 0.5, &"rail_steel", false, 12)
	geometry.cylinder("SiloMidWest", Vector3(-39.0, 5.5, -16.0), 3.0, 11.0, &"silo_cream", true, 12)
	geometry.cylinder("SiloMWCap", Vector3(-39.0, 11.25, -16.0), 3.2, 0.5, &"rail_steel", false, 12)
	# Overhead non-blocking grain conveyor pipe linking silos to west perimeter.
	_box("GrainConveyor", Vector3(-44.0, 8.2, -20.2), Vector3(11.0, 0.7, 0.8), &"rail_steel", false)
	_box("SiloCrossPipe", Vector3(-39.0, 7.8, -20.2), Vector3(0.8, 0.8, 7.0), &"rail_steel", false)

	# West Freight Truck (occludes center street spawn sightline).
	_box("WestTruckTrailer", Vector3(-35.5, 1.55, 0.5), Vector3(3.2, 3.1, 9.2), &"boxcar_rust")
	_box("WestTruckCab", Vector3(-35.5, 1.25, 6.6), Vector3(2.8, 2.5, 2.8), &"silo_cream")
	_box("WestTruckStripe", Vector3(-33.86, 1.55, 0.5), Vector3(0.06, 0.35, 8.8), &"hazard_yellow", false)

	# West Timber Loading Dock & Spawn Shield (South-West).
	_box("WestLoadingDock", Vector3(-36.5, 2.2, 23.5), Vector3(4.6, 4.4, 10.0), &"brick_red")
	_box("WestDockCanopy", Vector3(-33.6, 3.8, 23.5), Vector3(1.6, 0.3, 10.2), &"timber", false)
	_box("WestYardCrates", Vector3(-31.0, 0.75, 8.5), Vector3(2.6, 1.5, 2.2), &"timber")
	_box("WestRailBumper", Vector3(-46.5, 0.9, -29.0), Vector3(1.6, 1.8, 6.0), &"timber")


func _build_east_yard() -> void:
	# Landmark: East Blue Switch House (East-North anchor, Team 2 home).
	_box("EastSwitchHouse", Vector3(38.5, 3.3, -21.5), Vector3(6.8, 6.6, 11.0), &"corrugated_blue")
	geometry.gable_roof("EastSwitchRoof", Vector3(38.5, 6.62, -21.5), 7.4, 11.6, 2.0, &"roof_slate", false)
	_box("EastSwitchTrim", Vector3(35.06, 4.8, -21.5), Vector3(0.08, 0.4, 9.6), &"hazard_yellow", false)
	_box("EastSwitchLamp", Vector3(35.04, 5.4, -21.5), Vector3(0.10, 0.28, 3.2), &"lamp_warm", false)

	# East Olive Cargo Container Stack (occludes center street spawn sightline).
	_box("EastCargoStack", Vector3(35.5, 1.55, 0.5), Vector3(3.2, 3.1, 10.5), &"boxcar_olive")
	_box("EastCargoTop", Vector3(35.5, 3.65, -1.5), Vector3(3.0, 1.1, 4.6), &"boxcar_rust")
	_box("EastCargoStripe", Vector3(33.86, 1.55, 0.5), Vector3(0.06, 0.35, 9.8), &"hazard_yellow", false)

	# East Brick Freight Dock & Spawn Shield (South-East).
	_box("EastFreightDock", Vector3(36.5, 2.2, 23.5), Vector3(4.6, 4.4, 10.0), &"corrugated_blue")
	_box("EastDockCanopy", Vector3(33.6, 3.8, 23.5), Vector3(1.6, 0.3, 10.2), &"timber", false)
	_box("EastYardCrates", Vector3(31.0, 0.75, -7.5), Vector3(2.6, 1.5, 2.2), &"timber")
	_box("EastRailBumper", Vector3(46.5, 0.9, -29.0), Vector3(1.6, 1.8, 6.0), &"timber")


func _build_north_rail_yard() -> void:
	# Dual visual rail tracks running West-East across North Yard (non-solid flush rails).
	for track_z: float in [-32.5, -24.5]:
		_box("RailNorth", Vector3(0.0, 0.025, track_z - 0.75), Vector3(88.0, 0.05, 0.14), &"rail_steel", false)
		_box("RailSouth", Vector3(0.0, 0.025, track_z + 0.75), Vector3(88.0, 0.05, 0.14), &"rail_steel", false)
		for tie_x in range(-42, 44, 4):
			_box("RailTie", Vector3(float(tie_x), 0.012, track_z), Vector3(0.32, 0.024, 2.1), &"timber", false)

	# West & East Walk-Through Freight Boxcars on northern track (Z = -32.5).
	_build_walkthrough_boxcar("WestBoxcar", -17.0, -32.5, &"boxcar_rust")
	_build_walkthrough_boxcar("EastBoxcar", 17.0, -32.5, &"boxcar_rust")

	# Central Flatbed Railcar on southern track (Z = -24.5) with low climbable ramps.
	_box("CenterFlatbedDeck", Vector3(0.0, 0.5, -24.5), Vector3(12.0, 1.0, 3.8), &"boxcar_olive")
	geometry.ramp("FlatbedWestRamp", Vector3(-9.2, 0.0, -24.5), Vector3(-6.0, 1.0, -24.5), 3.4, &"timber", true)
	geometry.ramp("FlatbedEastRamp", Vector3(9.2, 0.0, -24.5), Vector3(6.0, 1.0, -24.5), 3.4, &"timber", true)
	_box("FlatbedCargoCrate", Vector3(0.0, 1.75, -24.5), Vector3(3.4, 1.5, 2.4), &"timber")

	# North Outer Alley Sightline Baffle (blocks long spawn-to-spawn sniping along Z = -36..-39,
	# while preserving wide walkable chicane clearance along Z = -34.2 and Z = -40.8).
	_box("NorthAlleySwitchBunker", Vector3(0.0, 1.65, -37.2), Vector3(5.2, 3.3, 4.2), &"rail_steel")
	_box("NorthSignalPole", Vector3(0.0, 5.1, -37.2), Vector3(0.45, 3.6, 0.45), &"rail_steel", false)
	_box("NorthSignalLight", Vector3(0.0, 6.2, -36.90), Vector3(0.7, 0.7, 0.14), &"lamp_signal", false)
	# Low flank cover crates in outer rail alley.
	_box("NorthFlankCoverW", Vector3(-24.0, 0.65, -39.0), Vector3(2.8, 1.3, 1.8), &"timber")
	_box("NorthFlankCoverE", Vector3(24.0, 0.65, -39.0), Vector3(2.8, 1.3, 1.8), &"timber")

	# Elevated Steel Signal Gantry (Y = 3.4 m) overlooking Rail Yard & Freight Street.
	_box("SignalGantryDeck", Vector3(0.0, UPPER_Y - 0.2, -17.5), Vector3(10.0, 0.4, 5.4), &"rail_steel")
	for gx: float in [-4.5, 4.5]:
		for gz: float in [-19.8, -15.2]:
			_box("GantryPillar", Vector3(gx, (UPPER_Y - 0.4) * 0.5, gz), Vector3(0.55, UPPER_Y - 0.4, 0.55), &"rail_steel")
	# North safety railing along gantry (leaves west/east ramp mouths and south skybridge clear).
	_box("GantryNorthRail", Vector3(0.0, UPPER_Y + 0.45, -20.1), Vector3(9.6, 0.9, 0.2), &"hazard_yellow")
	_box("GantrySouthRailW", Vector3(-3.5, UPPER_Y + 0.45, -14.9), Vector3(2.8, 0.9, 0.2), &"rail_steel")
	_box("GantrySouthRailE", Vector3(3.5, UPPER_Y + 0.45, -14.9), Vector3(2.8, 0.9, 0.2), &"rail_steel")

	# Two wide 21.8-degree ramps up to Signal Gantry (length 8.5m -> rise 3.4m).
	geometry.ramp("GantryRampWest", Vector3(-13.5, 0.0, -17.5), Vector3(-5.0, UPPER_Y, -17.5), 3.6, &"concrete_yard", true)
	geometry.ramp("GantryRampEast", Vector3(13.5, 0.0, -17.5), Vector3(5.0, UPPER_Y, -17.5), 3.6, &"concrete_yard", true)


func _build_walkthrough_boxcar(id: String, cx: float, cz: float, mat: StringName) -> void:
	# 13m long x 4.0m wide x 3.6m tall boxcar with 4.4m wide walk-through center doors.
	var half_l := 6.5
	var half_w := 2.0
	var door_half := 2.2
	var side_len := half_l - door_half
	var wall_h := 3.2
	# Roof slab
	_box(id + "Roof", Vector3(cx, 3.4, cz), Vector3(13.0, 0.4, 4.2), &"roof_slate")
	# Solid end bulkheads
	_box(id + "EndW", Vector3(cx - half_l + 0.2, wall_h * 0.5, cz), Vector3(0.4, wall_h, 4.0), mat)
	_box(id + "EndE", Vector3(cx + half_l - 0.2, wall_h * 0.5, cz), Vector3(0.4, wall_h, 4.0), mat)
	# North & South walls split around open walk-through center door
	for sz: float in [-1.0, 1.0]:
		var wz := cz + sz * (half_w - 0.18)
		_box(id + "SideW", Vector3(cx - door_half - side_len * 0.5, wall_h * 0.5, wz), Vector3(side_len, wall_h, 0.36), mat)
		_box(id + "SideE", Vector3(cx + door_half + side_len * 0.5, wall_h * 0.5, wz), Vector3(side_len, wall_h, 0.36), mat)
		_box(id + "Stripe", Vector3(cx - door_half - side_len * 0.5, 1.8, wz + sz * 0.21), Vector3(side_len - 0.4, 0.26, 0.05), &"hazard_yellow", false)
		_box(id + "StripeE", Vector3(cx + door_half + side_len * 0.5, 1.8, wz + sz * 0.21), Vector3(side_len - 0.4, 0.26, 0.05), &"hazard_yellow", false)


func _build_center_freight_street() -> void:
	# Central Weighbridge Office & Archway (walk-through ground + elevated roof hub at Y = 3.4m).
	_box("WeighbridgeRoof", Vector3(0.0, UPPER_Y - 0.2, 0.0), Vector3(11.6, 0.4, 9.2), &"concrete_yard")
	# Four corner piers leaving wide 4.8m N/S and 7.2m E/W ground passages!
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box("WeighPier", Vector3(sx * 4.8, (UPPER_Y - 0.4) * 0.5, sz * 3.6), Vector3(1.8, UPPER_Y - 0.4, 1.8), &"brick_red")
	# Central roof low parapet cover (leaving N/S skybridge connections wide open).
	_box("WeighParapetW", Vector3(-5.6, UPPER_Y + 0.55, 0.0), Vector3(0.32, 1.1, 7.6), &"rail_steel")
	_box("WeighParapetE", Vector3(5.6, UPPER_Y + 0.55, 0.0), Vector3(0.32, 1.1, 7.6), &"rail_steel")
	_box("WeighRoofCrate", Vector3(0.0, UPPER_Y + 0.65, 0.0), Vector3(2.2, 1.3, 2.2), &"timber")

	# Elevated Skybridges linking Signal Gantry <-> Weighbridge Roof <-> South Warehouses!
	_box("NorthSkybridgeDeck", Vector3(0.0, UPPER_Y - 0.2, -9.7), Vector3(4.0, 0.4, 10.2), &"rail_steel")
	_box("NorthBridgeRailW", Vector3(-1.9, UPPER_Y + 0.45, -9.7), Vector3(0.18, 0.9, 9.6), &"hazard_yellow")
	_box("NorthBridgeRailE", Vector3(1.9, UPPER_Y + 0.45, -9.7), Vector3(0.18, 0.9, 9.6), &"hazard_yellow")

	_box("SouthSkybridgeDeck", Vector3(0.0, UPPER_Y - 0.2, 10.8), Vector3(4.4, 0.4, 12.6), &"rail_steel")
	_box("SouthBridgeRailW", Vector3(-2.1, UPPER_Y + 0.45, 10.8), Vector3(0.18, 0.9, 11.4), &"hazard_yellow")
	_box("SouthBridgeRailE", Vector3(2.1, UPPER_Y + 0.45, 10.8), Vector3(0.18, 0.9, 11.4), &"hazard_yellow")

	# Mid-Street Tactical Cover: Flatbed Trailers & Freight Crates (staggered sightlines).
	_box("WestStreetTrailer", Vector3(-18.5, 0.95, -5.0), Vector3(7.6, 1.9, 2.8), &"boxcar_rust")
	_box("WestStreetCrate", Vector3(-16.0, 0.75, 6.8), Vector3(3.8, 1.5, 2.6), &"timber")
	_box("WestStreetBollard", Vector3(-25.5, 0.65, 2.5), Vector3(1.4, 1.3, 3.4), &"concrete_yard")

	_box("EastStreetTrailer", Vector3(18.5, 0.95, 5.0), Vector3(7.6, 1.9, 2.8), &"corrugated_blue")
	_box("EastStreetCrate", Vector3(16.0, 0.75, -6.8), Vector3(3.8, 1.5, 2.6), &"timber")
	_box("EastStreetBollard", Vector3(25.5, 0.65, -2.5), Vector3(1.4, 1.3, 3.4), &"concrete_yard")

	# Street light poles (tall slender masts outside main walk lanes).
	for lx: float in [-22.0, 22.0]:
		for lz: float in [-12.0, 12.0]:
			_box("StreetPole", Vector3(lx, 3.6, lz), Vector3(0.32, 7.2, 0.32), &"rail_steel")
			_box("StreetLamp", Vector3(lx, 7.1, lz), Vector3(1.2, 0.22, 0.45), &"lamp_warm", false)


func _build_south_warehouses() -> void:
	# West-South: Red Brick Freight Barn (X[-24..-4], Z[+17..+34]) with 2nd-story loft.
	_build_warehouse("RedBarn", -14.0, 25.5, &"brick_red", -1)
	# East-South: Blue Corrugated Packing Warehouse (X[+4..+24], Z[+17..+34]) with mezzanine.
	_build_warehouse("BlueShed", 14.0, 25.5, &"corrugated_blue", 1)

	# Upper Warehouse Cross-Bridge connecting Red Barn Loft <-> South Skybridge <-> Blue Shed Mezzanine!
	_box("WarehouseUpperBridge", Vector3(0.0, UPPER_Y - 0.2, 20.0), Vector3(9.2, 0.4, 5.8), &"timber")
	_box("WarehouseBridgeSouthRail", Vector3(0.0, UPPER_Y + 0.45, 22.8), Vector3(8.2, 0.9, 0.2), &"rail_steel")

	# South Back Alley Sightline Baffle (blocks straight spawn-to-spawn sniping along Z = +38,
	# with wide 3.0m walkable wrap-around lanes on both sides).
	_box("SouthAlleyCargoBaffle", Vector3(0.0, 1.65, 38.0), Vector3(5.6, 3.3, 2.8), &"boxcar_olive")
	_box("SouthAlleyCratesW", Vector3(-19.5, 0.65, 38.8), Vector3(2.8, 1.3, 1.8), &"timber")
	_box("SouthAlleyCratesE", Vector3(19.5, 0.65, 38.8), Vector3(2.8, 1.3, 1.8), &"timber")


func _build_warehouse(id: String, cx: float, cz: float, mat: StringName, side_sign: int) -> void:
	# 20m wide (X) x 17m deep (Z) walkable two-story warehouse with 4 wide ground doorways,
	# an interior ramp along the outer wall up to a Y = 3.4m north loft overlooking Freight Street,
	# and an inner upper doorway connecting onto the central skybridge!
	var hx := 10.0
	var hz := 8.5
	var wall_h := 6.6
	var t := 0.45

	# Pitched gable roof (visual overhang above walls, no interior head-bump).
	geometry.gable_roof(id + "Roof", Vector3(cx, wall_h + 0.02, cz), 20.8, 17.8, 2.4, &"roof_slate", false)

	# North Wall (Z = cz - hz = 17.0): Ground doorway (width 6.4m, height 3.2m) +
	# Upper Street Overlook Window (width 6.4m, sill Y=4.3..6.2m).
	var nz := cz - hz + t * 0.5
	_box(id + "NorthWallW", Vector3(cx - 6.6, wall_h * 0.5, nz), Vector3(6.8, wall_h, t), mat)
	_box(id + "NorthWallE", Vector3(cx + 6.6, wall_h * 0.5, nz), Vector3(6.8, wall_h, t), mat)
	_box(id + "NorthDoorLintel", Vector3(cx, 3.75, nz), Vector3(6.4, 1.1, t), mat)
	_box(id + "NorthTopHeader", Vector3(cx, 6.4, nz), Vector3(6.4, 0.4, t), mat)
	_box(id + "NorthTrim", Vector3(cx, 4.35, nz - 0.25), Vector3(6.6, 0.16, 0.08), &"hazard_yellow", false)

	# South Wall (Z = cz + hz = 34.0): Ground back-alley doorway (width 5.2m, height 3.2m).
	var sz := cz + hz - t * 0.5
	_box(id + "SouthWallW", Vector3(cx - 6.3, wall_h * 0.5, sz), Vector3(7.4, wall_h, t), mat)
	_box(id + "SouthWallE", Vector3(cx + 6.3, wall_h * 0.5, sz), Vector3(7.4, wall_h, t), mat)
	_box(id + "SouthLintel", Vector3(cx, 4.9, sz), Vector3(5.2, 3.4, t), mat)

	# Outer End Wall (facing West for RedBarn, East for BlueShed): wide 4.8m loading doorway
	# positioned under the north loft (Z = 17.8..22.6, 3.0m headroom), completely clear of the loft ramp!
	var outer_x := cx + float(side_sign) * (hx - t * 0.5)
	_box(id + "OuterWallS", Vector3(outer_x, wall_h * 0.5, cz + 2.85), Vector3(t, wall_h, 11.3), mat)
	_box(id + "OuterWallN", Vector3(outer_x, wall_h * 0.5, cz - 8.1), Vector3(t, wall_h, 0.8), mat)
	_box(id + "OuterLintel", Vector3(outer_x, 4.8, cz - 5.25), Vector3(t, 3.6, 4.9), mat)

	# Inner End Wall (facing X = 0 mid-alley): wide 5.6m ground doorway (Z = 24..30) AND
	# wide 4.8m upper doorway at Y = 3.4m (Z = 17.6..22.4) opening onto the WarehouseUpperBridge!
	var inner_x := cx - float(side_sign) * (hx - t * 0.5)
	_box(id + "InnerWallS", Vector3(inner_x, wall_h * 0.5, cz + 6.35), Vector3(t, wall_h, 4.3), mat)
	_box(id + "InnerMidPier", Vector3(inner_x, wall_h * 0.5, cz - 2.3), Vector3(t, wall_h, 1.4), mat)
	_box(id + "InnerGroundLintel", Vector3(inner_x, 4.9, cz + 1.3), Vector3(t, 3.4, 5.8), mat)
	_box(id + "InnerUpperBelow", Vector3(inner_x, 1.5, cz - 5.65), Vector3(t, 3.0, 5.3), mat)
	_box(id + "InnerUpperTop", Vector3(inner_x, 6.4, cz - 5.65), Vector3(t, 0.4, 5.3), mat)

	# Interior Loft Balcony Deck (Y = 3.4m, north strip Z[17.5..22.7], full interior width).
	_box(id + "LoftDeck", Vector3(cx, UPPER_Y - 0.2, cz - 5.4), Vector3(19.0, 0.4, 5.2), &"timber")
	# Loft balcony interior safety rail (leaves outer-side ramp landing open!).
	var rail_x := cx - float(side_sign) * 2.2
	_box(id + "LoftRail", Vector3(rail_x, UPPER_Y + 0.45, cz - 2.9), Vector3(13.8, 0.9, 0.2), &"rail_steel")
	# Interior support columns under loft.
	_box(id + "LoftColumn1", Vector3(cx - 3.5, 1.5, cz - 3.2), Vector3(0.5, 3.0, 0.5), &"rail_steel")
	_box(id + "LoftColumn2", Vector3(cx + 3.5, 1.5, cz - 3.2), Vector3(0.5, 3.0, 0.5), &"rail_steel")

	# Interior Ramp climbing from South interior floor up to North Loft Balcony (length 8.5m, rise 3.4m -> 21.8 deg).
	var ramp_x := cx + float(side_sign) * 7.4
	geometry.ramp(
		id + "LoftRamp",
		Vector3(ramp_x, 0.0, cz + 5.7),
		Vector3(ramp_x, UPPER_Y, cz - 2.8),
		3.2,
		&"timber",
		true
	)

	# Ground-floor interior cover pallets (kept clear of under-loft entry, aisle, and ramp foot).
	_box(id + "InteriorCrate1", Vector3(cx - float(side_sign) * 2.2, 0.7, cz + 3.2), Vector3(2.8, 1.4, 2.0), &"timber")
	_box(id + "InteriorCrate2", Vector3(cx - float(side_sign) * 4.6, 0.7, cz + 0.5), Vector3(2.2, 1.4, 2.0), &"timber")


func _build_lighting() -> void:
	# Clean golden-hour industrial atmosphere — zero shadows, zero heavy postprocessing.
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.56, 0.64, 0.73)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.82, 0.78, 0.72)
	environment.ambient_light_energy = 0.85
	env.environment = environment
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-42.0, -38.0, 0.0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 1.25
	sun.shadow_enabled = false
	add_child(sun)

	# 4 bounded shadowless interior/landmark accent lights (total lights = 5).
	var accents: Array[Dictionary] = [
		{"name": "RedBarnLight", "pos": Vector3(-14.0, 5.4, 25.5), "color": Color(1.0, 0.80, 0.56), "range": 18.0},
		{"name": "BlueShedLight", "pos": Vector3(14.0, 5.4, 25.5), "color": Color(0.76, 0.90, 1.0), "range": 18.0},
		{"name": "WeighbridgeLight", "pos": Vector3(0.0, 2.7, 0.0), "color": Color(1.0, 0.86, 0.65), "range": 14.0},
		{"name": "RailYardLight", "pos": Vector3(0.0, 6.2, -24.5), "color": Color(0.95, 0.88, 0.74), "range": 20.0},
	]
	for spec in accents:
		var lamp := OmniLight3D.new()
		lamp.name = spec["name"]
		lamp.position = spec["pos"]
		lamp.light_color = spec["color"]
		lamp.light_energy = 0.85
		lamp.omni_range = spec["range"]
		lamp.omni_attenuation = 1.5
		lamp.shadow_enabled = false
		add_child(lamp)


func _collect_or_build_spawns() -> void:
	spawn_points.clear()
	spawn_teams.clear()
	markers.clear()

	var spawns_root := get_node_or_null("Spawns")
	if spawns_root != null and spawns_root.get_child_count() > 0:
		for child in spawns_root.get_children():
			if child is Marker3D:
				var marker := child as Marker3D
				var team := int(marker.get_meta(&"team", 1))
				markers.append(marker)
				spawn_points.append(marker.global_transform)
				spawn_teams.append(team)
		return

	# Fallback programmatic creation if instantiated via script directly without .tscn children.
	spawns_root = Node3D.new()
	spawns_root.name = "Spawns"
	add_child(spawns_root)
	var specs: Array[Dictionary] = _default_spawn_specs()
	for spec in specs:
		var marker := Marker3D.new()
		marker.name = spec["name"]
		var pos: Vector3 = spec["pos"]
		var look_to: Vector3 = spec["look"]
		marker.transform = Transform3D(Basis.looking_at((look_to - pos).normalized(), Vector3.UP), pos)
		var team: int = spec["team"]
		marker.set_meta(&"team", team)
		marker.add_to_group(&"freight_spawn")
		marker.add_to_group(&"team_1_spawn" if team == 1 else &"team_2_spawn")
		spawns_root.add_child(marker)
		markers.append(marker)
		spawn_points.append(marker.global_transform)
		spawn_teams.append(team)


static func _default_spawn_specs() -> Array[Dictionary]:
	return [
		# Team 1 (West Yard & West Flank Pockets)
		{"name": "Spawn_T1_NW_Rail", "pos": Vector3(-45.5, 0.08, -36.0), "look": Vector3(-30.0, 0.08, -36.0), "team": 1},
		{"name": "Spawn_T1_West_Silo", "pos": Vector3(-45.5, 0.08, -19.5), "look": Vector3(-30.0, 0.08, -19.5), "team": 1},
		{"name": "Spawn_T1_Yard_North", "pos": Vector3(-44.5, 0.08, -4.5), "look": Vector3(-34.0, 0.08, -9.5), "team": 1},
		{"name": "Spawn_T1_Yard_South", "pos": Vector3(-44.5, 0.08, 6.0), "look": Vector3(-34.0, 0.08, 11.0), "team": 1},
		{"name": "Spawn_T1_Barn_Dock", "pos": Vector3(-44.0, 0.08, 23.5), "look": Vector3(-34.0, 0.08, 16.0), "team": 1},
		{"name": "Spawn_T1_SW_Alley", "pos": Vector3(-43.0, 0.08, 37.5), "look": Vector3(-25.0, 0.08, 37.5), "team": 1},
		{"name": "Spawn_T1_NW_Flank", "pos": Vector3(-29.0, 0.08, -37.5), "look": Vector3(-16.0, 0.08, -37.5), "team": 1},
		{"name": "Spawn_T1_SW_Flank", "pos": Vector3(-29.0, 0.08, 37.5), "look": Vector3(-16.0, 0.08, 37.5), "team": 1},
		# Team 2 (East Yard & East Flank Pockets)
		{"name": "Spawn_T2_NE_Rail", "pos": Vector3(45.5, 0.08, -36.0), "look": Vector3(30.0, 0.08, -36.0), "team": 2},
		{"name": "Spawn_T2_Switch_Yard", "pos": Vector3(45.5, 0.08, -21.5), "look": Vector3(30.0, 0.08, -13.0), "team": 2},
		{"name": "Spawn_T2_Yard_North", "pos": Vector3(44.5, 0.08, -4.5), "look": Vector3(34.0, 0.08, -9.5), "team": 2},
		{"name": "Spawn_T2_Yard_South", "pos": Vector3(44.5, 0.08, 6.0), "look": Vector3(34.0, 0.08, 11.0), "team": 2},
		{"name": "Spawn_T2_East_Dock", "pos": Vector3(44.0, 0.08, 23.5), "look": Vector3(34.0, 0.08, 16.0), "team": 2},
		{"name": "Spawn_T2_SE_Alley", "pos": Vector3(43.0, 0.08, 37.5), "look": Vector3(25.0, 0.08, 37.5), "team": 2},
		{"name": "Spawn_T2_NE_Flank", "pos": Vector3(29.0, 0.08, -37.5), "look": Vector3(16.0, 0.08, -37.5), "team": 2},
		{"name": "Spawn_T2_SE_Flank", "pos": Vector3(29.0, 0.08, 37.5), "look": Vector3(16.0, 0.08, 37.5), "team": 2},
	]


func _register_routes() -> void:
	routes.clear()
	spawn_routes.clear()

	# Major lane circulation loops & vertical traversal paths verified by physics test.
	routes["west_cross_connector"] = PackedVector3Array([
		Vector3(-29.0, 0.0, -37.5),
		Vector3(-29.0, 0.0, -17.5),
		Vector3(-29.0, 0.0, 0.0),
		Vector3(-29.0, 0.0, 25.5),
		Vector3(-29.0, 0.0, 37.5),
	])
	routes["east_cross_connector"] = PackedVector3Array([
		Vector3(29.0, 0.0, -37.5),
		Vector3(29.0, 0.0, -17.5),
		Vector3(29.0, 0.0, 0.0),
		Vector3(29.0, 0.0, 25.5),
		Vector3(29.0, 0.0, 37.5),
	])
	routes["north_outer_alley"] = PackedVector3Array([
		Vector3(-45.5, 0.0, -36.0),
		Vector3(-29.0, 0.0, -37.5),
		Vector3(-5.0, 0.0, -37.5),
		Vector3(-5.0, 0.0, -34.2),
		Vector3(5.0, 0.0, -34.2),
		Vector3(5.0, 0.0, -37.5),
		Vector3(29.0, 0.0, -37.5),
		Vector3(45.5, 0.0, -36.0),
	])
	routes["north_boxcar_west_pass"] = PackedVector3Array([
		Vector3(-17.0, 0.0, -37.5),
		Vector3(-17.0, 0.0, -28.5),
		Vector3(-15.0, 0.0, -28.5),
		Vector3(-15.0, 0.0, -17.5),
	])
	routes["north_boxcar_east_pass"] = PackedVector3Array([
		Vector3(17.0, 0.0, -37.5),
		Vector3(17.0, 0.0, -28.5),
		Vector3(15.0, 0.0, -28.5),
		Vector3(15.0, 0.0, -17.5),
	])
	routes["center_street_main"] = PackedVector3Array([
		Vector3(-29.0, 0.0, 0.0),
		Vector3(-12.0, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
		Vector3(12.0, 0.0, 0.0),
		Vector3(29.0, 0.0, 0.0),
	])
	routes["center_weighbridge_cross"] = PackedVector3Array([
		Vector3(0.0, 0.0, -17.5),
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 0.0, 14.0),
		Vector3(0.0, 0.0, 26.8),
		Vector3(0.0, 0.0, 35.5),
	])
	routes["south_back_alley"] = PackedVector3Array([
		Vector3(-43.0, 0.0, 37.5),
		Vector3(-29.0, 0.0, 37.5),
		Vector3(-5.0, 0.0, 37.5),
		Vector3(-5.0, 0.0, 35.5),
		Vector3(5.0, 0.0, 35.5),
		Vector3(5.0, 0.0, 37.5),
		Vector3(29.0, 0.0, 37.5),
		Vector3(43.0, 0.0, 37.5),
	])
	routes["red_barn_interior_ground"] = PackedVector3Array([
		Vector3(-29.0, 0.0, 20.2),
		Vector3(-16.0, 0.0, 20.2),
		Vector3(-16.0, 0.0, 28.5),
		Vector3(-16.0, 0.0, 32.2),
		Vector3(-14.0, 0.0, 32.2),
		Vector3(-14.0, 0.0, 37.5),
	])
	routes["red_barn_street_exit"] = PackedVector3Array([
		Vector3(-14.0, 0.0, 20.2),
		Vector3(-14.0, 0.0, 14.0),
		Vector3(-12.0, 0.0, 0.0),
	])
	routes["blue_shed_interior_ground"] = PackedVector3Array([
		Vector3(29.0, 0.0, 20.2),
		Vector3(16.0, 0.0, 20.2),
		Vector3(16.0, 0.0, 28.5),
		Vector3(16.0, 0.0, 32.2),
		Vector3(14.0, 0.0, 32.2),
		Vector3(14.0, 0.0, 37.5),
	])
	routes["blue_shed_street_exit"] = PackedVector3Array([
		Vector3(14.0, 0.0, 20.2),
		Vector3(14.0, 0.0, 14.0),
		Vector3(12.0, 0.0, 0.0),
	])
	routes["elevated_gantry_to_warehouses"] = PackedVector3Array([
		Vector3(-15.0, 0.0, -17.5),
		Vector3(-13.5, 0.0, -17.5),
		Vector3(-5.0, UPPER_Y, -17.5),
		Vector3(0.0, UPPER_Y, -17.5),
		Vector3(0.0, UPPER_Y, -4.0),
		Vector3(2.8, UPPER_Y, 0.0),
		Vector3(0.0, UPPER_Y, 4.0),
		Vector3(0.0, UPPER_Y, 20.0),
		Vector3(-14.0, UPPER_Y, 20.0),
		Vector3(-21.4, UPPER_Y, 20.0),
		Vector3(-21.4, UPPER_Y, 22.7),
		Vector3(-21.4, 0.0, 31.2),
		Vector3(-21.4, 0.0, 32.2),
		Vector3(-16.0, 0.0, 32.2),
	])
	routes["elevated_east_branch"] = PackedVector3Array([
		Vector3(15.0, 0.0, -17.5),
		Vector3(13.5, 0.0, -17.5),
		Vector3(5.0, UPPER_Y, -17.5),
		Vector3(0.0, UPPER_Y, -17.5),
	])
	routes["elevated_blue_shed_branch"] = PackedVector3Array([
		Vector3(0.0, UPPER_Y, 20.0),
		Vector3(14.0, UPPER_Y, 20.0),
		Vector3(21.4, UPPER_Y, 20.0),
		Vector3(21.4, UPPER_Y, 22.7),
		Vector3(21.4, 0.0, 31.2),
		Vector3(21.4, 0.0, 32.2),
		Vector3(16.0, 0.0, 32.2),
	])

	# Connect each of the 16 spawns into the main route graph.
	var connectors: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3(-45.5, 0.0, -36.0), Vector3(-29.0, 0.0, -37.5)]),
		PackedVector3Array([Vector3(-45.5, 0.0, -19.5), Vector3(-45.5, 0.0, -11.0), Vector3(-29.0, 0.0, -11.0), Vector3(-29.0, 0.0, 0.0)]),
		PackedVector3Array([Vector3(-44.5, 0.0, -4.5), Vector3(-44.5, 0.0, -10.5), Vector3(-29.0, 0.0, -10.5), Vector3(-29.0, 0.0, 0.0)]),
		PackedVector3Array([Vector3(-44.5, 0.0, 6.0), Vector3(-44.5, 0.0, 12.0), Vector3(-29.0, 0.0, 12.0), Vector3(-29.0, 0.0, 0.0)]),
		PackedVector3Array([Vector3(-44.0, 0.0, 23.5), Vector3(-44.0, 0.0, 15.0), Vector3(-29.0, 0.0, 15.0), Vector3(-29.0, 0.0, 25.5)]),
		PackedVector3Array([Vector3(-43.0, 0.0, 37.5), Vector3(-29.0, 0.0, 37.5)]),
		PackedVector3Array([Vector3(-29.0, 0.0, -37.5), Vector3(-29.0, 0.0, -29.0)]),
		PackedVector3Array([Vector3(-29.0, 0.0, 37.5), Vector3(-29.0, 0.0, 25.5)]),
		PackedVector3Array([Vector3(45.5, 0.0, -36.0), Vector3(29.0, 0.0, -37.5)]),
		PackedVector3Array([Vector3(45.5, 0.0, -21.5), Vector3(45.5, 0.0, -13.0), Vector3(29.0, 0.0, -13.0), Vector3(29.0, 0.0, 0.0)]),
		PackedVector3Array([Vector3(44.5, 0.0, -4.5), Vector3(44.5, 0.0, -10.5), Vector3(29.0, 0.0, -10.5), Vector3(29.0, 0.0, 0.0)]),
		PackedVector3Array([Vector3(44.5, 0.0, 6.0), Vector3(44.5, 0.0, 12.0), Vector3(29.0, 0.0, 12.0), Vector3(29.0, 0.0, 0.0)]),
		PackedVector3Array([Vector3(44.0, 0.0, 23.5), Vector3(44.0, 0.0, 15.0), Vector3(29.0, 0.0, 15.0), Vector3(29.0, 0.0, 25.5)]),
		PackedVector3Array([Vector3(43.0, 0.0, 37.5), Vector3(29.0, 0.0, 37.5)]),
		PackedVector3Array([Vector3(29.0, 0.0, -37.5), Vector3(29.0, 0.0, -29.0)]),
		PackedVector3Array([Vector3(29.0, 0.0, 37.5), Vector3(29.0, 0.0, 25.5)]),
	]
	spawn_routes = connectors
