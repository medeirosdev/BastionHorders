extends SceneTree
## Vitrine dos modelos: monta unidades e estruturas de uma facção e salva uma
## captura. Uso:
##   godot --path . --script tools/vitrine.gd -- --faccao=humanos --saida=x.png [--modo=unidades|estruturas|torres]

var _quadros := 0
var _saida := "vitrine.png"


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_saida = args.get("saida", "vitrine.png")
	var faccao: String = args.get("faccao", "humanos")
	var modo: String = args.get("modo", "unidades")
	var cor := Dados.CORES[int(args.get("cor", "0"))]

	var raiz := Node3D.new()
	root.add_child(raiz)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#20242c")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#8a96aa")
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.glow_enabled = true
	raiz.add_child(env)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-55, -35, 0)
	sol.shadow_enabled = true
	sol.light_energy = 1.3
	raiz.add_child(sol)
	var chao := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	chao.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#4a6a3a")
	chao.material_override = mat
	raiz.add_child(chao)

	var x := 0.0
	if modo == "comuns":
		# grade: uma linha por facção com as torres comuns
		var faccoes: PackedStringArray = String(args.get("faccoes", faccao)).split(",")
		var z := 0.0
		for f in faccoes:
			x = 0.0
			for t: String in TorresVoxel.COMUNS:
				var e := ModelosRTS.estrutura(t, f, cor)
				var mi := MeshInstance3D.new()
				mi.mesh = e["base"]
				mi.position = Vector3(x, 0, z - 1.0)
				raiz.add_child(mi)
				if e["topo"] != null:
					var tp := MeshInstance3D.new()
					tp.mesh = e["topo"]
					tp.position = Vector3(x + 1.0, e["altura_topo"], z)
					tp.rotation.y = 0.7
					raiz.add_child(tp)
				x += 3.0
			z += 5.0
		chao.position = Vector3(x * 0.5, 0, z * 0.5)
		_camera(raiz, Vector3(x * 0.5 - 1.0, 9.0 + z * 0.75, z + 8.0), Vector3(x * 0.5 - 1.0, 1.5, z * 0.5 - 1.5))
	elif modo == "unidades":
		for u: String in Dados.FACCOES[faccao]["unidades"] + ["eco"]:
			var info: Dictionary = Dados.UNIDADES[u]
			var rig := ModelosRTS.rig_unidade(info["modelo"], cor)
			rig.scale = Vector3.ONE * info.get("escala", 1.0)
			rig.position = Vector3(x, 0, 0)
			rig.rotation.y = 0.5
			raiz.add_child(rig)
			x += 2.2
		_camera(raiz, Vector3(x * 0.5 - 1.1, 4.0, 10.5), Vector3(x * 0.5 - 1.1, 0.7, 0))
	else:
		var lista: Array = Dados.itens_aba(0, faccao) if modo == "estruturas" else Dados.itens_aba(3, faccao)
		for t: String in lista:
			if not Dados.ESTRUTURAS.has(t):
				continue  # a aba Base também lista unidades (caravana, barco)
			var e := ModelosRTS.estrutura(t, faccao, cor)
			var tam: Vector2i = Dados.ESTRUTURAS[t]["tam"]
			var mi := MeshInstance3D.new()
			mi.mesh = e["base"]
			mi.position = Vector3(x, 0, -tam.y * 0.5)
			raiz.add_child(mi)
			if e["topo"] != null:
				var tp := MeshInstance3D.new()
				tp.mesh = e["topo"]
				tp.position = Vector3(x + tam.x * 0.5, e["altura_topo"], 0)
				tp.rotation.y = 0.6
				raiz.add_child(tp)
			x += tam.x + 1.2
		# barreiras numa linha
		if modo == "torres":
			var z := 4.0
			for b: String in Dados.itens_aba(2, faccao):
				var m := ModelosRTS.barreira(b, faccao, cor)
				for i in 4:
					var p := MeshInstance3D.new()
					p.mesh = m["poste"]
					p.position = Vector3(i + 0.5, 0, z)
					raiz.add_child(p)
					if m["braco"] != null and i < 3:
						var br := MeshInstance3D.new()
						br.mesh = m["braco"]
						br.position = Vector3(i + 0.5, 0, z)
						raiz.add_child(br)
				z += 1.6
			var mina := MeshInstance3D.new()
			mina.mesh = ModelosRTS.malha("mina")
			mina.position = Vector3(7, 0, 6)
			raiz.add_child(mina)
			for i in 3:
				var a := MeshInstance3D.new()
				a.mesh = ModelosRTS.malha("arvore_%d" % i if i < 3 else "pinheiro_0")
				a.position = Vector3(11 + i * 2.0, 0, 5.5)
				raiz.add_child(a)
		_camera(raiz, Vector3(x * 0.5, 11, 15), Vector3(x * 0.5, 1.0, 2))


func _camera(raiz: Node3D, pos: Vector3, alvo: Vector3) -> void:
	var cam := Camera3D.new()
	cam.fov = 45
	raiz.add_child(cam)
	cam.look_at_from_position(pos, alvo)


func _process(_d: float) -> bool:
	_quadros += 1
	if _quadros == 12:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(_saida)
		print("captura: ", _saida)
		return true
	return false
