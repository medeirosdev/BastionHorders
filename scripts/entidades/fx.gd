class_name FX
extends RefCounted
## Efeitos caprichados dos tiros: rastros em fita, clarões de boca, faíscas
## esticadas, fumaça macia, ondas de choque, marcas no chão e luz.
## Tudo é só visual: usa randf (nunca partida.rng) e não mexe na simulação.

const MAX_LUZES := 12
const MAX_MARCAS := 28

static var _tex_brilho: GradientTexture2D
static var _tex_fumaca: GradientTexture2D
static var _tex_anel: GradientTexture2D
static var _tex_fita: GradientTexture2D
static var _tex_marca: GradientTexture2D
static var _quad: QuadMesh
static var _quad_chao: QuadMesh
static var _faisca: BoxMesh
static var _mats: Dictionary = {}
static var _luzes := 0
static var _marcas: Array[Node3D] = []


# --- Texturas e materiais (gerados por código, guardados) -------------------------

static func _radial(pontos: Array) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([])
	g.colors = PackedColorArray([])
	for p: Array in pontos:
		g.add_point(p[0], p[1])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


static func tex_brilho() -> GradientTexture2D:
	if _tex_brilho == null:
		_tex_brilho = _radial([[0.0, Color(1, 1, 1, 1)], [0.18, Color(1, 1, 1, 0.85)], [0.45, Color(1, 1, 1, 0.22)], [1.0, Color(1, 1, 1, 0)]])
	return _tex_brilho


static func tex_fumaca() -> GradientTexture2D:
	if _tex_fumaca == null:
		_tex_fumaca = _radial([[0.0, Color(1, 1, 1, 0.9)], [0.5, Color(1, 1, 1, 0.55)], [0.85, Color(1, 1, 1, 0.12)], [1.0, Color(1, 1, 1, 0)]])
	return _tex_fumaca


static func tex_anel() -> GradientTexture2D:
	if _tex_anel == null:
		_tex_anel = _radial([[0.0, Color(1, 1, 1, 0)], [0.62, Color(1, 1, 1, 0)], [0.82, Color(1, 1, 1, 1)], [0.9, Color(1, 1, 1, 0.5)], [1.0, Color(1, 1, 1, 0)]])
	return _tex_anel


static func tex_marca() -> GradientTexture2D:
	if _tex_marca == null:
		_tex_marca = _radial([[0.0, Color(0.05, 0.04, 0.03, 0.85)], [0.45, Color(0.08, 0.06, 0.05, 0.6)], [0.8, Color(0.1, 0.08, 0.06, 0.18)], [1.0, Color(0, 0, 0, 0)]])
	return _tex_marca


## Faixa transversal da fita: forte no meio, some nas bordas.
static func tex_fita() -> GradientTexture2D:
	if _tex_fita == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		_tex_fita = GradientTexture2D.new()
		_tex_fita.gradient = g
		_tex_fita.fill_from = Vector2(0, 0)
		_tex_fita.fill_to = Vector2(0, 1)
		_tex_fita.width = 4
		_tex_fita.height = 32
	return _tex_fita


## Material aditivo (brilho) ou misturado (fumaça). billboard: 0 nenhum, 1 quad, 2 partículas.
static func material(tex: Texture2D, aditivo: bool, billboard := 0) -> StandardMaterial3D:
	var chave := "%d|%s|%d" % [tex.get_instance_id(), aditivo, billboard]
	if _mats.has(chave):
		return _mats[chave]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if aditivo else BaseMaterial3D.BLEND_MODE_MIX
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = tex
	m.vertex_color_use_as_albedo = true
	m.disable_receive_shadows = true
	match billboard:
		1: m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		2:
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.billboard_keep_scale = true
	_mats[chave] = m
	return m


static func _malha_quad() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	return _quad


static func _malha_faisca() -> BoxMesh:
	if _faisca == null:
		_faisca = BoxMesh.new()
		_faisca.size = Vector3(0.025, 0.24, 0.025)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.vertex_color_use_as_albedo = true
		_faisca.material = m
	return _faisca


# --- Quando vale a pena desenhar -------------------------------------------------

## Algum humano está olhando para perto do ponto e não é névoa para ele?
static func ve(partida: Partida, pos: Vector3) -> bool:
	if partida == null or partida.areas.is_empty():
		return false
	var c := Mapa.celula_de(pos)
	for a: AreaJogador in partida.areas:
		var f := a.foco_mundo()
		if Vector2(pos.x - f.x, pos.z - f.z).length() > 14.0 + a.zoom * 1.15:
			continue
		if a.jogador == null or partida.nevoa == null or partida.nevoa.ve(a.jogador.time, c):
			return true
	return false


static func baixa(partida: Partida) -> bool:
	return partida.qualidade == "baixa"


# --- Peças ------------------------------------------------------------------------

## Material de cor fixa (aditivo), guardado por cor: o sumiço usa `transparency` da instância.
static func material_cor(tex: Texture2D, cor: Color, billboard := 0) -> StandardMaterial3D:
	var chave := "c|%d|%s|%d" % [tex.get_instance_id(), cor.to_html(), billboard]
	if _mats.has(chave):
		return _mats[chave]
	var m := (material(tex, true, billboard).duplicate() as StandardMaterial3D)
	m.vertex_color_use_as_albedo = false
	m.albedo_color = cor
	_mats[chave] = m
	return m


## Clarão: um sprite que cresce e some (aditivo, sempre virado para a câmera).
static func clarao(partida: Partida, pos: Vector3, cor: Color, tamanho: float, duracao := 0.12) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _malha_quad()
	# aditivo + glow estoura fácil: a cor entra mais escura e o glow faz o resto
	mi.material_override = material_cor(tex_brilho(), Color(cor.r * 0.7, cor.g * 0.7, cor.b * 0.7, cor.a), 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	partida.mundo.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * tamanho * 0.5
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * tamanho, duracao).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(mi, "transparency", 1.0, duracao * 1.4).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


## Faíscas esticadas na direção do voo (aditivas, esfriam até sumir).
static func faiscas(partida: Partida, pos: Vector3, dir: Vector3, cor: Color, qtd: int, vel: float, abertura := 70.0, vida := 0.35, gravidade := -9.0) -> void:
	if baixa(partida):
		qtd = maxi(2, qtd / 2)
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = maxi(1, qtd)
	p.lifetime = vida
	p.mesh = _malha_faisca()
	p.particle_flag_align_y = true
	p.direction = dir.normalized() if dir.length() > 0.01 else Vector3.UP
	p.spread = abertura
	p.initial_velocity_min = vel * 0.45
	p.initial_velocity_max = vel
	p.gravity = Vector3(0, gravidade, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 0.92), cor, Color(0, 0, 0)])
	p.color_ramp = g
	_soltar(partida, p, pos)


## Fumaça macia que sobe, cresce e some.
static func fumaca(partida: Partida, pos: Vector3, cor: Color, qtd: int, tamanho: float, vida: float, subida := 0.8, espalha := 0.3) -> void:
	if baixa(partida):
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = maxi(1, qtd)
	p.lifetime = vida
	p.mesh = _malha_quad()
	p.material_override = material(tex_fumaca(), false, 2)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = espalha
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 1.2 + tamanho
	p.gravity = Vector3(0, subida, 0)
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -40.0
	p.angular_velocity_max = 40.0
	p.scale_amount_min = tamanho * 0.7
	p.scale_amount_max = tamanho * 1.3
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.35))
	curva.add_point(Vector2(0.3, 0.85))
	curva.add_point(Vector2(1, 1.25))
	p.scale_amount_curve = curva
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	g.colors = PackedColorArray([Color(cor.r, cor.g, cor.b, 0.0), Color(cor.r, cor.g, cor.b, cor.a), Color(cor.r * 0.8, cor.g * 0.8, cor.b * 0.8, 0.0)])
	p.color_ramp = g
	_soltar(partida, p, pos)


## Bolas de fogo / brilhos aditivos que sobem (miolo da explosão, magia).
static func chamas_bola(partida: Partida, pos: Vector3, cor: Color, qtd: int, tamanho: float, vida := 0.45, vel := 2.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = maxi(1, qtd if not baixa(partida) else qtd / 2)
	p.lifetime = vida
	p.mesh = _malha_quad()
	p.material_override = material(tex_brilho(), true, 2)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = tamanho * 0.25
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = vel * 0.3
	p.initial_velocity_max = vel
	p.gravity = Vector3(0, 2.0, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.scale_amount_min = tamanho * 0.6
	p.scale_amount_max = tamanho * 1.2
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.6))
	curva.add_point(Vector2(0.25, 1.0))
	curva.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = curva
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 0.9), cor, cor.darkened(0.6), Color(0, 0, 0)])
	p.color_ramp = g
	_soltar(partida, p, pos)


## Destroços em cubinhos com gravidade (terra, pedra, osso, gelo).
static func estilhacos(partida: Partida, pos: Vector3, cor: Color, qtd: int, vel: float, tam := 1.0) -> void:
	var p := Efeitos._particulas(partida.mundo, pos, cor, qtd if not baixa(partida) else maxi(2, qtd / 2), vel, 0.9, -14.0, tam)
	p.spread = 60.0


## Onda de choque: anel no chão que abre e some.
static func anel(partida: Partida, pos: Vector3, raio: float, cor: Color, duracao := 0.35, altura := 0.08) -> void:
	if _quad_chao == null:
		_quad_chao = QuadMesh.new()
		_quad_chao.size = Vector2(2, 2)
		_quad_chao.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.mesh = _quad_chao
	mi.material_override = material_cor(tex_anel(), cor, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	partida.mundo.add_child(mi)
	mi.global_position = Vector3(pos.x, maxf(Mapa.altura_em(pos), pos.y - 0.3) + altura, pos.z)
	mi.scale = Vector3.ONE * raio * 0.15
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * raio, duracao).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mi, "transparency", 1.0, duracao).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


## Marca no chão (queimado, ácido, gelo) que desbota em alguns segundos.
static func marca(partida: Partida, pos: Vector3, raio: float, cor := Color(1, 1, 1, 1), vida := 7.0) -> void:
	if baixa(partida):
		return
	var dc := Decal.new()
	dc.texture_albedo = tex_marca()
	dc.modulate = cor
	dc.size = Vector3(raio * 2.0, 1.6, raio * 2.0)
	dc.cull_mask = 1
	dc.upper_fade = 0.4
	dc.lower_fade = 0.4
	partida.mundo.add_child(dc)
	dc.global_position = Vector3(pos.x, Mapa.altura_em(pos) + 0.2, pos.z)
	dc.rotation.y = randf() * TAU
	_marcas.append(dc)
	while _marcas.size() > MAX_MARCAS:
		var velha: Node3D = _marcas.pop_front()
		if is_instance_valid(velha):
			velha.queue_free()
	var tw := dc.create_tween()
	tw.tween_interval(vida * 0.6)
	tw.tween_property(dc, "albedo_mix", 0.0, vida * 0.4)
	tw.tween_callback(func() -> void:
		_marcas.erase(dc)
		dc.queue_free())


## Luz rápida (limitada: muitas luzes juntas pesam).
static func luz(partida: Partida, pos: Vector3, cor: Color, energia: float, alcance: float, duracao := 0.2) -> void:
	if baixa(partida) or _luzes >= MAX_LUZES:
		return
	_luzes += 1
	var l := OmniLight3D.new()
	l.light_color = cor
	l.omni_range = alcance
	l.light_energy = energia
	l.shadow_enabled = false
	partida.mundo.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, duracao).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_luzes -= 1
		l.queue_free())


static func _soltar(partida: Partida, p: CPUParticles3D, pos: Vector3) -> void:
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	partida.mundo.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


# --- Rastro em fita ------------------------------------------------------------------

## Cria a fita que segue `alvo` (e continua sumindo depois que ele acaba).
## aditivo = brilho; senão é fumaça.
static func fita(partida: Partida, alvo: Node3D, cor: Color, largura: float, vida: float, aditivo := true, cor_fim := Color(0, 0, 0, -1)) -> Node3D:
	var f := Fita.new()
	f.alvo = alvo
	f.cor = cor
	f.cor_fim = cor_fim if cor_fim.a >= 0.0 else Color(cor.r, cor.g, cor.b, 0.0)
	f.largura = largura
	f.vida = vida
	f.material_override = material(tex_fita(), aditivo, 0)
	partida.mundo.add_child(f)
	return f


class Fita extends MeshInstance3D:
	var alvo: Node3D
	var cor := Color.WHITE
	var cor_fim := Color(1, 1, 1, 0)
	var largura := 0.1
	var vida := 0.3
	var abre := false  # fumaça: alarga com a idade
	var _pontos: Array[Vector3] = []
	var _idades: Array[float] = []
	var _im := ImmediateMesh.new()

	func _ready() -> void:
		top_level = true
		global_transform = Transform3D.IDENTITY
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh = _im
		if alvo != null and is_instance_valid(alvo):
			_pontos.append(alvo.global_position)
			_idades.append(0.0)

	func _process(delta: float) -> void:
		if get_tree().paused:
			return
		for i in _idades.size():
			_idades[i] += delta
		var vivo := alvo != null and is_instance_valid(alvo) and alvo.is_inside_tree()
		if vivo:
			var p := alvo.global_position
			if _pontos.is_empty() or _pontos[-1].distance_squared_to(p) > 0.0016:
				_pontos.append(p)
				_idades.append(0.0)
			else:
				_idades[-1] = 0.0
		else:
			alvo = null
		while not _idades.is_empty() and _idades[0] > vida:
			_idades.pop_front()
			_pontos.pop_front()
		if _pontos.size() < 2:
			_im.clear_surfaces()
			if not vivo and _pontos.size() <= 1:
				queue_free()
			return
		_desenhar()

	## Duas fitas cruzadas (uma deitada, uma em pé): fica bonita de qualquer câmera,
	## inclusive na tela dividida.
	func _desenhar() -> void:
		_im.clear_surfaces()
		var n := _pontos.size()
		for lado in 2:
			_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for i in n:
				var a := _pontos[maxi(0, i - 1)]
				var b := _pontos[mini(n - 1, i + 1)]
				var tan := (b - a)
				if tan.length_squared() < 0.000001:
					tan = Vector3.FORWARD
				tan = tan.normalized()
				var perp: Vector3
				if lado == 0:
					perp = tan.cross(Vector3.UP)
					if perp.length_squared() < 0.0001:
						perp = Vector3.RIGHT
				else:
					perp = tan.cross(tan.cross(Vector3.UP))
					if perp.length_squared() < 0.0001:
						perp = Vector3.FORWARD
				perp = perp.normalized()
				var k := clampf(_idades[i] / vida, 0.0, 1.0)
				var frente := float(i) / float(n - 1)  # 1 = ponta nova
				var w := largura * (0.4 + 1.6 * k) if abre else largura * (0.25 + 0.75 * frente) * (1.0 - k * 0.5)
				var c := cor.lerp(cor_fim, k)
				c.a *= (1.0 - k) * minf(1.0, frente * 3.0 + 0.15)
				_im.surface_set_color(c)
				_im.surface_set_uv(Vector2(frente, 0.0))
				_im.surface_add_vertex(_pontos[i] + perp * w)
				_im.surface_set_color(c)
				_im.surface_set_uv(Vector2(frente, 1.0))
				_im.surface_add_vertex(_pontos[i] - perp * w)
			_im.surface_end()


# --- Composições prontas ----------------------------------------------------------------

## Clarão de boca. estilo: polvora, arcano, vapor, sopro, corda.
static func boca(partida: Partida, pos: Vector3, dir: Vector3, estilo: String, cor: Color, forca := 1.0) -> void:
	if not ve(partida, pos):
		return
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	match estilo:
		"polvora":
			clarao(partida, pos + d * 0.15, Color("#ffd27a"), 0.7 * forca, 0.07)
			clarao(partida, pos + d * 0.35 * forca, Color("#ff8a2a"), 0.45 * forca, 0.09)
			faiscas(partida, pos, d, Color("#ffb040"), int(5 * forca) + 2, 5.0 * forca, 18.0, 0.18, -2.0)
			fumaca(partida, pos + d * 0.2, Color(0.6, 0.58, 0.55, 0.45), int(2 + 3 * forca), 0.35 * forca, 0.9 + 0.4 * forca, 0.6)
			luz(partida, pos, Color("#ffb060"), 2.5 * forca, 3.0 + 2.0 * forca, 0.08)
		"arcano":
			clarao(partida, pos, cor, 0.55 * forca, 0.14)
			chamas_bola(partida, pos, cor.darkened(0.3), int(5 * forca), 0.14, 0.3, 1.4)
			luz(partida, pos, cor, 2.0 * forca, 3.5, 0.18)
		"vapor":
			clarao(partida, pos + d * 0.15, Color("#ffcf8a"), 0.6 * forca, 0.08)
			fumaca(partida, pos, Color(0.92, 0.92, 0.9, 0.55), int(4 + 3 * forca), 0.45 * forca, 1.1, 1.4, 0.2)
			faiscas(partida, pos, d, Color("#ff9a40"), 4, 4.0, 20.0, 0.2, -3.0)
			luz(partida, pos, Color("#ffb060"), 2.0 * forca, 3.5, 0.08)
		"sopro":
			fumaca(partida, pos, Color(cor.r, cor.g, cor.b, 0.35), 3, 0.3, 0.6, 0.4, 0.1)
		"corda":
			fumaca(partida, pos, Color(0.85, 0.82, 0.75, 0.18), 2, 0.18, 0.4, 0.2, 0.05)


## Impacto. estilo: explosao, faisca, terra, magia, gelo, fogo, acido, osso, agua, energia, madeira.
static func impacto(partida: Partida, pos: Vector3, estilo: String, cor: Color, raio := 0.6) -> void:
	if not ve(partida, pos):
		return
	var chao := Vector3(pos.x, maxf(pos.y, Mapa.altura_em(pos) + 0.05), pos.z)
	match estilo:
		"explosao":
			var r := maxf(0.8, raio)
			clarao(partida, chao + Vector3(0, 0.4, 0), Color("#fff0c0"), 2.2 * r, 0.12)
			chamas_bola(partida, chao + Vector3(0, 0.3, 0), cor, int(10 + r * 6), 0.55 * r, 0.5, 2.6 * r)
			faiscas(partida, chao + Vector3(0, 0.2, 0), Vector3.UP, Color("#ffb040"), int(10 + r * 6), 7.0 + r * 2.0, 75.0, 0.55)
			fumaca(partida, chao + Vector3(0, 0.5, 0), Color(0.22, 0.2, 0.19, 0.75), int(6 + r * 3), 0.7 * r, 1.8, 0.9, 0.3 * r)
			estilhacos(partida, chao, Color("#6a5a46"), int(8 + r * 4), 5.0 + r)
			anel(partida, chao, 1.1 * r, Color(1.0, 0.75, 0.45, 0.8), 0.3)
			marca(partida, chao, 0.7 * r)
			luz(partida, chao + Vector3(0, 0.8, 0), Color("#ffa050"), 5.0, 3.0 + r * 2.5, 0.35)
			if r >= 1.2:
				partida.tremer(pos, minf(0.55, r * 0.14))
		"faisca":
			clarao(partida, pos, Color("#ffe6a0"), 0.35, 0.06)
			faiscas(partida, pos, Vector3.UP, Color("#ffc060"), 6, 3.5, 85.0, 0.25)
			fumaca(partida, chao, Color(0.6, 0.55, 0.48, 0.35), 2, 0.22, 0.6, 0.3, 0.05)
		"madeira":
			faiscas(partida, pos, Vector3.UP, Color("#d8c8a0"), 3, 2.0, 80.0, 0.2)
			fumaca(partida, chao, Color(0.62, 0.55, 0.45, 0.3), 2, 0.2, 0.5, 0.2, 0.05)
		"terra":
			fumaca(partida, chao + Vector3(0, 0.2, 0), Color(0.55, 0.48, 0.38, 0.6), int(5 + raio * 3), 0.6 * maxf(1.0, raio), 1.4, 0.5, 0.3)
			estilhacos(partida, chao, Color("#7a6a52"), int(10 + raio * 5), 5.5)
			anel(partida, chao, 1.0 * maxf(1.0, raio), Color(0.9, 0.82, 0.65, 0.45), 0.3)
			marca(partida, chao, 0.5 * maxf(1.0, raio), Color(1, 1, 1, 0.6))
			if raio >= 1.4:
				partida.tremer(pos, minf(0.4, raio * 0.1))
		"magia":
			var r := maxf(0.5, raio)
			clarao(partida, pos, cor.lightened(0.3), 1.6 * r, 0.16)
			chamas_bola(partida, pos, cor, int(10 + r * 6), 0.3 * r, 0.5, 2.2)
			faiscas(partida, pos, Vector3.UP, cor.lightened(0.2), 8, 4.0, 90.0, 0.45, -1.0)
			anel(partida, chao, 1.2 * r, Color(cor.r, cor.g, cor.b, 0.9), 0.35)
			luz(partida, pos, cor, 3.5, 2.5 + r * 2.0, 0.3)
		"gelo":
			var r := maxf(0.5, raio)
			clarao(partida, pos, Color("#d8f6ff"), 1.3 * r, 0.14)
			estilhacos(partida, pos, Color("#bfeaff"), int(10 + r * 5), 4.5, 1.2)
			fumaca(partida, chao + Vector3(0, 0.2, 0), Color(0.85, 0.95, 1.0, 0.5), int(4 + r * 2), 0.6 * r, 1.4, -0.1, 0.4 * r)
			anel(partida, chao, 1.2 * r, Color(0.7, 0.92, 1.0, 0.9), 0.4)
			marca(partida, chao, 0.8 * r, Color(1.6, 2.2, 2.6, 0.55), 5.0)
			luz(partida, pos, Color("#9fe6ff"), 2.5, 3.0 + r, 0.3)
		"fogo":
			var r := maxf(0.6, raio)
			clarao(partida, pos, Color("#ffd27a"), 1.5 * r, 0.12)
			chamas_bola(partida, chao + Vector3(0, 0.2, 0), cor, int(12 + r * 6), 0.45 * r, 0.7, 2.0)
			fumaca(partida, chao + Vector3(0, 0.6, 0), Color(0.2, 0.18, 0.17, 0.6), int(4 + r * 2), 0.6 * r, 1.6, 1.2, 0.3 * r)
			faiscas(partida, chao, Vector3.UP, Color("#ff9a3a"), 8, 4.0, 50.0, 0.7, -2.0)
			marca(partida, chao, 0.7 * r)
			luz(partida, chao + Vector3(0, 0.6, 0), Color("#ff8a3a"), 4.0, 3.0 + r * 2.0, 0.45)
		"acido":
			var r := maxf(0.5, raio)
			clarao(partida, pos, cor, 1.0 * r, 0.12)
			estilhacos(partida, pos, cor, int(10 + r * 5), 4.0, 0.9)
			fumaca(partida, chao + Vector3(0, 0.2, 0), Color(cor.r * 0.7, cor.g * 0.8, cor.b * 0.5, 0.45), int(4 + r * 2), 0.5 * r, 1.5, 0.6, 0.3)
			anel(partida, chao, 1.0 * r, Color(cor.r, cor.g, cor.b, 0.7), 0.3)
			marca(partida, chao, 0.7 * r, Color(cor.r * 1.5, cor.g * 2.0, cor.b * 0.8, 0.7), 6.0)
		"osso":
			var r := maxf(0.5, raio)
			clarao(partida, pos, cor, 1.2 * r, 0.12)
			estilhacos(partida, pos, Color("#e6dcc4"), int(8 + r * 5), 5.0, 1.0)
			chamas_bola(partida, pos, cor, int(6 + r * 4), 0.35 * r, 0.55, 1.6)
			fumaca(partida, chao + Vector3(0, 0.3, 0), Color(0.25, 0.15, 0.3, 0.6), int(4 + r * 2), 0.55 * r, 1.4, 0.7, 0.3)
			marca(partida, chao, 0.6 * r, Color(1.2, 0.6, 1.6, 0.7))
			luz(partida, pos, cor, 2.5, 3.0, 0.25)
		"agua":
			var r := maxf(0.5, raio)
			estilhacos(partida, pos, Color("#8fd8e8"), int(12 + r * 6), 5.0, 1.0)
			fumaca(partida, chao + Vector3(0, 0.2, 0), Color(0.85, 0.95, 1.0, 0.55), int(5 + r * 2), 0.55 * r, 1.0, 0.2, 0.3 * r)
			anel(partida, chao, 1.3 * r, Color(0.7, 0.95, 1.0, 0.8), 0.4)
			clarao(partida, pos, cor, 0.9 * r, 0.1)
		"energia":
			clarao(partida, pos, cor.lightened(0.4), 1.0, 0.1)
			faiscas(partida, pos, Vector3.UP, cor.lightened(0.3), 10, 5.0, 100.0, 0.3, -4.0)
			luz(partida, pos, cor, 3.0, 3.0, 0.15)


## Raio elétrico bonito: tronco grosso com brilho, galhos finos e clarões nas pontas.
static func raio_eletrico(partida: Partida, de: Vector3, para: Vector3, cor: Color, duracao := 0.22, espessura := 1.0) -> void:
	if not (ve(partida, de) or ve(partida, para)):
		return
	var comp := de.distance_to(para)
	var pontos := _zigue(de, para, clampi(int(comp * 1.4), 8, 26), 0.32 * espessura * maxf(1.0, comp / 6.0))
	_traco(partida, pontos, cor, 0.16 * espessura, duracao)
	_traco(partida, pontos, Color(1, 1, 1, 1), 0.05 * espessura, duracao * 0.8)
	for i in 2:
		var k := randi_range(2, pontos.size() - 3)
		var ponta := pontos[k] + Vector3(randf_range(-0.9, 0.9), randf_range(-0.5, 0.3), randf_range(-0.9, 0.9))
		_traco(partida, _zigue(pontos[k], ponta, 4, 0.15), cor, 0.06 * espessura, duracao * 0.7)
	clarao(partida, de, cor, 0.8 * espessura, duracao)
	clarao(partida, para, cor.lightened(0.3), 1.0 * espessura, duracao)
	faiscas(partida, para, Vector3.UP, cor.lightened(0.3), 6, 4.0, 100.0, 0.25, -4.0)
	luz(partida, para, cor, 3.0, 3.5, duracao)


static func _zigue(de: Vector3, para: Vector3, n: int, amp: float) -> Array[Vector3]:
	var r: Array[Vector3] = []
	for i in n + 1:
		var p := de.lerp(para, float(i) / n)
		if i > 0 and i < n:
			var k := sin(PI * float(i) / n)
			p += Vector3(randf_range(-amp, amp), randf_range(-amp, amp), randf_range(-amp, amp)) * k
		r.append(p)
	return r


## Desenha uma linha grossa (fita cruzada) fixa que some em `duracao`.
static func _traco(partida: Partida, pontos: Array[Vector3], cor: Color, largura: float, duracao: float) -> void:
	var im := ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.material_override = material_cor(tex_fita(), cor, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for lado in 2:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in pontos.size():
			var a := pontos[maxi(0, i - 1)]
			var b := pontos[mini(pontos.size() - 1, i + 1)]
			var tan := (b - a).normalized()
			var perp := tan.cross(Vector3.UP) if lado == 0 else tan.cross(tan.cross(Vector3.UP))
			if perp.length_squared() < 0.0001:
				perp = Vector3.RIGHT
			perp = perp.normalized() * largura
			im.surface_set_uv(Vector2(0, 0))
			im.surface_add_vertex(pontos[i] + perp)
			im.surface_set_uv(Vector2(0, 1))
			im.surface_add_vertex(pontos[i] - perp)
		im.surface_end()
	partida.mundo.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_interval(duracao * 0.4)
	tw.tween_property(mi, "transparency", 1.0, duracao * 0.6)
	tw.tween_callback(mi.queue_free)


## Jato de chamas (Torre de Chamas e afins): línguas de fogo aditivas, fumaça e luz.
static func jato_chamas(partida: Partida, origem: Vector3, dir: Vector3, alcance: float, cor: Color) -> void:
	if not ve(partida, origem):
		return
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.55
	p.amount = 30 if not baixa(partida) else 14
	p.lifetime = 0.5
	p.mesh = _malha_quad()
	p.material_override = material(tex_brilho(), true, 2)
	p.direction = (d + Vector3(0, -0.2, 0)).normalized()
	p.spread = 13.0
	p.initial_velocity_min = alcance * 1.6
	p.initial_velocity_max = alcance * 2.4
	p.gravity = Vector3(0, 2.0, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.65
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.35))
	curva.add_point(Vector2(0.5, 1.2))
	curva.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = curva
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.6, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 0.9), cor.lightened(0.2), cor.darkened(0.5), Color(0, 0, 0)])
	p.color_ramp = g
	_soltar(partida, p, origem)
	clarao(partida, origem + d * 0.2, cor.lightened(0.3), 0.8, 0.1)
	fumaca(partida, origem + d * alcance * 0.7 + Vector3(0, 0.4, 0), Color(0.18, 0.16, 0.15, 0.45), 3, 0.5, 1.2, 1.2, 0.4)
	luz(partida, origem + d * 1.2, cor, 3.0, 4.0, 0.3)
