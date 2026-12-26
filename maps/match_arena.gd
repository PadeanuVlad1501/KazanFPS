class_name MatchArena
extends Node3D
## Map-facing contract; the match owns spawn selection and player lifecycle.
## Spawn transforms are world-space feet transforms, with matching team preferences.
var spawn_points: Array[Transform3D] = []
var spawn_teams: Array[int] = []
