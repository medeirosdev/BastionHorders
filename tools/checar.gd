extends SceneTree
## Carrega todos os scripts e mostra os erros de compilação.
func _init() -> void:
	var pastas := ["res://scripts", "res://scenes", "res://tools"]
	while not pastas.is_empty():
		var p: String = pastas.pop_back()
		for d in DirAccess.get_directories_at(p):
			pastas.append(p + "/" + d)
		for f in DirAccess.get_files_at(p):
			if f.ends_with(".gd") and f != "checar.gd":
				var s = load(p + "/" + f)
				if s == null:
					print("FALHOU: ", p + "/" + f)
	quit()
