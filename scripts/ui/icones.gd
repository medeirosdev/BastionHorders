class_name Icones
extends Node
## Retratos dos itens (unidades e prédios) renderizados a partir dos próprios
## modelos voxel, num SubViewport escondido com fundo transparente.
##
## `Icones.obter(tipo, faccao, cor)` devolve a textura pronta ou null (e põe o
## pedido na fila; um por vez, a cada poucos quadros). O nó precisa estar na
## árvore (a partida cria um).

const TAM := 112

static var _instancia: Icones
static var _cache: Dictionary = {}

var _vp: SubViewport
var _camera: Camera3D
var _palco: Node3D
var _fila: Array = []  # [chave, tipo, faccao, cor]
var _na_fila: Dictionary = {}
var _ocupado := false


static func obter(tipo: String, faccao: String, cor: Color) -> Texture2D:
	var chave := "%s|%s|%s" % [tipo, faccao, cor.to_html()]
	if _cache.has(chave):
		return _cache[chave]
	if _instancia and not _instancia._na_fila.has(chave):
		_instancia._na_fila[chave] = true
		_instancia._fila.append([chave, tipo, faccao, cor])
	return null


func _ready() -> void:
	_instancia = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vp = SubViewport.new()
	_vp.size = Vector2i(TAM, TAM)
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b8c4d8")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-40, -30, 0)
	sol.light_energy = 1.4
	_vp.add_child(sol)
	var contra := DirectionalLight3D.new()
	contra.rotation_degrees = Vector3(-20, 150, 0)
	contra.light_energy = 0.5
	contra.light_color = Color("#a8c8ff")
	_vp.add_child(contra)
	_camera = Camera3D.new()
	_camera.fov = 28.0
	_vp.add_child(_camera)


func _exit_tree() -> void:
	if _instancia == self:
		_instancia = null


func _process(_delta: float) -> void:
	if _ocupado or _fila.is_empty():
		return
	_renderizar(_fila.pop_front())


func _renderizar(pedido: Array) -> void:
	_ocupado = true
	var chave: String = pedido[0]
	var tipo: String = pedido[1]
	var faccao: String = pedido[2]
	var cor: Color = pedido[3]
	if _palco:
		_palco.free()
	_palco = Node3D.new()
	_vp.add_child(_palco)
	if Dados.eh_unidade(tipo):
		var inf: Dictionary = Dados.UNIDADES[tipo]
		var rig := ModelosRTS.rig_unidade(inf["modelo"], cor)
		rig.set_process(false)
		_palco.add_child(rig)
	elif Dados.ESTRUTURAS.has(tipo):
		var inf: Dictionary = Dados.ESTRUTURAS[tipo]
		if inf["categoria"] == "barreira":
			var m := ModelosRTS.barreira(tipo, faccao, cor)
			_mi(m["poste"], Vector3.ZERO)
			if m["braco"] != null:
				_mi(m["braco"], Vector3.ZERO)
				var outro := _mi(m["braco"], Vector3.ZERO)
				outro.rotation.y = PI
		else:
			var m := ModelosRTS.estrutura(tipo, faccao, cor)
			var tam: Vector2i = inf["tam"]
			_mi(m["base"], Vector3(-tam.x * 0.5, 0, -tam.y * 0.5))
			if m["topo"] != null:
				_mi(m["topo"], Vector3(0, m["altura_topo"], 0)).rotation.y = -0.6
	# enquadra pelo AABB de todas as malhas
	var caixa := AABB()
	var primeira := true
	for f in _palco.find_children("*", "MeshInstance3D", true, false):
		var mi := f as MeshInstance3D
		if mi.mesh == null:
			continue
		var a := mi.global_transform * mi.mesh.get_aabb()
		caixa = a if primeira else caixa.merge(a)
		primeira = false
	var centro := caixa.get_center()
	var raio := maxf(0.3, caixa.size.length() * 0.5)
	var dist := raio / sin(deg_to_rad(_camera.fov * 0.5)) * 0.92
	var dir := Vector3(0.75, 0.62, 1.0).normalized()
	_camera.look_at_from_position(centro + dir * dist, centro, Vector3.UP)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	_cache[chave] = ImageTexture.create_from_image(img)
	_ocupado = false


func _mi(malha: Mesh, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	mi.position = pos
	_palco.add_child(mi)
	return mi
