class_name ArsenalAudio
extends RefCounted
## Original short synthesized clips; one primary and one feedback voice per weapon.
const CLIPS := {
	&"blade": preload("res://audio/blade.wav"),
	&"boosted": preload("res://audio/boosted.wav"),
	&"charge_1": preload("res://audio/charge_1.wav"),
	&"charge_2": preload("res://audio/charge_2.wav"),
	&"charge_3": preload("res://audio/charge_3.wav"),
	&"charge_start": preload("res://audio/charge_start.wav"),
	&"energy": preload("res://audio/energy.wav"),
	&"impact": preload("res://audio/impact.wav"),
	&"poison": preload("res://audio/poison.wav"),
	&"reaper": preload("res://audio/reaper.wav"),
	&"reload": preload("res://audio/reload.wav"),
	&"reload_finish": preload("res://audio/reload_finish.wav"),
	&"revolver": preload("res://audio/revolver.wav"),
	&"rifle": preload("res://audio/rifle.wav"),
	&"sniper": preload("res://audio/sniper.wav"),
}


static func play(voice: AudioStreamPlayer3D, cue: StringName) -> void:
	var clip: AudioStream = CLIPS.get(cue)
	if clip == null:
		return
	voice.stream = clip
	voice.play()
