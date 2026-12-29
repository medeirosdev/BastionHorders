extends Node
## Carrega todos os scripts com os autoloads ativos e mostra os erros de
## compilação. Uso: godot --headless --path . res://tools/checar_cena.tscn
func _ready() -> void:
	var pastas := ["res://scripts", "res://scenes", "res://tools"]
	var falhas := 0
	while not pastas.is_empty():
		var p: String = pastas.pop_back()
		for d in DirAccess.get_directories_at(p):
			pastas.append(p + "/" + d)
		for f in DirAccess.get_files_at(p):
			if f.ends_with(".gd") and not f.begins_with("checar"):
				var s = load(p + "/" + f)
				if s == null:
					falhas += 1
					print("FALHOU: ", p + "/" + f)
	print("checagem: %d falhas" % falhas)
	get_tree().quit()
