class_name MatchRules
extends RefCounted

var settings: MatchSettings = MatchSettings.new()
var scores: Dictionary[int, int] = {}
var teams: Dictionary[int, int] = {}
var team_scores: Dictionary[int, int] = {1: 0, 2: 0}
var active: bool = false
var winner_id: int = 0
var seconds_remaining: float = 0.0
var sudden_death: bool = false

func start(ids: Array[int], assigned_teams: Dictionary[int, int], config: MatchSettings) -> bool:
	if ids.size() < 2 or ids.size() > 4:
		return false
	# TDM and Ballistic: balanced 1v1 or 2v2 only.
	if config.mode != MatchSettings.Mode.FFA:
		if ids.size() == 3:
			return false
		var counts := {1: 0, 2: 0}
		for id in ids:
			var team := int(assigned_teams.get(id, 0))
			if not counts.has(team):
				return false
			counts[team] += 1
		if counts[1] != counts[2]:
			return false
	settings = config.duplicate() as MatchSettings
	scores.clear()
	teams = assigned_teams.duplicate()
	team_scores = {1: 0, 2: 0}
	for id in ids:
		scores[id] = 0
	active = true
	winner_id = 0
	seconds_remaining = settings.time_limit
	sudden_death = false
	return true

func record_kill(victim: int, source: int) -> bool:
	if not active or source == victim or not scores.has(source) or not scores.has(victim):
		return false
	if settings.mode == MatchSettings.Mode.TDM and teams[source] == teams[victim]:
		return false
	scores[source] += 1
	var scorer := source
	var score := scores[source]
	if settings.mode == MatchSettings.Mode.TDM:
		scorer = teams[source]
		team_scores[scorer] += 1
		score = team_scores[scorer]
	if sudden_death or score >= settings.kill_limit:
		_finish(scorer)
	return true

func tick(delta: float) -> void:
	if not active or settings.time_limit <= 0.0 or sudden_death:
		return
	seconds_remaining = maxf(0.0, seconds_remaining - delta)
	if seconds_remaining > 0.0:
		return
	var values: Dictionary = team_scores if settings.mode == MatchSettings.Mode.TDM else scores
	var best := -1
	var leaders: Array[int] = []
	for id in values:
		var score: int = values[id]
		if score > best:
			best = score
			leaders.assign([id])
		elif score == best:
			leaders.append(id)
	if leaders.size() == 1:
		_finish(leaders[0])
	else:
		sudden_death = true

func _finish(id: int) -> void:
	winner_id = id
	active = false
