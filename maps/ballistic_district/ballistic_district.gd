@tool
class_name BallisticDistrictArena
extends Node3D
## Ballistic District — Original 90 x 74 m modern urban tactical arena.
## Designed for Ballistic (round-based 2v2 PvPvE with buy zones, central neutral
## NPC courtyard, flanking shop/market routes, rooftop balconies, wallrun panels,
## ability-safe perimeter containment, and fall recovery). Also exposes standard
## `spawn_points` / `spawn_teams` arrays so it works standalone or in FFA/TDM.
##
## Shared integration contract groups exposed on scene nodes / collision bodies:
## - Marker3D groups: `ballistic_team_1_spawn`, `ballistic_team_2_spawn`, `ballistic_neutral_spawn`
## - Area3D groups:   `ballistic_team_1_buy`, `ballistic_team_2_buy`, `ballistic_neutral_zone`
## - StaticBody3D:    `ballistic_wallrun_surface`
## - NavigationRegion3D (`CentralNavRegion`) with baked central courtyard NavigationMesh.

const WIDTH: float = 90.0
const DEPTH: float = 74.0
const BALCONY_Y: float = 3.6
const WALL_Y: float = 14.5
const CANAL_FLOOR_Y: float = -3.8

var spawn_points: Array[Transform3D] = []
var spawn_teams: Array[int] = []
var team_1_markers: Array[Marker3D] = []
var team_2_markers: Array[Marker3D] = []
var neutral_markers: Array[Marker3D] = []
var recovery_points: Array[Vector3] = [
	Vector3(-9.5, 0.12, -31.5),
	Vector3(9.5, 0.12, -31.5),
	Vector3(0.0, 0.12, -21.0),
	Vector3(-34.0, 0.12, 0.0),
	Vector3(34.0, 0.12, 0.0),
]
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
	geometry.begin(LargeMapMaterials.build_ballistic())
	_build_ground_and_skyline()
	_build_team_bases()
	_build_central_neutral_courtyard()
	_build_north_shop_promenade()
	_build_south_market_alley()
	_build_wallrun_surfaces()
	_build_lighting()
	geometry.finish()
	_collect_contract_nodes()
	_wire_fall_recovery()
	_register_routes()


func _box(
	id: String,
	at: Vector3,
	size: Vector3,
	mat: StringName,
	solid: bool = true,
	groups: Array[StringName] = []
) -> StaticBody3D:
	return geometry.box(id, at, size, mat, solid, groups)


func _build_ground_and_skyline() -> void:
	# Non-overlapping flush ground panels (Y = 0.0 top surface, zero Z-fighting):
	# 1. Central Plaza & Opposing Team Bases (Z[-14..+14])
	_box("GroundTeam1Plaza", Vector3(-30.0, -0.5, 0.0), Vector3(30.0, 1.0, 28.0), &"plaza_stone")
	_box("GroundCentralCourtyard", Vector3(0.0, -0.5, 0.0), Vector3(30.0, 1.0, 28.0), &"plaza_stone")
	_box("GroundTeam2Plaza", Vector3(30.0, -0.5, 0.0), Vector3(30.0, 1.0, 28.0), &"plaza_stone")

	# 2. South Market Alley (full width Z[+14..+37])
	_box("GroundSouthAlley", Vector3(0.0, -0.5, 25.5), Vector3(WIDTH, 1.0, 23.0), &"street_slate")

	# 3. North Shop Promenade with open Wallrun Express Canal at X[-7..+7], Z[-37..-27]
	_box("GroundNorthWest", Vector3(-26.0, -0.5, -25.5), Vector3(38.0, 1.0, 23.0), &"street_slate")
	_box("GroundNorthEast", Vector3(26.0, -0.5, -25.5), Vector3(38.0, 1.0, 23.0), &"street_slate")
	_box("GroundNorthInnerWalk", Vector3(0.0, -0.5, -20.5), Vector3(14.0, 1.0, 13.0), &"street_slate")

	# Sunken North Service Canal below the wallrun shortcut (with solid retaining walls & floor).
	_box("CanalFloor", Vector3(0.0, CANAL_FLOOR_Y - 0.5, -32.0), Vector3(15.2, 1.0, 11.2), &"facade_charcoal")
	_box("CanalWallWest", Vector3(-7.3, -2.0, -32.0), Vector3(0.6, 3.6, 10.6), &"facade_charcoal")
	_box("CanalWallEast", Vector3(7.3, -2.0, -32.0), Vector3(0.6, 3.6, 10.6), &"facade_charcoal")
	_box("CanalWallSouth", Vector3(0.0, -2.0, -26.7), Vector3(14.0, 3.6, 0.6), &"facade_charcoal")
	_box("CanalCurbSouth", Vector3(0.0, 0.35, -26.85), Vector3(14.2, 0.7, 0.3), &"wallrun_cyan")
	# Visual canal hazard edge markers on West & East jump-off lips.
	_box("CanalLipWest", Vector3(-7.35, 0.02, -32.0), Vector3(0.5, 0.04, 9.4), &"wallrun_cyan", false)
	_box("CanalLipEast", Vector3(7.35, 0.02, -32.0), Vector3(0.5, 0.04, 9.4), &"wallrun_cyan", false)

	# Continuous 14.5m tall urban skyline perimeter enclosure (extends below canal on north side).
	_box("SkylineNorth", Vector3(0.0, 5.25, -DEPTH * 0.5 - 0.3), Vector3(WIDTH + 1.2, WALL_Y + 4.0, 0.6), &"facade_ivory")
	_box("SkylineSouth", Vector3(0.0, WALL_Y * 0.5, DEPTH * 0.5 + 0.3), Vector3(WIDTH + 1.2, WALL_Y, 0.6), &"facade_ivory")
	_box("SkylineWest", Vector3(-WIDTH * 0.5 - 0.3, WALL_Y * 0.5, 0.0), Vector3(0.6, WALL_Y, DEPTH), &"facade_ivory")
	_box("SkylineEast", Vector3(WIDTH * 0.5 + 0.3, WALL_Y * 0.5, 0.0), Vector3(0.6, WALL_Y, DEPTH), &"facade_ivory")

	# High sky-containment roof collider at Y = 14.8m (far above any rooftop/double-jump/wallrun)
	# so mobility abilities can never exit the arena vertically.
	geometry.collider_only_box("SkyContainmentCeiling", Vector3(0.0, WALL_Y + 0.3, 0.0), Vector3(WIDTH + 2.0, 0.6, DEPTH + 2.0))

	# Clean modern skyline architectural trim & glass window bands (offset from wall faces).
	for x: float in [-36.0, -20.0, -4.0, 12.0, 28.0]:
		_box("NorthGlassBand", Vector3(x, 9.5, -36.90), Vector3(10.0, 4.8, 0.14), &"glass_tint", false)
		_box("SouthGlassBand", Vector3(x, 9.5, 36.90), Vector3(10.0, 4.8, 0.14), &"glass_tint", false)
	_box("NorthParapet", Vector3(0.0, 13.8, -36.85), Vector3(89.6, 1.2, 0.24), &"facade_charcoal", false)
	_box("SouthParapet", Vector3(0.0, 13.8, 36.85), Vector3(89.6, 1.2, 0.24), &"facade_charcoal", false)

	for z: float in [-24.0, -8.0, 8.0, 24.0]:
		_box("WestGlassBand", Vector3(-44.90, 9.5, z), Vector3(0.14, 4.8, 10.0), &"glass_tint", false)
		_box("EastGlassBand", Vector3(44.90, 9.5, z), Vector3(0.14, 4.8, 10.0), &"glass_tint", false)
	_box("WestParapet", Vector3(-44.85, 13.8, 0.0), Vector3(0.24, 1.2, 73.6), &"facade_charcoal", false)
	_box("EastParapet", Vector3(44.85, 13.8, 0.0), Vector3(0.24, 1.2, 73.6), &"facade_charcoal", false)


func _build_team_bases() -> void:
	# Team 1 Base (West — Alpha Cobalt Plaza) and Team 2 Base (East — Omega Coral Arcade).
	for team_idx: int in [1, 2]:
		var sx: float = -1.0 if team_idx == 1 else 1.0
		var tag := "Team1" if team_idx == 1 else "Team2"
		var accent: StringName = &"team1_cobalt" if team_idx == 1 else &"team2_coral"

		# Solid architectural privacy screen at X = ±31.0 (Z[-7.5..+7.5]) shields buy zone
		# from long mid-lane sightlines while leaving wide 6.0m north/south exits.
		_box(tag + "PrivacyWall", Vector3(sx * 31.0, 2.2, 0.0), Vector3(0.7, 4.4, 15.0), &"facade_ivory")
		_box(tag + "PrivacyBanner", Vector3(sx * 30.60, 2.8, 0.0), Vector3(0.10, 1.4, 13.4), accent, false)
		_box(tag + "PrivacyInnerTrim", Vector3(sx * 31.40, 3.6, 0.0), Vector3(0.10, 0.45, 13.4), accent, false)

		# Flanking archway piers framing the buy-zone boundary (Z = ±13.6).
		for sz: float in [-1.0, 1.0]:
			_box(tag + "ArchPier", Vector3(sx * 31.0, 2.7, sz * 13.4), Vector3(1.4, 5.4, 1.4), &"facade_charcoal")
			_box(tag + "ArchAccent", Vector3(sx * 31.0, 5.1, sz * 13.4), Vector3(1.52, 0.4, 1.52), accent, false)

		# Overhead architectural pergola header spanning the buy zone (Y = 5.4m, non-blocking).
		_box(tag + "PergolaBeam", Vector3(sx * 31.0, 5.65, 0.0), Vector3(1.1, 0.55, 28.0), &"facade_charcoal")
		_box(tag + "PergolaGlow", Vector3(sx * 31.0, 5.34, 0.0), Vector3(0.35, 0.08, 25.0), &"lamp_sky", false)

		# Back wall team signage & buy-zone floor border trim (0.025m proud, non-solid).
		_box(tag + "BackSign", Vector3(sx * 44.82, 4.2, 0.0), Vector3(0.14, 2.2, 18.0), accent, false)
		_box(tag + "BuyBorderFront", Vector3(sx * 31.8, 0.015, 0.0), Vector3(0.35, 0.03, 26.8), accent, false)
		_box(tag + "BuyBorderN", Vector3(sx * 38.0, 0.015, -13.3), Vector3(12.8, 0.03, 0.35), accent, false)
		_box(tag + "BuyBorderS", Vector3(sx * 38.0, 0.015, 13.3), Vector3(12.8, 0.03, 0.35), accent, false)

		# Mid-transition courtyard approach planter cover between base (X=±31) and courtyard (X=±15).
		_box(tag + "ApproachPlanterN", Vector3(sx * 23.0, 0.65, -7.8), Vector3(3.4, 1.3, 1.8), &"facade_ivory")
		_box(tag + "ApproachHedgeN", Vector3(sx * 23.0, 1.48, -7.8), Vector3(3.0, 0.36, 1.4), &"planter_foliage", false)
		_box(tag + "ApproachPlanterS", Vector3(sx * 23.0, 0.65, 7.8), Vector3(3.4, 1.3, 1.8), &"facade_ivory")
		_box(tag + "ApproachHedgeS", Vector3(sx * 23.0, 1.48, 7.8), Vector3(3.0, 0.36, 1.4), &"planter_foliage", false)


func _build_central_neutral_courtyard() -> void:
	# Contested Central Neutral NPC Courtyard: X[-15..+15], Z[-14..+14].
	# Perimeter courtyard walls (height 3.8m) with 4 wide 7.0m archways so flanks
	# completely bypass neutral NPC aggro while central control stays high-value.
	var wall_h := 3.8
	var t := 0.6

	# West & East courtyard walls (split around Z[-3.5..+3.5] archway)
	for sx: float in [-1.0, 1.0]:
		var wx := sx * 15.0
		_box("CourtSideN", Vector3(wx, wall_h * 0.5, -8.75), Vector3(t, wall_h, 10.5), &"facade_ivory")
		_box("CourtSideS", Vector3(wx, wall_h * 0.5, 8.75), Vector3(t, wall_h, 10.5), &"facade_ivory")
		_box("CourtArchCap", Vector3(wx, 3.65, 0.0), Vector3(0.75, 0.5, 7.4), &"neutral_gold")
		_box("CourtGoldBandN", Vector3(wx - sx * 0.34, 3.45, -8.75), Vector3(0.08, 0.32, 9.8), &"neutral_gold", false)
		_box("CourtGoldBandS", Vector3(wx - sx * 0.34, 3.45, 8.75), Vector3(0.08, 0.32, 9.8), &"neutral_gold", false)

	# North & South courtyard walls (split around X[-3.5..+3.5] archway)
	for sz: float in [-1.0, 1.0]:
		var wz := sz * 14.0
		_box("CourtEndW", Vector3(-9.25, wall_h * 0.5, wz), Vector3(11.5, wall_h, t), &"facade_ivory")
		_box("CourtEndE", Vector3(9.25, wall_h * 0.5, wz), Vector3(11.5, wall_h, t), &"facade_ivory")
		_box("CourtArchCapNS", Vector3(0.0, 3.65, wz), Vector3(7.4, 0.5, 0.75), &"neutral_gold")
		_box("CourtGoldBandW", Vector3(-9.25, 3.45, wz - sz * 0.34), Vector3(10.8, 0.32, 0.08), &"neutral_gold", false)
		_box("CourtGoldBandE", Vector3(9.25, 3.45, wz - sz * 0.34), Vector3(10.8, 0.32, 0.08), &"neutral_gold", false)

	# Central Golden Civic Monument / Fountain Plinth (clean cover + readable centerpiece).
	_box("MonumentBase", Vector3(0.0, 0.65, 0.0), Vector3(4.2, 1.3, 4.2), &"facade_charcoal")
	_box("MonumentCore", Vector3(0.0, 2.0, 0.0), Vector3(2.8, 1.4, 2.8), &"facade_ivory")
	_box("MonumentCrown", Vector3(0.0, 2.95, 0.0), Vector3(3.1, 0.5, 3.1), &"neutral_gold")
	_box("MonumentSpire", Vector3(0.0, 4.1, 0.0), Vector3(0.8, 1.8, 0.8), &"neutral_gold")

	# Four symmetrical courtyard planters (generous >= 4.0m NPC navigation lanes all around).
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box("CourtPlanter", Vector3(sx * 7.2, 0.65, sz * 6.0), Vector3(3.0, 1.3, 1.6), &"facade_ivory")
			_box("CourtHedge", Vector3(sx * 7.2, 1.48, sz * 6.0), Vector3(2.6, 0.36, 1.2), &"planter_foliage", false)

	# Flush golden courtyard floor inlay strips (non-solid, 0.02m proud).
	_box("CourtInlayN", Vector3(0.0, 0.012, -12.8), Vector3(27.0, 0.024, 0.30), &"neutral_gold", false)
	_box("CourtInlayS", Vector3(0.0, 0.012, 12.8), Vector3(27.0, 0.024, 0.30), &"neutral_gold", false)
	_box("CourtInlayW", Vector3(-13.8, 0.012, 0.0), Vector3(0.30, 0.024, 25.4), &"neutral_gold", false)
	_box("CourtInlayE", Vector3(13.8, 0.012, 0.0), Vector3(0.30, 0.024, 25.4), &"neutral_gold", false)


func _build_north_shop_promenade() -> void:
	# North Flank: Mint-accent modern boutiques with walkable interiors, rooftop balconies (Y=3.6m),
	# walkable ramps, double-jump awning ledges, and overlooking courtyard sightlines!
	for sx: float in [-1.0, 1.0]:
		var side := "NW" if sx < 0.0 else "NE"
		var cx := sx * 21.5
		var cz := -21.5
		_build_flank_shop(side + "Shop", cx, cz, -1.0, sx, &"shop_mint")

	# Mid-North inner walkway cover kiosks (safe ground route bypassing canal & courtyard).
	_box("NorthWalkKiosk", Vector3(0.0, 1.2, -20.5), Vector3(3.6, 2.4, 2.0), &"shop_mint")
	_box("NorthWalkKioskCap", Vector3(0.0, 2.55, -20.5), Vector3(4.0, 0.3, 2.4), &"facade_charcoal", false)

	# Upper rooftop balconies extending over the courtyard edge (X = ±14..±16, Z = -17..-14.5)
	# with waist-high parapets and wide central sky-sightline.
	for sx: float in [-1.0, 1.0]:
		var side := "NW" if sx < 0.0 else "NE"
		_box(side + "OverlookDeck", Vector3(sx * 12.5, BALCONY_Y - 0.2, -16.8), Vector3(7.4, 0.4, 4.4), &"balcony_deck")
		_box(side + "OverlookPillar", Vector3(sx * 9.3, (BALCONY_Y - 0.4) * 0.5, -18.5), Vector3(0.55, BALCONY_Y - 0.4, 0.55), &"facade_charcoal")
		_box(side + "OverlookRailS", Vector3(sx * 12.5, BALCONY_Y + 0.45, -14.7), Vector3(7.0, 0.9, 0.22), &"facade_charcoal")
		_box(side + "OverlookRailIn", Vector3(sx * 8.9, BALCONY_Y + 0.45, -16.8), Vector3(0.22, 0.9, 4.0), &"facade_charcoal")


func _build_south_market_alley() -> void:
	# South Flank: Ochre-accent urban market halls with walkable interiors, rooftop balconies (Y=3.6m),
	# a sleek elevated balcony overpass across X[-9..+9], and ground-level tactical market stalls.
	for sx: float in [-1.0, 1.0]:
		var side := "SW" if sx < 0.0 else "SE"
		var cx := sx * 21.5
		var cz := 21.5
		_build_flank_shop(side + "Market", cx, cz, 1.0, sx, &"shop_ochre")

		_box(side + "OverlookDeck", Vector3(sx * 12.5, BALCONY_Y - 0.2, 16.8), Vector3(7.4, 0.4, 4.4), &"balcony_deck")
		_box(side + "OverlookPillar", Vector3(sx * 9.3, (BALCONY_Y - 0.4) * 0.5, 18.5), Vector3(0.55, BALCONY_Y - 0.4, 0.55), &"facade_charcoal")
		_box(side + "OverlookRailN", Vector3(sx * 12.5, BALCONY_Y + 0.45, 14.7), Vector3(7.0, 0.9, 0.22), &"facade_charcoal")

	# Sleek South Elevated Overpass linking SW Market Rooftop <-> SE Market Rooftop!
	_box("SouthRooftopBridge", Vector3(0.0, BALCONY_Y - 0.2, 17.0), Vector3(17.8, 0.4, 3.0), &"balcony_deck")
	_box("SouthBridgeRailN", Vector3(0.0, BALCONY_Y + 0.45, 15.6), Vector3(17.2, 0.9, 0.2), &"facade_charcoal")
	_box("SouthBridgeRailS", Vector3(0.0, BALCONY_Y + 0.45, 18.4), Vector3(17.2, 0.9, 0.2), &"facade_charcoal")

	# Ground-level South Market Alley cover (mid pavilion + staggered urban planters).
	_box("SouthMidPavilion", Vector3(0.0, 1.4, 26.8), Vector3(5.0, 2.8, 3.4), &"shop_ochre")
	_box("SouthMidRoof", Vector3(0.0, 2.95, 26.8), Vector3(5.6, 0.3, 4.0), &"facade_charcoal", false)
	for sx: float in [-1.0, 1.0]:
		_box("SouthAlleyPlanter", Vector3(sx * 10.5, 0.65, 31.8), Vector3(3.4, 1.3, 1.8), &"facade_ivory")
		_box("SouthAlleyHedge", Vector3(sx * 10.5, 1.48, 31.8), Vector3(3.0, 0.36, 1.4), &"planter_foliage", false)
		_box("SouthOuterCover", Vector3(sx * 35.5, 0.85, 32.5), Vector3(2.4, 1.7, 3.6), &"facade_ivory")


func _build_flank_shop(
	id: String,
	cx: float,
	cz: float,
	flank_sign_z: float,
	side_sign_x: float,
	accent: StringName
) -> void:
	# 11m (X) x 9m (Z) walk-through urban shop with rooftop balcony at Y = 3.6m,
	# open arches on all 4 sides, exterior ramp along the outer flank side,
	# and a double-jump awning ledge (Y = 2.0m) on the team-approach face!
	var deck_y := BALCONY_Y
	# Rooftop balcony deck (ceiling underside at Y = 3.2m -> generous 1.4m headroom above standing player).
	_box(id + "RoofDeck", Vector3(cx, deck_y - 0.2, cz), Vector3(11.0, 0.4, 9.0), &"balcony_deck")
	# Four robust corner columns leaving wide 5.6m (X) and 4.4m (Z) open shopfront passages!
	for px: float in [-4.7, 4.7]:
		for pz: float in [-3.7, 3.7]:
			_box(id + "CornerCol", Vector3(cx + px, (deck_y - 0.4) * 0.5, cz + pz), Vector3(1.5, deck_y - 0.4, 1.5), &"facade_ivory")
	# Inner courtyard-side storefront display wall + courtyard-corner baffle shields flank shop interiors
	# from diagonal neutral courtyard LOS while keeping wide >=4.2m doorways along the flank route.
	_box(id + "InnerShopWall", Vector3(cx, (deck_y - 0.4) * 0.5, cz - flank_sign_z * 4.25), Vector3(8.0, deck_y - 0.4, 0.45), &"facade_ivory")
	_box(id + "InnerCornerBaffle", Vector3(cx - side_sign_x * 5.2, (deck_y - 0.4) * 0.5, cz - flank_sign_z * 2.85), Vector3(0.55, deck_y - 0.4, 3.1), &"facade_ivory")
	# Colored storefront fascia band along top of shopfront (non-solid trim).
	_box(id + "FasciaOuter", Vector3(cx, deck_y - 0.15, cz + flank_sign_z * 4.56), Vector3(10.8, 0.45, 0.10), accent, false)
	_box(id + "FasciaTeam", Vector3(cx + side_sign_x * 5.56, deck_y - 0.15, cz), Vector3(0.10, 0.45, 8.8), accent, false)

	# Double-jump stepping awning ledge on outer team-facing side (bottom Y = 2.11m clears standing players,
	# top Y = 2.39m is an easy jump/double-jump step up to the Y = 3.6m roof!).
	_box(id + "JumpAwning", Vector3(cx + side_sign_x * 6.3, 2.25, cz), Vector3(1.6, 0.28, 4.4), accent)

	# Rooftop safety parapets (leave ramp landing and inner courtyard-overlook walkway completely open!).
	_box(id + "RoofRailTeam", Vector3(cx + side_sign_x * 5.38, deck_y + 0.45, cz), Vector3(0.24, 0.9, 8.4), &"facade_charcoal")
	_box(id + "RoofRailInnerZ", Vector3(cx + side_sign_x * 2.5, deck_y + 0.45, cz - flank_sign_z * 4.38), Vector3(5.4, 0.9, 0.24), &"facade_charcoal")
	_box(id + "RoofCoverBox", Vector3(cx + side_sign_x * 1.4, deck_y + 0.65, cz), Vector3(2.0, 1.3, 2.2), accent)

	# Smooth walkable ramp climbing up to the rooftop balcony along outer Z edge (length 8.6m -> slope 22.7 deg).
	var ramp_z := cz + flank_sign_z * 6.1
	var ramp_start_x := cx + side_sign_x * 10.6
	var ramp_end_x := cx + side_sign_x * 2.0
	geometry.ramp(
		id + "RoofRamp",
		Vector3(ramp_start_x, 0.0, ramp_z),
		Vector3(ramp_end_x, deck_y, ramp_z),
		3.0,
		&"balcony_deck",
		true
	)
	# Landing pad joining top of ramp smoothly into rooftop deck.
	_box(id + "RampLanding", Vector3(cx + side_sign_x * 0.4, deck_y - 0.2, ramp_z), Vector3(3.6, 0.4, 3.2), &"balcony_deck")
	_box(id + "LandingPillar", Vector3(cx - side_sign_x * 1.1, (deck_y - 0.4) * 0.5, ramp_z + flank_sign_z * 1.2), Vector3(0.5, deck_y - 0.4, 0.5), &"facade_charcoal")


func _build_wallrun_surfaces() -> void:
	# 8 clean, flush, high-contrast cyan-chevron wallrun panels marked with
	# group `ballistic_wallrun_surface` directly on each StaticBody3D collider!
	var wg: Array[StringName] = [&"ballistic_wallrun_surface"]

	# 1. Iconic North Wallrun Express Canal Panel (spans the entire 14m chasm with approach margins!).
	_box("Wallrun_NorthChasm", Vector3(0.0, 2.2, -36.70), Vector3(20.0, 4.2, 0.45), &"wallrun_cyan", true, wg)

	# 2 & 3. North-West & North-East Outer Rollout Panels (fast opening flanks from bases).
	_box("Wallrun_NW_Rollout", Vector3(-34.0, 2.0, -36.70), Vector3(11.0, 3.6, 0.45), &"wallrun_cyan", true, wg)
	_box("Wallrun_NE_Rollout", Vector3(34.0, 2.0, -36.70), Vector3(11.0, 3.6, 0.45), &"wallrun_cyan", true, wg)

	# 4 & 5. North Courtyard Outer Flank Panels (flanking the North Archway cleanly).
	_box("Wallrun_NW_Courtyard", Vector3(-9.2, 1.9, -14.48), Vector3(9.6, 3.2, 0.36), &"wallrun_cyan", true, wg)
	_box("Wallrun_NE_Courtyard", Vector3(9.2, 1.9, -14.48), Vector3(9.6, 3.2, 0.36), &"wallrun_cyan", true, wg)

	# 6. South Market Alley Express Wallrun Panel (outer south urban wall).
	_box("Wallrun_SouthAlley", Vector3(0.0, 2.0, 36.70), Vector3(16.0, 3.6, 0.45), &"wallrun_cyan", true, wg)

	# 7 & 8. South Courtyard Outer Flank Panels (flanking the South Archway cleanly).
	_box("Wallrun_SW_Courtyard", Vector3(-9.2, 1.9, 14.48), Vector3(9.6, 3.2, 0.36), &"wallrun_cyan", true, wg)
	_box("Wallrun_SE_Courtyard", Vector3(9.2, 1.9, 14.48), Vector3(9.6, 3.2, 0.36), &"wallrun_cyan", true, wg)


func _build_lighting() -> void:
	# Crisp modern daylight urban atmosphere — 4 lights total, zero shadow maps, zero postprocessing.
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.55, 0.72, 0.88)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.84, 0.88, 0.94)
	environment.ambient_light_energy = 0.90
	env.environment = environment
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.name = "SkylineSun"
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.98, 0.94)
	sun.light_energy = 1.20
	sun.shadow_enabled = false
	add_child(sun)

	var zones: Array[Dictionary] = [
		{"name": "Team1BaseLight", "pos": Vector3(-37.0, 4.8, 0.0), "color": Color(0.62, 0.82, 1.0), "range": 18.0},
		{"name": "CentralCourtyardLight", "pos": Vector3(0.0, 5.5, 0.0), "color": Color(1.0, 0.92, 0.74), "range": 22.0},
		{"name": "Team2BaseLight", "pos": Vector3(37.0, 4.8, 0.0), "color": Color(1.0, 0.72, 0.64), "range": 18.0},
	]
	for spec in zones:
		var lamp := OmniLight3D.new()
		lamp.name = spec["name"]
		lamp.position = spec["pos"]
		lamp.light_color = spec["color"]
		lamp.light_energy = 0.75
		lamp.omni_range = spec["range"]
		lamp.omni_attenuation = 1.5
		lamp.shadow_enabled = false
		add_child(lamp)


func _collect_contract_nodes() -> void:
	spawn_points.clear()
	spawn_teams.clear()
	team_1_markers.clear()
	team_2_markers.clear()
	neutral_markers.clear()

	for child in _collect_markers_in_group(&"ballistic_team_1_spawn"):
		team_1_markers.append(child)
		spawn_points.append(child.global_transform)
		spawn_teams.append(1)

	for child in _collect_markers_in_group(&"ballistic_team_2_spawn"):
		team_2_markers.append(child)
		spawn_points.append(child.global_transform)
		spawn_teams.append(2)

	for child in _collect_markers_in_group(&"ballistic_neutral_spawn"):
		neutral_markers.append(child)


func _collect_markers_in_group(group_name: StringName) -> Array[Marker3D]:
	var found: Array[Marker3D] = []
	_walk_markers(self, group_name, found)
	return found


func _walk_markers(node: Node, group_name: StringName, out: Array[Marker3D]) -> void:
	if node is Marker3D and node.is_in_group(group_name):
		out.append(node as Marker3D)
	for child in node.get_children():
		_walk_markers(child, group_name, out)


func _wire_fall_recovery() -> void:
	# Map-local fall recovery helper: if a player falls into the North Wallrun Canal
	# (or somehow clips below the deck), teleport cleanly to the nearest safe pad.
	if Engine.is_editor_hint():
		return
	var fall_root := get_node_or_null("FallRecovery")
	if fall_root == null:
		return
	for child in fall_root.get_children():
		if child is Area3D:
			var area := child as Area3D
			if not area.body_entered.is_connected(_on_fall_body_entered):
				area.body_entered.connect(_on_fall_body_entered)


func _on_fall_body_entered(body: Node3D) -> void:
	if not (body is CharacterBody3D):
		return
	var player_body := body as CharacterBody3D
	var best_pos := recovery_points[0]
	var best_dist := INF
	for pt in recovery_points:
		var d := player_body.global_position.distance_squared_to(pt)
		if d < best_dist:
			best_dist = d
			best_pos = pt
	player_body.global_position = best_pos
	player_body.velocity = Vector3.ZERO


func _register_routes() -> void:
	routes.clear()
	spawn_routes.clear()

	routes["north_promenade_ground"] = PackedVector3Array([
		Vector3(-34.0, 0.0, -21.5),
		Vector3(-21.5, 0.0, -21.5),
		Vector3(-12.0, 0.0, -20.5),
		Vector3(-4.0, 0.0, -24.0),
		Vector3(4.0, 0.0, -24.0),
		Vector3(12.0, 0.0, -20.5),
		Vector3(21.5, 0.0, -21.5),
		Vector3(34.0, 0.0, -21.5),
	])
	routes["south_market_ground"] = PackedVector3Array([
		Vector3(-34.0, 0.0, 21.5),
		Vector3(-21.5, 0.0, 21.5),
		Vector3(-11.0, 0.0, 21.5),
		Vector3(0.0, 0.0, 21.5),
		Vector3(11.0, 0.0, 21.5),
		Vector3(21.5, 0.0, 21.5),
		Vector3(34.0, 0.0, 21.5),
	])
	routes["central_courtyard_ew"] = PackedVector3Array([
		Vector3(-34.0, 0.0, -10.5),
		Vector3(-27.0, 0.0, -10.5),
		Vector3(-27.0, 0.0, 0.0),
		Vector3(-11.0, 0.0, 0.0),
		Vector3(-4.5, 0.0, 0.0),
		Vector3(-4.5, 0.0, 4.5),
		Vector3(4.5, 0.0, 4.5),
		Vector3(4.5, 0.0, 0.0),
		Vector3(11.0, 0.0, 0.0),
		Vector3(27.0, 0.0, 0.0),
		Vector3(27.0, 0.0, -10.5),
		Vector3(34.0, 0.0, -10.5),
	])
	routes["central_courtyard_ns"] = PackedVector3Array([
		Vector3(0.0, 0.0, -24.0),
		Vector3(-3.2, 0.0, -24.0),
		Vector3(-3.2, 0.0, -17.5),
		Vector3(0.0, 0.0, -17.5),
		Vector3(0.0, 0.0, -10.0),
		Vector3(-4.5, 0.0, -4.5),
		Vector3(-4.5, 0.0, 4.5),
		Vector3(0.0, 0.0, 10.0),
		Vector3(0.0, 0.0, 21.5),
	])
	routes["west_base_circulation"] = PackedVector3Array([
		Vector3(-34.0, 0.0, -27.6),
		Vector3(-34.0, 0.0, -21.5),
		Vector3(-34.0, 0.0, -10.5),
		Vector3(-34.0, 0.0, 10.5),
		Vector3(-34.0, 0.0, 21.5),
		Vector3(-34.0, 0.0, 27.6),
	])
	routes["east_base_circulation"] = PackedVector3Array([
		Vector3(34.0, 0.0, -27.6),
		Vector3(34.0, 0.0, -21.5),
		Vector3(34.0, 0.0, -10.5),
		Vector3(34.0, 0.0, 10.5),
		Vector3(34.0, 0.0, 21.5),
		Vector3(34.0, 0.0, 27.6),
	])
	routes["nw_shop_rooftop"] = PackedVector3Array([
		Vector3(-34.0, 0.0, -27.6),
		Vector3(-32.1, 0.0, -27.6),
		Vector3(-23.5, BALCONY_Y, -27.6),
		Vector3(-21.9, BALCONY_Y, -27.6),
		Vector3(-21.9, BALCONY_Y, -24.0),
		Vector3(-18.5, BALCONY_Y, -21.5),
		Vector3(-18.5, BALCONY_Y, -17.5),
		Vector3(-12.5, BALCONY_Y, -16.8),
	])
	routes["ne_shop_rooftop"] = PackedVector3Array([
		Vector3(34.0, 0.0, -27.6),
		Vector3(32.1, 0.0, -27.6),
		Vector3(23.5, BALCONY_Y, -27.6),
		Vector3(21.9, BALCONY_Y, -27.6),
		Vector3(21.9, BALCONY_Y, -24.0),
		Vector3(18.5, BALCONY_Y, -21.5),
		Vector3(18.5, BALCONY_Y, -17.5),
		Vector3(12.5, BALCONY_Y, -16.8),
	])
	routes["south_rooftop_skywalk"] = PackedVector3Array([
		Vector3(-34.0, 0.0, 27.6),
		Vector3(-32.1, 0.0, 27.6),
		Vector3(-23.5, BALCONY_Y, 27.6),
		Vector3(-21.9, BALCONY_Y, 27.6),
		Vector3(-21.9, BALCONY_Y, 24.0),
		Vector3(-18.5, BALCONY_Y, 21.5),
		Vector3(-18.5, BALCONY_Y, 17.0),
		Vector3(0.0, BALCONY_Y, 17.0),
		Vector3(18.5, BALCONY_Y, 17.0),
		Vector3(18.5, BALCONY_Y, 21.5),
		Vector3(21.9, BALCONY_Y, 24.0),
		Vector3(21.9, BALCONY_Y, 27.6),
		Vector3(23.5, BALCONY_Y, 27.6),
		Vector3(32.1, 0.0, 27.6),
		Vector3(34.0, 0.0, 27.6),
	])

	# Connect every team spawn into the base circulation routes.
	for m in team_1_markers:
		var p := Vector3(m.global_position.x, 0.0, m.global_position.z)
		spawn_routes.append(PackedVector3Array([p, Vector3(-34.0, 0.0, p.z)]))
	for m in team_2_markers:
		var p := Vector3(m.global_position.x, 0.0, m.global_position.z)
		spawn_routes.append(PackedVector3Array([p, Vector3(34.0, 0.0, p.z)]))
