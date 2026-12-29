class_name Efeitos
extends RefCounted
## Efeitos visuais curtos: anéis no chão, explosões, raios, chamas, cura.

static var _quad_chao: QuadMesh
static var _mat_anel: ShaderMaterial
static var _cubo_part: BoxMesh


static func criar_anel(diametro: float, cor: Color, alfa: float, camada: int) -> MeshInstance3D:
	if _quad_chao == null:
		_quad_chao = QuadMesh.new()
		_quad_chao.size = Vector2.ONE
		_quad_chao.orientation = PlaneMesh.FACE_Y
		_mat_anel = ShaderMaterial.new()
		_mat_anel.shader = load("res://assets/shaders/anel.gdshader")
	var mi := MeshInstance3D.new()
	mi.mesh = _quad_chao
	mi.material_override = _mat_anel
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(diametro, 1, diametro)
	mi.position.y = 0.04
	mi.layers = 1 << (camada - 1)
	mi.set_instance_shader_parameter("cor", Color(cor.r, cor.g, cor.b, alfa))
	return mi


static func _cubo() -> BoxMesh:
	if _cubo_part == null:
		_cubo_part = BoxMesh.new()
		_cubo_part.size = Vector3.ONE * 0.08
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_cubo_part.material = mat
	return _cubo_part


static func _particulas(pai: Node, pos: Vector3, cor: Color, qtd: int, vel: float, vida: float, gravidade := -6.0, escala := 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = qtd
	p.lifetime = vida
	p.mesh = _cubo()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.2
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = vel * 0.4
	p.initial_velocity_max = vel
	p.gravity = Vector3(0, gravidade, 0)
	p.scale_amount_min = escala * 0.6
	p.scale_amount_max = escala * 1.4
	p.color = cor
	pai.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


static func explosao(partida: Partida, pos: Vector3, raio: float, cor: Color) -> void:
	_particulas(partida.mundo, pos, cor, int(10 + raio * 10), 2.5 + raio * 2.0, 0.6, -7.0, 1.0 + raio * 0.3)
	if raio >= 1.4:
		partida.tremer(pos, minf(0.6, raio * 0.12))
	if raio >= 1.0:
		var luz := OmniLight3D.new()
		luz.light_color = cor
		luz.omni_range = raio * 3.0
		luz.light_energy = 3.0
		partida.mundo.add_child(luz)
		luz.global_position = pos + Vector3(0, 0.6, 0)
		var tw := luz.create_tween()
		tw.tween_property(luz, "light_energy", 0.0, 0.3)
		tw.tween_callback(luz.queue_free)


static func poeira(partida: Partida, pos: Vector3, tamanho: float) -> void:
	_particulas(partida.mundo, pos + Vector3(0, 0.3, 0), Color("#8a7a66"), int(20 + tamanho * 8), 2.0, 1.2, -1.5, 2.0)


## Explosão da bomba de elixir: clarão rosa, anel de choque e fumaça.
static func explosao_elixir(partida: Partida, pos: Vector3, raio: float) -> void:
	_particulas(partida.mundo, pos + Vector3(0, 0.6, 0), Color("#ff4fd2"), 70, 7.0, 0.9, -6.0, 1.8)
	_particulas(partida.mundo, pos + Vector3(0, 0.4, 0), Color("#ffd0f4"), 30, 4.0, 0.5, -2.0, 1.2)
	_particulas(partida.mundo, pos + Vector3(0, 0.8, 0), Color("#5a4a58"), 26, 1.6, 2.2, 1.2, 2.6)
	var luz := OmniLight3D.new()
	luz.light_color = Color("#ff6ae0")
	luz.omni_range = raio * 3.2
	luz.light_energy = 6.0
	partida.mundo.add_child(luz)
	luz.global_position = pos + Vector3(0, 1.2, 0)
	var tw := luz.create_tween()
	tw.tween_property(luz, "light_energy", 0.0, 0.6)
	tw.tween_callback(luz.queue_free)
	# anel de choque no chão
	var anel := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.85
	tor.outer_radius = 1.0
	anel.mesh = tor
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.45, 0.9, 0.85)
	anel.material_override = mat
	anel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	partida.mundo.add_child(anel)
	anel.global_position = pos + Vector3(0, 0.15, 0)
	anel.scale = Vector3(0.3, 0.2, 0.3)
	var ta := anel.create_tween().set_parallel(true)
	ta.tween_property(anel, "scale", Vector3(raio, 0.2, raio), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	ta.tween_property(mat, "albedo_color:a", 0.0, 0.45)
	ta.chain().tween_callback(anel.queue_free)


## Clarão do cano (tiro de fuzil ou de canhão): faíscas e um fiapo de fumaça.
static func clarao_tiro(partida: Partida, origem: Vector3, destino: Vector3, forca := 1.0) -> void:
	var dir := (destino - origem)
	dir.y = 0.0
	var boca := origem + (dir.normalized() * 0.35 if dir.length() > 0.01 else Vector3.ZERO)
	var p := _particulas(partida.mundo, boca, Color("#ffd870"), int(4 * forca) + 2, 1.5 * forca, 0.12, 0.0, 0.5 * forca)
	p.direction = dir.normalized() if dir.length() > 0.01 else Vector3.UP
	p.spread = 25.0
	if forca > 1.5:
		_particulas(partida.mundo, boca, Color("#8a867c"), 10, 0.8, 1.0, 0.8, 1.4)


## Bolhas rosa saindo do tanque da bomba (só visual).
static func bolha_elixir(partida: Partida, pos: Vector3, mascara: int) -> void:
	var p := _particulas(partida.mundo, pos, Color("#ff7ae6"), 4, 0.5, 1.0, 1.4, 0.55)
	if mascara != 1:
		p.layers = maxi(1, mascara)


static func brilho_cura(partida: Partida, pos: Vector3, cor: Color) -> void:
	_particulas(partida.mundo, pos + Vector3(0, 0.5, 0), cor, 6, 1.2, 0.7, 1.5, 0.7)


static func rastro(cor: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 12
	p.lifetime = 0.35
	p.mesh = _cubo()
	p.local_coords = false
	p.spread = 180.0
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.3
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	p.color = cor
	return p


static func chamas(partida: Partida, origem: Vector3, dir: Vector3, alcance: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.6
	p.amount = 24
	p.lifetime = 0.45
	p.mesh = _cubo()
	p.direction = dir + Vector3(0, -0.25, 0)
	p.spread = 18.0
	p.initial_velocity_min = alcance * 1.6
	p.initial_velocity_max = alcance * 2.4
	p.gravity = Vector3(0, 1.5, 0)
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.4
	var grad := Gradient.new()
	grad.set_color(0, Color("#ffe07a"))
	grad.set_color(1, Color(1.0, 0.25, 0.05, 0.0))
	p.color_ramp = grad
	partida.mundo.add_child(p)
	p.global_position = origem
	p.emitting = true
	p.finished.connect(p.queue_free)


## Raio em zigue-zague entre dois pontos, some sozinho.
static func raio(partida: Partida, de: Vector3, para: Vector3, cor: Color, duracao := 0.18) -> void:
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = cor
	mat.emission_enabled = true
	mat.emission = cor
	mat.emission_energy_multiplier = 5.0
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, mat)
	var n := 8
	for i in n + 1:
		var p := de.lerp(para, float(i) / n)
		if i > 0 and i < n:
			p += Vector3(randf_range(-0.25, 0.25), randf_range(-0.25, 0.25), randf_range(-0.25, 0.25))
		im.surface_add_vertex(p)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	partida.mundo.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_interval(duracao)
	tw.tween_callback(mi.queue_free)


static func criar_feixe(cor: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 6
	cm.rings = 1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = cor
	mat.emission_enabled = true
	mat.emission = cor
	mat.emission_energy_multiplier = 4.0
	cm.material = mat
	mi.mesh = cm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func posicionar_feixe(mi: MeshInstance3D, a: Vector3, b: Vector3, espessura: float, cor: Color) -> void:
	var meio := (a + b) * 0.5
	var dir := b - a
	var comp := dir.length()
	if comp < 0.01:
		return
	var y := dir / comp
	var x := y.cross(Vector3.UP if absf(y.y) < 0.99 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	mi.global_transform = Transform3D(Basis(x * espessura, y * comp, z * espessura), meio)
	var mat := (mi.mesh as CylinderMesh).material as StandardMaterial3D
	mat.albedo_color = cor
	mat.emission = cor


## Marca de ordem no chão (só o jogador que mandou vê).
static func marcador(partida: Partida, pos: Vector3, cor: Color, camada: int) -> void:
	var mi := criar_anel(1.4, cor, 1.0, camada)
	partida.mundo.add_child(mi)
	mi.global_position = Vector3(pos.x, 0.05, pos.z)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(0.3, 1, 0.3), 0.45)
	tw.tween_callback(mi.queue_free)


const FONTE_TEXTO: Font = preload("res://assets/fonts/Inter-SemiBold.otf")


## Texto que sobe e some (ouro ganho, nível, estrela). Só aparece se algum
## humano enxerga o ponto. Visual: não mexe na simulação.
static func texto(partida: Partida, pos: Vector3, txt: String, cor: Color, tamanho := 44) -> void:
	if not partida.visivel_para_humanos(pos):
		return
	var l := Label3D.new()
	l.text = txt
	l.modulate = cor
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.outline_size = 10
	l.font_size = tamanho
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 5
	l.font = FONTE_TEXTO
	partida.mundo.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.2, 0.2), 1.4, 0)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "global_position:y", l.global_position.y + 1.1, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.5).set_delay(0.6)
	tw.chain().tween_callback(l.queue_free)


## Árvore tombando (só visual): um tronco com copa gira até o chão e some.
static func arvore_caindo(partida: Partida, pos: Vector3, bioma: Dictionary) -> void:
	if not partida.visivel_para_humanos(pos):
		return
	var lista: Array = bioma.get("arvores", ["arvore_0"])
	var mi := MeshInstance3D.new()
	mi.mesh = ModelosRTS.malha(lista[randi() % lista.size()])
	var pivo := Node3D.new()
	partida.mundo.add_child(pivo)
	pivo.global_position = pos
	pivo.rotation.y = randf() * TAU
	pivo.add_child(mi)
	var tw := pivo.create_tween()
	tw.tween_property(pivo, "rotation:x", PI * 0.5, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		poeira(partida, pos + pivo.basis.y * 1.2, 1.4)
		partida.tremer(pos, 0.12))
	tw.tween_property(pivo, "rotation:x", PI * 0.47, 0.12)
	tw.tween_property(pivo, "rotation:x", PI * 0.5, 0.1)
	tw.tween_interval(1.2)
	tw.tween_property(pivo, "scale", Vector3(1, 0.01, 1), 0.5)
	tw.tween_callback(pivo.queue_free)


## Folhas e lascas voando (golpe numa árvore).
static func folhas(partida: Partida, pos: Vector3, qtd := 10) -> void:
	if not partida.visivel_para_humanos(pos):
		return
	_particulas(partida.mundo, pos, Color("#4a8a3a"), qtd, 2.2, 0.7, -5.0, 0.8)
	_particulas(partida.mundo, pos - Vector3(0, 0.6, 0), Color("#8a6a42"), qtd / 2, 1.6, 0.5, -8.0, 0.6)
