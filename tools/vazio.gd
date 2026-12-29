extends Node3D
var t := 0.0
var n := 0
func _ready() -> void:
	var c := Camera3D.new()
	add_child(c)
func _process(d: float) -> void:
	t += d
	n += 1
	if t > 5.0:
		print("fps vazio: %.1f  process %.1f ms" % [n / t, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
		get_tree().quit()
