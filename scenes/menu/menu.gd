extends Control
## Menu principal. Ao fundo, um diorama 3D vivo do mapa que vai ser jogado
## (mesma semente da partida): castelos das facções escolhidas, soldados
## andando e a câmera girando devagar. Na frente, o painel: modo (1v1/2v2),
## campo de batalha, e quem controla cada exército (teclado e mouse, controle
## ou IA) com sua facção. Tudo navegável por controle.

const CENA_PARTIDA := "res://scenes/partida/partida.tscn"
const OURO := Color("#e9c27a")
const OURO_ESCURO := Color("#8a6a34")
const TINTA := Color("#d8dde6")
const TINTA_FRACA := Color("#8a94a6")

static var _modo := "1v1"
static var _regra_pvp := "conquista"
static var _regra_pve := "ondas"
static var _slots: Array = []
static var _mapa := "aleatorio"
static var _semente := -1
static var _tamanho := "grande"
static var _qualidade := "media"
static var _ip := "127.0.0.1"

var _fonte_titulo: Font = load("res://assets/fonts/EBGaramond12-Bold.ttf")
var _fonte_italico: Font = load("res://assets/fonts/EBGaramond12-Italic.ttf")
var _fonte_forte: Font = load("res://assets/fonts/Inter-SemiBold.otf")

var _lista: VBoxContainer
var _aviso: Label
var _b1v1: Button
var _b2v2: Button
var _bonline: Button
var _bsobre: Button
var _bregra: Button
var _desc_regra: Label
var _sobreposicao: Control
var _lobby: Lobby
var _status_rede: Label
var _campo_ip: LineEdit
var _comecar: Button
var _bmapa: Button
var _desc_mapa: Label
var _btam: Button
var _bqual: Button
var _previa: TextureRect
var _legenda_nome: Label
var _legenda_desc: Label
var _cortina: ColorRect

# diorama
var _vp: SubViewport
var _camera: Camera3D
var _mapa3d: Mapa
var _exercitos: Node3D
var _nav: Navegacao
var _soldados: Array = []  # [rig, casa Vector3, caminho, i, espera, velocidade]
var _angulo := 0.6
var _foco := Vector3.ZERO
var _t_refazer := -1.0


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if _semente < 0:
		_semente = randi() % 100000
	if _slots.is_empty():
		_slots = [
			{"tipo": "humano", "dispositivo": -1, "faccao": "humanos", "dificuldade": 1},
			{"tipo": "ia", "dispositivo": -2, "faccao": "goblins", "dificuldade": 1},
			{"tipo": "ia", "dispositivo": -2, "faccao": "magicos", "dificuldade": 1},
			{"tipo": "ia", "dispositivo": -2, "faccao": "corrompidos", "dificuldade": 1},
		]
	theme = _tema()
	Perfil.carregar()
	for g in ["neve_chao", "tinta_outono", "molhado"]:
		RenderingServer.global_shader_parameter_set(g, 0.0)
	_montar_fundo()
	_montar_interface()
	Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: _montar_slots())
	_definir_modo(_modo, false)
	_refazer_diorama()
	Som.musica(false)
	_entrada()
	# teste: --captura=arquivo.png --tempo=s salva a tela e sai; --abrir=perfil|conquistas;
	# --menu_modo=sobrevivencia --menu_regra=infinito (com o segundo slot vazio)
	for a in OS.get_cmdline_user_args():
		if a == "--abrir=perfil":
			_abrir_perfil()
		elif a == "--abrir=conquistas":
			_abrir_conquistas()
		elif a.begins_with("--menu_modo="):
			_definir_modo(a.trim_prefix("--menu_modo="), false)
		elif a.begins_with("--menu_regra="):
			_regra_pve = a.trim_prefix("--menu_regra=")
			_slots[1]["tipo"] = "vazio"
			_slots[1]["dispositivo"] = -3
			_atualizar_regra()
			_montar_slots()
		if a.begins_with("--captura="):
			var arq := a.trim_prefix("--captura=")
			var espera := 3.0
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--tempo="):
					espera = float(b.trim_prefix("--tempo="))
			await get_tree().create_timer(espera).timeout
			get_viewport().get_texture().get_image().save_png(arq)
			print("captura salva: ", arq)
			get_tree().quit()


func _process(delta: float) -> void:
	if _t_refazer > 0.0:
		_t_refazer -= delta
		if _t_refazer <= 0.0:
			_montar_exercitos()
	_angulo += delta * 0.045
	if _camera:
		var off := Vector3(cos(_angulo), 0, sin(_angulo)) * 25.0 + Vector3(0, 15.5, 0)
		_camera.global_position = _foco + off
		_camera.look_at(_foco + Vector3(0, 1.5, 0), Vector3.UP)
	_animar_soldados(delta)


# --- Tema --------------------------------------------------------------------------

func _caixa(fundo: Color, borda: Color, largura_borda := 1, raio := 6, sombra := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fundo
	s.border_color = borda
	s.set_border_width_all(largura_borda)
	s.set_corner_radius_all(raio)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	if sombra > 0:
		s.shadow_color = Color(0, 0, 0, 0.45)
		s.shadow_size = sombra
	return s


func _tema() -> Theme:
	var t := Theme.new()
	t.default_font = load("res://assets/fonts/Inter-Regular.otf")
	t.default_font_size = 18
	t.set_stylebox("normal", "Button", _caixa(Color(0.09, 0.11, 0.15, 0.92), Color(0.26, 0.3, 0.38)))
	t.set_stylebox("hover", "Button", _caixa(Color(0.14, 0.16, 0.21, 0.95), OURO.darkened(0.2)))
	t.set_stylebox("pressed", "Button", _caixa(Color(0.2, 0.17, 0.11, 0.95), OURO))
	var foco := _caixa(Color(0, 0, 0, 0), OURO, 2, 6, 6)
	foco.shadow_color = Color(OURO, 0.35)
	foco.draw_center = false
	t.set_stylebox("focus", "Button", foco)
	t.set_color("font_color", "Button", TINTA)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", OURO)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_font("font", "Button", _fonte_forte)
	t.set_color("font_color", "Label", TINTA)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.6))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 2)
	return t


# --- Fundo 3D ------------------------------------------------------------------------

func _montar_fundo() -> void:
	var cont := SubViewportContainer.new()
	cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont.stretch = true
	cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cont)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.scaling_3d_scale = 0.85
	cont.add_child(_vp)

	var env := Environment.new()
	var ceu := ProceduralSkyMaterial.new()
	ceu.sky_top_color = Color("#4a78b8")
	ceu.sky_horizon_color = Color("#d8c8a8")
	ceu.ground_horizon_color = Color("#d8c8a8")
	var sky := Sky.new()
	sky.sky_material = ceu
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color("#a8b4c4")
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.3
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)

	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-42, -40, 0)
	sol.light_energy = 1.3
	sol.light_color = Color("#fff0d8")
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 80.0
	sol.shadow_blur = 0.8
	_vp.add_child(sol)

	_camera = Camera3D.new()
	_camera.fov = 50
	_camera.h_offset = -7.5  # o assunto fica à direita, longe do painel
	_vp.add_child(_camera)


func _tipo_resolvido() -> String:
	if _mapa == "aleatorio" or not Mapa.TIPOS.has(_mapa):
		return Mapa.ORDEM_TIPOS[_semente % Mapa.ORDEM_TIPOS.size()]
	return _mapa


## Gera o mapa do diorama (o mesmo da partida) e os exércitos.
func _refazer_diorama() -> void:
	if _mapa3d:
		_mapa3d.queue_free()
	_mapa3d = Mapa.new()
	_mapa3d.gerar(_semente, _n(), _modo == "2v2", _tipo_resolvido(), _tamanho)
	var b0 := Vector2(_mapa3d.bases[0])
	var meio := Vector2(_mapa3d.largura, _mapa3d.altura) * 0.5
	var f := b0 + (meio - b0).normalized() * 9.0
	_foco = Vector3(f.x, 0, f.y)
	_foco.y = Mapa.altura_em(_foco)
	# só os pedaços em volta da câmera: bem mais rápido em mapas grandes
	_mapa3d.construir_visual(Rect2i(Vector2i(f) - Vector2i(56, 56), Vector2i(112, 112)))
	_vp.add_child(_mapa3d)
	_nav = Navegacao.new(_mapa3d, 2)
	var tex := ImageTexture.create_from_image(_mapa3d.imagem_minimapa())
	_previa.texture = tex
	_montar_exercitos()
	_atualizar_mapa()


## Castelos, torres e soldados de cada jogador, nas bases do mapa.
func _montar_exercitos() -> void:
	if _exercitos:
		_exercitos.queue_free()
	_soldados.clear()
	_exercitos = Node3D.new()
	_vp.add_child(_exercitos)
	if _mapa3d == null:
		return
	var ocupado := {}
	for i in _mapa3d.bases.size():
		var s: Dictionary = _slots[i]
		var fac: String = s["faccao"]
		var cor: Color = Dados.CORES[i]
		var b: Vector2i = _mapa3d.bases[i]
		var meio := Vector2i(_mapa3d.largura / 2, _mapa3d.altura / 2)
		var dir := Vector2(meio - b).normalized()
		_por_predio("fortaleza", fac, cor, b - Vector2i(2, 2), ocupado)
		var lado := Vector2(-dir.y, dir.x)
		var pedidos := [
			["quartel", dir * 6.0 + lado * 4.0], ["fazenda", -dir * 5.0 + lado * 5.0], ["fazenda", -dir * 5.0 - lado * 2.0],
			[Dados.FACCOES[fac]["torre"], dir * 8.0 - lado * 3.0], ["torre_flechas", dir * 8.0 + lado * 7.5],
			["ferraria", -lado * 6.0], ["santuario", lado * 8.0 - dir * 1.0],
		]
		for p in pedidos:
			var off: Vector2 = p[1]
			var t: String = p[0]
			var tam: Vector2i = Dados.ESTRUTURAS[t]["tam"]
			var c := b + Vector2i(roundi(off.x), roundi(off.y)) - tam / 2
			_por_predio(t, fac, cor, c, ocupado)
		# soldados: um pouco de cada tipo do exército
		var tipos: Array = Dados.FACCOES[fac]["unidades"]
		for k in 9:
			var t: String = tipos[[0, 1, 1, 2, 2, 3, 4, 1, 5][k]]
			var inf: Dictionary = Dados.UNIDADES[t]
			var rig := ModelosRTS.rig_unidade(inf["modelo"], cor)
			rig.scale = Vector3.ONE * float(inf.get("escala", 1.0))
			_exercitos.add_child(rig)
			var cel := b + Vector2i(roundi(dir.x * 5.0), roundi(dir.y * 5.0)) + Vector2i(k % 3 - 1, k / 3 - 1)
			var casa := Mapa.centro_celula(_mapa3d.livre_mais_proxima(cel, 0))
			rig.position = casa
			_soldados.append([rig, casa, PackedVector3Array(), 0, randf_range(0.0, 2.5), float(inf["vel"]) * 0.8])


func _por_predio(t: String, fac: String, cor: Color, c: Vector2i, ocupado: Dictionary) -> void:
	var tam: Vector2i = Dados.ESTRUTURAS[t]["tam"]
	for x in tam.x:
		for z in tam.y:
			if ocupado.has(c + Vector2i(x, z)):
				return
	if not _mapa3d.area_livre(c, tam):
		return
	for x in tam.x:
		for z in tam.y:
			ocupado[c + Vector2i(x, z)] = true
	var m := ModelosRTS.estrutura(t, fac, cor)
	var raiz := Node3D.new()
	raiz.position = Vector3(c.x, Mapa.altura_celula(c), c.y)
	var base := MeshInstance3D.new()
	base.mesh = m["base"]
	raiz.add_child(base)
	if m["topo"] != null:
		var topo := MeshInstance3D.new()
		topo.mesh = m["topo"]
		topo.position = Vector3(tam.x * 0.5, m["altura_topo"], tam.y * 0.5)
		topo.rotation.y = randf() * TAU
		raiz.add_child(topo)
	_exercitos.add_child(raiz)


func _animar_soldados(delta: float) -> void:
	for s in _soldados:
		var rig: RigVoxel = s[0]
		if not is_instance_valid(rig):
			continue
		var cam: PackedVector3Array = s[2]
		if s[3] >= cam.size():
			rig.andando = false
			s[4] -= delta
			if s[4] <= 0.0:
				# passeia perto de casa
				var casa: Vector3 = s[1]
				var alvo := casa + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
				s[2] = _nav.caminho(0, rig.position, alvo)
				s[3] = 0
				s[4] = randf_range(1.5, 4.0)
			continue
		var p: Vector3 = cam[s[3]]
		var d := Vector3(p.x - rig.position.x, 0, p.z - rig.position.z)
		if d.length() < 0.15:
			s[3] += 1
			continue
		rig.andando = true
		var nova := rig.position + d.normalized() * float(s[5]) * delta
		nova.y = Mapa.altura_em(nova)
		rig.position = nova
		rig.rotation.y = lerp_angle(rig.rotation.y, atan2(d.x, d.z), minf(1.0, delta * 8.0))


# --- Interface ----------------------------------------------------------------------

func _montar_interface() -> void:
	# escurece a esquerda (atrás do painel) e as bordas (vinheta)
	add_child(_gradiente_tela(Vector2(0, 0.5), Vector2(1, 0.5),
		[Color(0.02, 0.03, 0.05, 0.92), Color(0.02, 0.03, 0.05, 0.55), Color(0, 0, 0, 0)], [0.0, 0.38, 0.62]))
	var vinheta := _gradiente_tela(Vector2(0.5, 0.5), Vector2(1.05, 1.05), [Color(0, 0, 0, 0), Color(0, 0, 0, 0.55)], [0.55, 1.0])
	(vinheta.texture as GradientTexture2D).fill = GradientTexture2D.FILL_RADIAL
	add_child(vinheta)

	var margem := MarginContainer.new()
	margem.set_anchors_preset(Control.PRESET_FULL_RECT)
	margem.add_theme_constant_override("margin_left", 80)
	margem.add_theme_constant_override("margin_right", 60)
	margem.add_theme_constant_override("margin_top", 46)
	margem.add_theme_constant_override("margin_bottom", 40)
	add_child(margem)
	var linha := HBoxContainer.new()
	margem.add_child(linha)

	var col := VBoxContainer.new()
	col.name = "Coluna"
	col.custom_minimum_size = Vector2(820, 0)
	col.add_theme_constant_override("separation", 10)
	linha.add_child(col)

	# título
	var titulo := Label.new()
	titulo.name = "Titulo"
	titulo.text = "BASTION HORDERS"
	titulo.add_theme_font_override("font", _fonte_titulo)
	titulo.add_theme_font_size_override("font_size", 104)
	titulo.add_theme_color_override("font_color", OURO)
	titulo.add_theme_color_override("font_outline_color", Color("#2a1c0c"))
	titulo.add_theme_constant_override("outline_size", 12)
	titulo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	titulo.add_theme_constant_override("shadow_offset_x", 0)
	titulo.add_theme_constant_override("shadow_offset_y", 6)
	titulo.add_theme_constant_override("shadow_outline_size", 18)
	col.add_child(titulo)
	col.add_child(_filete(520))
	var sub := Label.new()
	sub.text = "Hordas, muralhas e torres  ·  PvP local em tela dividida"
	sub.add_theme_font_override("font", _fonte_italico)
	sub.add_theme_font_size_override("font_size", 28)
	sub.add_theme_color_override("font_color", Color("#c8ccd6"))
	col.add_child(sub)
	col.add_child(_espaco(14))

	# painel
	var painel := PanelContainer.new()
	painel.name = "Painel"
	var estilo := _caixa(Color(0.05, 0.065, 0.09, 0.82), Color(OURO_ESCURO, 0.8), 1, 10, 18)
	estilo.content_margin_left = 26
	estilo.content_margin_right = 26
	estilo.content_margin_top = 20
	estilo.content_margin_bottom = 22
	painel.add_theme_stylebox_override("panel", estilo)
	col.add_child(painel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	painel.add_child(pv)

	pv.add_child(_cabecalho("MODO DE JOGO"))
	var modos := HBoxContainer.new()
	modos.add_theme_constant_override("separation", 10)
	_b1v1 = _botao("1 contra 1", func() -> void: _definir_modo("1v1"))
	_b2v2 = _botao("2 contra 2", func() -> void: _definir_modo("2v2"))
	_bonline = _botao("Online 1 contra 1", func() -> void: _definir_modo("online"))
	_bonline.tooltip_text = "Contra um amigo em outro computador (rede local ou internet, porta %d)" % Rede.PORTA
	_bsobre = _botao("Contra a Horda", func() -> void: _definir_modo("sobrevivencia"))
	_bsobre.tooltip_text = "Sozinho ou em dupla (com outra pessoa ou a IA), contra a horda: Sobrevivência, Hordas Infinitas, Resistência e Caçada aos Chefes."
	for b: Button in [_b1v1, _b2v2, _bsobre, _bonline]:
		b.custom_minimum_size = Vector2(186, 46)
		modos.add_child(b)
	pv.add_child(modos)
	var lr := HBoxContainer.new()
	lr.add_theme_constant_override("separation", 14)
	_bregra = _botao("", _ciclar_regra)
	_bregra.custom_minimum_size = Vector2(330, 46)
	_bregra.add_theme_color_override("font_color", Color("#ffe2a0"))
	lr.add_child(_bregra)
	_desc_regra = Label.new()
	_desc_regra.add_theme_font_size_override("font_size", 15)
	_desc_regra.add_theme_color_override("font_color", Color("#c8c0ac"))
	_desc_regra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_regra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desc_regra.custom_minimum_size = Vector2(0, 46)
	_desc_regra.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lr.add_child(_desc_regra)
	pv.add_child(lr)

	pv.add_child(_espaco(4))
	pv.add_child(_cabecalho("CAMPO DE BATALHA"))
	var lm := HBoxContainer.new()
	lm.add_theme_constant_override("separation", 16)
	var lmv := VBoxContainer.new()
	lmv.add_theme_constant_override("separation", 8)
	lmv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lmb := HBoxContainer.new()
	lmb.add_theme_constant_override("separation", 10)
	_bmapa = _botao("", _ciclar_mapa)
	_bmapa.custom_minimum_size = Vector2(330, 46)
	lmb.add_child(_bmapa)
	var sorteio := _botao("Outro terreno", _novo_terreno)
	sorteio.custom_minimum_size = Vector2(170, 46)
	sorteio.tooltip_text = "Sorteia outro terreno do mesmo tipo de mapa"
	lmb.add_child(sorteio)
	lmv.add_child(lmb)
	var lmc := HBoxContainer.new()
	lmc.add_theme_constant_override("separation", 10)
	_btam = _botao("", _ciclar_tamanho)
	_btam.custom_minimum_size = Vector2(250, 40)
	_btam.add_theme_font_size_override("font_size", 16)
	lmc.add_child(_btam)
	_bqual = _botao("", _ciclar_qualidade)
	_bqual.custom_minimum_size = Vector2(250, 40)
	_bqual.add_theme_font_size_override("font_size", 16)
	_bqual.tooltip_text = "Alta: brilho e sombras longas · Média: sombras · Baixa: sem sombras e resolução 3D reduzida"
	lmc.add_child(_bqual)
	lmv.add_child(lmc)
	_desc_mapa = Label.new()
	_desc_mapa.add_theme_font_size_override("font_size", 16)
	_desc_mapa.add_theme_color_override("font_color", TINTA_FRACA)
	_desc_mapa.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lmv.add_child(_desc_mapa)
	lm.add_child(lmv)
	var moldura := PanelContainer.new()
	var em := _caixa(Color(0, 0, 0, 0.5), Color(OURO_ESCURO, 0.9), 1, 4)
	em.set_content_margin_all(3)
	moldura.add_theme_stylebox_override("panel", em)
	_previa = TextureRect.new()
	_previa.custom_minimum_size = Vector2(96, 96)
	_previa.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_previa.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	moldura.add_child(_previa)
	lm.add_child(moldura)
	pv.add_child(lm)

	pv.add_child(_espaco(4))
	pv.add_child(_cabecalho("EXÉRCITOS"))
	_lista = VBoxContainer.new()
	_lista.add_theme_constant_override("separation", 8)
	pv.add_child(_lista)

	_aviso = Label.new()
	_aviso.add_theme_color_override("font_color", Color("#ff8a6a"))
	pv.add_child(_aviso)

	var acoes := HBoxContainer.new()
	acoes.add_theme_constant_override("separation", 10)
	_comecar = _botao("COMEÇAR BATALHA", _comecar_partida)
	_comecar.custom_minimum_size = Vector2(310, 62)
	_comecar.add_theme_font_size_override("font_size", 22)
	_comecar.add_theme_stylebox_override("normal", _caixa(Color("#7a5a24"), OURO, 1, 8, 10))
	_comecar.add_theme_stylebox_override("hover", _caixa(Color("#9a7430"), Color("#ffe2a0"), 2, 8, 14))
	_comecar.add_theme_stylebox_override("pressed", _caixa(Color("#5a4018"), OURO, 2, 8, 6))
	_comecar.add_theme_color_override("font_color", Color("#fff4dc"))
	_comecar.add_theme_color_override("font_hover_color", Color.WHITE)
	acoes.add_child(_comecar)
	var btut := _botao("Tutorial" + (" ✓" if Perfil.tutorial_feito else ""), _comecar_tutorial)
	btut.custom_minimum_size = Vector2(134, 62)
	btut.tooltip_text = "Aprenda a evoluir a base, montar defesas, usar muralhas e repelir ataques"
	if not Perfil.tutorial_feito:
		btut.add_theme_stylebox_override("normal", _caixa(Color(0.11, 0.14, 0.19, 0.94), OURO, 1, 8, 6))
		btut.add_theme_color_override("font_color", Color("#ffe8b0"))
	acoes.add_child(btut)
	var bperfil := _botao("Perfil", _abrir_perfil)
	bperfil.custom_minimum_size = Vector2(104, 62)
	bperfil.tooltip_text = "Seu nome, sua cor e seu estandarte"
	acoes.add_child(bperfil)
	var bconq := _botao("Conquistas", _abrir_conquistas)
	bconq.custom_minimum_size = Vector2(134, 62)
	acoes.add_child(bconq)
	var sair := _botao("Sair", get_tree().quit)
	sair.custom_minimum_size = Vector2(88, 62)
	acoes.add_child(sair)
	pv.add_child(_espaco(2))
	pv.add_child(acoes)

	var ajuda := Label.new()
	ajuda.text = "Controle: A escolhe · direcional navega · Start pausa na partida\nCada jogador humano ganha um pedaço da tela. Conecte os controles antes de começar."
	ajuda.add_theme_color_override("font_color", Color("#7a8494"))
	ajuda.add_theme_font_size_override("font_size", 14)
	col.add_child(_espaco(6))
	col.add_child(ajuda)

	# legenda do mapa, no canto de baixo à direita
	var dir := VBoxContainer.new()
	dir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dir.alignment = BoxContainer.ALIGNMENT_END
	linha.add_child(dir)
	_legenda_nome = Label.new()
	_legenda_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_legenda_nome.add_theme_font_override("font", _fonte_titulo)
	_legenda_nome.add_theme_font_size_override("font_size", 54)
	_legenda_nome.add_theme_color_override("font_color", Color("#f4ead8"))
	_legenda_nome.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_legenda_nome.add_theme_constant_override("outline_size", 8)
	dir.add_child(_legenda_nome)
	_legenda_desc = Label.new()
	_legenda_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_legenda_desc.add_theme_font_override("font", _fonte_italico)
	_legenda_desc.add_theme_font_size_override("font_size", 24)
	_legenda_desc.add_theme_color_override("font_color", Color("#e0d8c8"))
	_legenda_desc.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_legenda_desc.add_theme_constant_override("outline_size", 6)
	dir.add_child(_legenda_desc)

	_cortina = ColorRect.new()
	_cortina.color = Color.BLACK
	_cortina.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cortina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cortina)


func _gradiente_tela(de: Vector2, ate: Vector2, cores: Array, pontos: Array) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray(cores)
	g.offsets = PackedFloat32Array(pontos)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = de
	t.fill_to = ate
	t.width = 256
	t.height = 256
	var r := TextureRect.new()
	r.texture = t
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Linha dourada que some nas pontas.
func _filete(largura: float) -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(OURO, 0.0), OURO, Color(OURO, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 2
	var r := TextureRect.new()
	r.texture = t
	r.custom_minimum_size = Vector2(largura, 2)
	r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	return r


func _cabecalho(texto: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = texto
	l.add_theme_font_override("font", _fonte_forte)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", OURO)
	h.add_child(l)
	var f := _filete(200)
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(f)
	return h


func _espaco(altura_px: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, altura_px)
	return c


func _botao(texto: String, acao: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(200, 46)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(acao)
	b.pressed.connect(func() -> void: Som.ui("ok"))
	b.mouse_entered.connect(func() -> void: _realcar(b, true))
	b.mouse_exited.connect(func() -> void: _realcar(b, false))
	b.focus_entered.connect(func() -> void: _realcar(b, true))
	b.focus_exited.connect(func() -> void: _realcar(b, false))
	return b


func _realcar(b: Button, sim: bool) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2.ONE * (1.035 if sim else 1.0), 0.18)


## Abertura: a cortina preta some, o título desce e o painel sobe.
func _entrada() -> void:
	var col := find_child("Coluna", true, false) as Control
	var tw := create_tween().set_parallel()
	tw.tween_property(_cortina, "color:a", 0.0, 1.2).set_trans(Tween.TRANS_SINE)
	if col:
		col.modulate.a = 0.0
		tw.tween_property(col, "modulate:a", 1.0, 0.9).set_delay(0.35)
	await get_tree().process_frame
	var painel := find_child("Painel", true, false) as Control
	var titulo := find_child("Titulo", true, false) as Control
	if titulo:
		var y := titulo.position.y
		titulo.position.y = y - 30
		create_tween().tween_property(titulo, "position:y", y, 1.0).set_delay(0.3).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	if painel:
		var y2 := painel.position.y
		painel.position.y = y2 + 40
		create_tween().tween_property(painel, "position:y", y2, 1.0).set_delay(0.45).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


## Escurece rápido, faz `acao` e clareia (para trocar o diorama sem tranco).
func _transicao(acao: Callable) -> void:
	var tw := create_tween()
	tw.tween_property(_cortina, "color:a", 0.85, 0.18)
	await tw.finished
	acao.call()
	await get_tree().process_frame
	create_tween().tween_property(_cortina, "color:a", 0.0, 0.45)


# --- Escolhas ------------------------------------------------------------------------

func _definir_modo(m: String, refazer := true) -> void:
	var mudou := m != _modo
	_modo = m
	_b1v1.modulate = Color.WHITE if m == "1v1" else Color(0.55, 0.55, 0.6)
	_b2v2.modulate = Color.WHITE if m == "2v2" else Color(0.55, 0.55, 0.6)
	_bonline.modulate = Color.WHITE if m == "online" else Color(0.55, 0.55, 0.6)
	_bsobre.modulate = Color.WHITE if m == "sobrevivencia" else Color(0.55, 0.55, 0.6)
	_comecar.visible = m != "online"
	if m != "online" and _lobby:
		_lobby.cancelar()
	if m != "sobrevivencia":
		for sl: Dictionary in _slots:
			if sl["tipo"] == "vazio":
				sl["tipo"] = "ia"
				sl["dispositivo"] = -2
	_atualizar_regra()
	_montar_slots()
	if refazer and mudou:
		_transicao(_refazer_diorama)


func _regra() -> String:
	return _regra_pve if _modo == "sobrevivencia" else _regra_pvp


func _ciclar_regra() -> void:
	if _modo == "sobrevivencia":
		_regra_pve = Regras.ORDEM_PVE[(Regras.ORDEM_PVE.find(_regra_pve) + 1) % Regras.ORDEM_PVE.size()]
	else:
		_regra_pvp = Regras.ORDEM_PVP[(Regras.ORDEM_PVP.find(_regra_pvp) + 1) % Regras.ORDEM_PVP.size()]
	_atualizar_regra()
	if _modo == "sobrevivencia":
		_refazer_mantendo_foco()


func _atualizar_regra() -> void:
	if _bregra == null:
		return
	var r := _regra()
	var info: Dictionary = Regras.PVE[r] if _modo == "sobrevivencia" else Regras.PVP[r]
	_bregra.text = "◀  %s  ▶" % info["nome"]
	_desc_regra.text = info["desc"]
	_bregra.tooltip_text = "Troca a regra da partida"


func _ciclar_mapa() -> void:
	var ops: Array = ["aleatorio"] + Mapa.ORDEM_TIPOS
	_mapa = ops[(ops.find(_mapa) + 1) % ops.size()]
	_transicao(_refazer_diorama)


func _ciclar_tamanho() -> void:
	_tamanho = Mapa.ORDEM_TAMANHOS[(Mapa.ORDEM_TAMANHOS.find(_tamanho) + 1) % Mapa.ORDEM_TAMANHOS.size()]
	_transicao(_refazer_diorama)


func _ciclar_qualidade() -> void:
	var ops := ["alta", "media", "baixa"]
	_qualidade = ops[(ops.find(_qualidade) + 1) % ops.size()]
	_atualizar_mapa()


func _novo_terreno() -> void:
	_semente = randi() % 100000
	_transicao(_refazer_diorama)


func _atualizar_mapa() -> void:
	var tipo := _tipo_resolvido()
	var info: Dictionary = Mapa.TIPOS[tipo]
	if _mapa == "aleatorio":
		_bmapa.text = "◀  Mapa: Aleatório  ▶"
		_desc_mapa.text = "Sorteado entre os %d campos. Desta vez: %s." % [Mapa.ORDEM_TIPOS.size(), info["nome"]]
	else:
		_bmapa.text = "◀  Mapa: %s  ▶" % info["nome"]
		_desc_mapa.text = info["desc"]
	var tams: Array = Mapa.TAMANHOS[_tamanho]
	var lado: int = tams[1] if _modo in ["2v2", "sobrevivencia"] else tams[0]
	_btam.text = "◀  Tamanho: %s (%d²)  ▶" % [Mapa.NOMES_TAMANHO[_tamanho], lado]
	_bqual.text = "◀  Gráficos: %s  ▶" % {"alta": "Alta", "media": "Média", "baixa": "Baixa"}[_qualidade]
	_legenda_nome.text = info["nome"]
	_legenda_desc.text = info["desc"]


func _n() -> int:
	return 4 if _modo == "2v2" else 2


## Cor do slot: a do perfil para quem joga no teclado; as outras seguem a ordem.
func _cor_slot(i: int) -> Color:
	var s: Dictionary = _slots[i]
	if s["tipo"] == "humano" and s["dispositivo"] == -1:
		return Perfil.cor()
	return Dados.CORES[i]


## `i`: o slot (contra a horda, o segundo pode ficar vazio: joga-se sozinho).
func _opcoes_controle(i := -1) -> Array:
	var ops: Array = [
		{"txt": "IA Normal", "tipo": "ia", "dispositivo": -2, "dificuldade": 1},
		{"txt": "IA Difícil", "tipo": "ia", "dispositivo": -2, "dificuldade": 2},
		{"txt": "IA Fácil", "tipo": "ia", "dispositivo": -2, "dificuldade": 0},
		{"txt": "Teclado + Mouse", "tipo": "humano", "dispositivo": -1, "dificuldade": 1},
	]
	for d in Input.get_connected_joypads():
		ops.append({"txt": "Controle %d" % (d + 1), "tipo": "humano", "dispositivo": d, "dificuldade": 1})
	if _modo == "sobrevivencia" and i == 1:
		ops.append({"txt": "Ninguém (sozinho)", "tipo": "vazio", "dispositivo": -3, "dificuldade": 1})
	return ops


func _txt_controle(s: Dictionary, i := -1) -> String:
	for o in _opcoes_controle(i):
		if o["tipo"] == s["tipo"] and o["dispositivo"] == s["dispositivo"] and (o["tipo"] != "ia" or o["dificuldade"] == s.get("dificuldade", 1)):
			return o["txt"]
	return "IA Normal"


func _montar_slots() -> void:
	for f in _lista.get_children():
		f.queue_free()
	if _modo == "online":
		_montar_online()
		return
	var foco_inicial: Control = null
	for i in _n():
		var s: Dictionary = _slots[i]
		var fac: Dictionary = Dados.FACCOES[s["faccao"]]
		var cartao := PanelContainer.new()
		var cor_slot := _cor_slot(i)
		var est := _caixa(Color(0.08, 0.1, 0.13, 0.75), Color(cor_slot, 0.35), 1, 6)
		est.border_width_left = 5
		est.border_color = Color(cor_slot, 0.9)
		est.content_margin_top = 8
		est.content_margin_bottom = 8
		cartao.add_theme_stylebox_override("panel", est)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		cartao.add_child(v)
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 12)
		v.add_child(linha)
		if s["tipo"] == "humano" and s["dispositivo"] == -1:
			var tr := TextureRect.new()
			tr.texture = Perfil.meu_estandarte()
			tr.custom_minimum_size = Vector2(30, 40)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			linha.add_child(tr)
		var nome := Label.new()
		var nome_j := Perfil.nome if s["tipo"] == "humano" and s["dispositivo"] == -1 and Perfil.nome != "" else Dados.NOMES_COR[i]
		nome.text = "%s\n%s" % [nome_j, "Defensor" if _modo == "sobrevivencia" else "Time %s" % ["A", "B"][i % 2]]
		nome.custom_minimum_size = Vector2(118 if not (s["tipo"] == "humano" and s["dispositivo"] == -1) else 80, 0)
		nome.add_theme_font_override("font", _fonte_forte)
		nome.add_theme_font_size_override("font_size", 16)
		nome.add_theme_color_override("font_color", cor_slot.lightened(0.35))
		linha.add_child(nome)
		var bc := _botao("◀  %s  ▶" % _txt_controle(s, i), func() -> void: _ciclar_controle(i))
		bc.custom_minimum_size = Vector2(250, 44)
		linha.add_child(bc)
		var bf := _botao("◀  %s  ▶" % fac["nome"], func() -> void: _ciclar_faccao(i))
		bf.custom_minimum_size = Vector2(250, 44)
		bf.add_theme_color_override("font_color", fac["cor_ui"])
		bf.add_theme_color_override("font_hover_color", (fac["cor_ui"] as Color).lightened(0.3))
		bf.add_theme_color_override("font_focus_color", (fac["cor_ui"] as Color).lightened(0.3))
		linha.add_child(bf)
		var desc := Label.new()
		desc.text = fac["bonus"]
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 14)
		desc.add_theme_color_override("font_color", TINTA_FRACA)
		v.add_child(desc)
		if s["tipo"] == "vazio":
			cartao.modulate = Color(1, 1, 1, 0.5)
			bf.disabled = true
			desc.text = "Vaga livre: você defende sozinho (a horda vem um pouco menor)."
		_lista.add_child(cartao)
		if foco_inicial == null:
			foco_inicial = bc
	if _modo == "sobrevivencia":
		var info := Label.new()
		info.text = "%s  ·  %s." % [Regras.PVE[_regra_pve]["nome"], Conquistas.texto_recorde(_regra_pve)]
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_theme_font_size_override("font_size", 15)
		info.add_theme_color_override("font_color", Color("#ff9a8a"))
		_lista.add_child(info)
	if foco_inicial and not get_viewport().gui_get_focus_owner():
		foco_inicial.call_deferred("grab_focus")


## Online: sua facção, o IP do anfitrião e os botões de hospedar/entrar.
func _montar_online() -> void:
	if _lobby == null:
		_lobby = Lobby.new()
		add_child(_lobby)
		_lobby.status.connect(func(t: String, erro: bool) -> void:
			if _status_rede:
				_status_rede.text = t
				_status_rede.add_theme_color_override("font_color", Color("#ff8a6a") if erro else Color("#a8e0ff")))
		_lobby.comecar.connect(_comecar_online)
	var fac: Dictionary = Dados.FACCOES[_slots[0]["faccao"]]
	var cartao := PanelContainer.new()
	var est := _caixa(Color(0.08, 0.1, 0.13, 0.75), Color(OURO, 0.35), 1, 6)
	est.content_margin_top = 10
	est.content_margin_bottom = 10
	est.content_margin_left = 12
	cartao.add_theme_stylebox_override("panel", est)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	cartao.add_child(v)
	var l1 := HBoxContainer.new()
	l1.add_theme_constant_override("separation", 12)
	v.add_child(l1)
	var nome := Label.new()
	nome.text = "Sua facção"
	nome.custom_minimum_size = Vector2(118, 0)
	nome.add_theme_font_override("font", _fonte_forte)
	nome.add_theme_font_size_override("font_size", 16)
	l1.add_child(nome)
	var bf := _botao("◀  %s  ▶" % fac["nome"], func() -> void: _ciclar_faccao(0))
	bf.custom_minimum_size = Vector2(250, 44)
	bf.add_theme_color_override("font_color", fac["cor_ui"])
	l1.add_child(bf)
	var desc := Label.new()
	desc.text = fac["bonus"]
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", TINTA_FRACA)
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l1.add_child(desc)
	var l2 := HBoxContainer.new()
	l2.add_theme_constant_override("separation", 10)
	v.add_child(l2)
	var bh := _botao("Hospedar partida", _hospedar)
	bh.custom_minimum_size = Vector2(220, 46)
	bh.tooltip_text = "Abre a sala no seu computador. O mapa e o tamanho são os escolhidos acima."
	l2.add_child(bh)
	_campo_ip = LineEdit.new()
	_campo_ip.text = _ip
	_campo_ip.placeholder_text = "IP do anfitrião (ex.: 192.168.0.10)"
	_campo_ip.custom_minimum_size = Vector2(250, 46)
	_campo_ip.add_theme_font_size_override("font_size", 17)
	l2.add_child(_campo_ip)
	var be := _botao("Entrar", _entrar)
	be.custom_minimum_size = Vector2(140, 46)
	l2.add_child(be)
	_status_rede = Label.new()
	_status_rede.text = "Um hospeda e o outro entra com o IP dele. Pela internet, o anfitrião libera a porta %d (UDP) no roteador." % Rede.PORTA
	_status_rede.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_rede.add_theme_font_size_override("font_size", 15)
	_status_rede.add_theme_color_override("font_color", TINTA_FRACA)
	v.add_child(_status_rede)
	_lista.add_child(cartao)


func _hospedar() -> void:
	_lobby.faccao = _slots[0]["faccao"]
	_lobby.qualidade = _qualidade
	_lobby.perfil = Perfil.dados()
	_lobby.cfg_base = {"semente": _semente if _semente > 0 else 1, "mapa": _tipo_resolvido(), "tamanho": _tamanho, "regra": _regra_pvp}
	_lobby.hospedar(Rede.PORTA)


func _entrar() -> void:
	_ip = _campo_ip.text.strip_edges()
	var porta := Rede.PORTA
	var ip := _ip
	if ip.count(":") == 1:
		porta = int(ip.split(":")[1])
		ip = ip.split(":")[0]
	if ip == "":
		_status_rede.text = "Digite o IP do anfitrião."
		return
	_lobby.faccao = _slots[0]["faccao"]
	_lobby.qualidade = _qualidade
	_lobby.perfil = Perfil.dados()
	_lobby.entrar(ip, porta)


func _comecar_online(cfg: Dictionary) -> void:
	Partida.config = cfg
	var tw := create_tween()
	tw.tween_property(_cortina, "color:a", 1.0, 0.4)
	await tw.finished
	get_tree().change_scene_to_file(CENA_PARTIDA)


func _ciclar_controle(i: int) -> void:
	var ops := _opcoes_controle(i)
	var atual := 0
	for k in ops.size():
		var o: Dictionary = ops[k]
		if o["txt"] == _txt_controle(_slots[i], i):
			atual = k
	var o: Dictionary = ops[(atual + 1) % ops.size()]
	_slots[i]["tipo"] = o["tipo"]
	_slots[i]["dispositivo"] = o["dispositivo"]
	_slots[i]["dificuldade"] = o["dificuldade"]
	_refazer_mantendo_foco()


func _ciclar_faccao(i: int) -> void:
	var k := Dados.ORDEM_FACCOES.find(_slots[i]["faccao"])
	_slots[i]["faccao"] = Dados.ORDEM_FACCOES[(k + 1) % Dados.ORDEM_FACCOES.size()]
	_refazer_mantendo_foco()
	_t_refazer = 0.35  # troca os castelos do diorama quando parar de ciclar


## Botão em foco: cartão (PanelContainer) > VBox > linha (HBox) > botão.
func _refazer_mantendo_foco() -> void:
	var dono := get_viewport().gui_get_focus_owner()
	var cartao_i := -1
	var col := -1
	if dono:
		var linha := dono.get_parent()
		var cartao := linha.get_parent().get_parent() if linha and linha.get_parent() else null
		if cartao and cartao.get_parent() == _lista:
			cartao_i = cartao.get_index()
			col = dono.get_index()
	_montar_slots()
	if cartao_i >= 0:
		await get_tree().process_frame
		var cartao := _lista.get_child(cartao_i)
		if cartao:
			var linha := cartao.get_child(0).get_child(0)
			if col < linha.get_child_count():
				(linha.get_child(col) as Control).grab_focus()


func _comecar_tutorial() -> void:
	if _lobby:
		_lobby.cancelar()
	var disp := -1
	for s: Dictionary in _slots:
		if s["tipo"] == "humano":
			disp = s["dispositivo"]
			break
	var slot_j := {"tipo": "humano", "dispositivo": disp, "faccao": "humanos", "dificuldade": 1}
	if disp == -1:
		slot_j["perfil"] = Perfil.dados()
	Partida.config = {
		"modo": "tutorial",
		"semente": Tutorial.SEMENTE_TUTORIAL,
		"mapa": "vale",
		"tamanho": "normal",
		"qualidade": _qualidade,
		"slots": [
			slot_j,
			{"tipo": "ia", "dispositivo": -2, "faccao": "goblins", "dificuldade": 0},
		],
	}
	var tw := create_tween()
	tw.tween_property(_cortina, "color:a", 1.0, 0.45)
	await tw.finished
	get_tree().change_scene_to_file(CENA_PARTIDA)


func _comecar_partida() -> void:
	var usados := {}
	for i in _n():
		var s: Dictionary = _slots[i]
		if s["tipo"] == "humano":
			if usados.has(s["dispositivo"]):
				_aviso.text = "Dois jogadores estão usando o mesmo controle."
				Som.ui("nao")
				return
			usados[s["dispositivo"]] = true
	var slots: Array = []
	for i in _n():
		if _slots[i]["tipo"] == "vazio":
			continue
		var sl: Dictionary = _slots[i].duplicate()
		if sl["tipo"] == "humano" and sl["dispositivo"] == -1:
			sl["perfil"] = Perfil.dados()
		slots.append(sl)
	Partida.config = {"modo": _modo, "regra": _regra(), "semente": _semente, "slots": slots, "mapa": _tipo_resolvido(),
		"tamanho": _tamanho, "qualidade": _qualidade}
	var tw := create_tween()
	tw.tween_property(_cortina, "color:a", 1.0, 0.5)
	await tw.finished
	get_tree().change_scene_to_file(CENA_PARTIDA)


# --- Perfil e conquistas --------------------------------------------------------------

func _fechar_sobreposicao() -> void:
	if _sobreposicao:
		_sobreposicao.queue_free()
		_sobreposicao = null
	_montar_slots()


func _nova_sobreposicao(titulo: String) -> VBoxContainer:
	if _sobreposicao:
		_sobreposicao.queue_free()
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	var fundo := ColorRect.new()
	fundo.color = Color(0.02, 0.03, 0.05, 0.72)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(fundo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(centro)
	var painel := PanelContainer.new()
	var sb := _caixa(Color(0.05, 0.065, 0.09, 0.96), Color(OURO_ESCURO, 0.9), 1, 12, 24)
	sb.set_content_margin_all(30)
	painel.add_theme_stylebox_override("panel", sb)
	centro.add_child(painel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	painel.add_child(v)
	var t := Label.new()
	t.text = titulo
	t.add_theme_font_override("font", _fonte_titulo)
	t.add_theme_font_size_override("font_size", 46)
	t.add_theme_color_override("font_color", OURO)
	v.add_child(t)
	v.add_child(_filete(420))
	add_child(raiz)
	move_child(raiz, _cortina.get_index())
	_sobreposicao = raiz
	raiz.modulate.a = 0.0
	raiz.create_tween().tween_property(raiz, "modulate:a", 1.0, 0.18)
	return v


func _abrir_perfil() -> void:
	var v := _nova_sobreposicao("Perfil")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 28)
	v.add_child(h)
	var previa := TextureRect.new()
	previa.custom_minimum_size = Vector2(150, 200)
	previa.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	previa.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	previa.texture = Perfil.meu_estandarte()
	h.add_child(previa)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	h.add_child(col)
	var ln := Label.new()
	ln.text = "Nome na partida"
	ln.add_theme_color_override("font_color", TINTA_FRACA)
	col.add_child(ln)
	var campo := LineEdit.new()
	campo.text = Perfil.nome
	campo.placeholder_text = "(usa o nome da cor)"
	campo.max_length = 16
	campo.custom_minimum_size = Vector2(340, 46)
	campo.text_changed.connect(func(t: String) -> void: Perfil.nome = t.strip_edges())
	col.add_child(campo)
	var bcor := _botao("", func() -> void: pass)
	var bfundo := _botao("", func() -> void: pass)
	var bemb := _botao("", func() -> void: pass)
	var atualizar := func() -> void:
		bcor.text = "◀  Cor: %s  ▶" % Perfil.NOMES_CORES[Perfil.cor_i]
		bcor.add_theme_color_override("font_color", Perfil.cor().lightened(0.2))
		bcor.add_theme_color_override("font_hover_color", Perfil.cor().lightened(0.4))
		bfundo.text = "◀  Fundo: %s  ▶" % Perfil.FUNDOS[Perfil.fundo_i]
		bemb.text = "◀  Emblema: %s  ▶" % Perfil.NOMES_EMBLEMAS[Perfil.emblema_i]
		previa.texture = Perfil.meu_estandarte()
	bcor.pressed.connect(func() -> void:
		Perfil.cor_i = (Perfil.cor_i + 1) % Perfil.CORES.size()
		atualizar.call())
	bfundo.pressed.connect(func() -> void:
		Perfil.fundo_i = (Perfil.fundo_i + 1) % Perfil.FUNDOS.size()
		atualizar.call())
	bemb.pressed.connect(func() -> void:
		Perfil.emblema_i = (Perfil.emblema_i + 1) % Perfil.EMBLEMAS.size()
		atualizar.call())
	for b: Button in [bcor, bfundo, bemb]:
		b.custom_minimum_size = Vector2(340, 46)
		col.add_child(b)
	atualizar.call()
	var dica := Label.new()
	dica.text = "Vale para quem joga no teclado e mouse (e para você no online).\nO estandarte aparece na HUD, na sua Fortaleza e no placar."
	dica.add_theme_font_size_override("font_size", 14)
	dica.add_theme_color_override("font_color", TINTA_FRACA)
	v.add_child(dica)
	var ok := _botao("Salvar e voltar", func() -> void:
		Perfil.salvar()
		_fechar_sobreposicao())
	ok.custom_minimum_size = Vector2(300, 52)
	v.add_child(ok)
	bcor.call_deferred("grab_focus")


func _abrir_conquistas() -> void:
	var v := _nova_sobreposicao("Conquistas  ·  %d / %d" % [Conquistas.feitas(), Conquistas.LISTA.size()])
	var rec := Label.new()
	var partes: Array[String] = []
	for k in Regras.ORDEM_PVE:
		partes.append("%s — %s" % [Regras.PVE[k]["nome"], Conquistas.texto_recorde(k).trim_prefix("Recorde: ")])
	rec.text = "Recordes:  " + "   ·   ".join(partes)
	rec.add_theme_color_override("font_color", Color("#ff9a8a"))
	v.add_child(rec)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 6)
	for c: Array in Conquistas.LISTA:
		var feita := Conquistas.tem(c[0])
		var selo := TelaFim._selo(c[1], c[2] + ("  (%s)" % Conquistas.data(c[0]) if feita else ""), feita)
		selo.custom_minimum_size = Vector2(300, 0)
		g.add_child(selo)
	v.add_child(g)
	var ok := _botao("Voltar", _fechar_sobreposicao)
	ok.custom_minimum_size = Vector2(260, 50)
	v.add_child(ok)
	ok.call_deferred("grab_focus")
