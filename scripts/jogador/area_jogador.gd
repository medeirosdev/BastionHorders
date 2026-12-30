class_name AreaJogador
extends Control
## Um pedaço da tela dividida: câmera, cursor, seleção, ordens e HUD de um
## jogador humano (teclado+mouse ou controle). Sem jogador = espectador.
##
## Teclado e mouse:
##   Esq: selecionar / caixa / construir (arraste para muros; continua construindo até o botão direito) · Dir: ordem / cancelar
##   WASD, setas ou bordas: câmera · Roda: zoom (o ângulo acompanha) · Shift + botão do meio: arrastar câmera
##   Botão do meio (clicar a roda) arrastando: girar e inclinar livremente · Roda lateral: girar
##   PgUp/PgDn, Ctrl + roda ou botões do minimapa: girar 45° · Ctrl + WASD/setas: girar e inclinar · Home: câmera padrão
##   F3: mostrar FPS
##   R: atacar-mover · F: parar · G: esvaziar torre/muralha · Del: demolir
##   Espaço: último alerta (ou a base) · H: base · Q: todo o exército · E: coletores parados
##   Tab/F1-F4: abas · Z X C V B N M , . : itens da aba · Ctrl+1-9 / 1-9: grupos
## Controle:
##   Analógico esq: cursor · dir: câmera · A: selecionar/construir (segure = caixa/linha)
##   X: ordem (com LT: atacar-mover) · Y: comprar item destacado · Direcional: escolher item
##   LB/RB: abas · B: cancelar · RT: todo o exército · Select: esvaziar/parar
##   L3: base · R3: zoom · Start: pausa · LT+Y: cancelar treino
##   LT + analógico dir: girar e inclinar a câmera

const PITCH := 0.98  # ~56 graus (inclinação padrão)
const ZOOM_MIN := 8.0
const ZOOM_MAX := 85.0
const ZOOM_MAX_ESPECTADOR := 120.0
const TECLAS_ITENS := [KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B, KEY_N, KEY_M, KEY_COMMA, KEY_PERIOD]
const NOMES_TECLAS := ["Z", "X", "C", "V", "B", "N", "M", ",", "."]
const TECLAS_ACOES := [KEY_U, KEY_I, KEY_O]
const NOMES_ACOES := ["U", "I", "O"]

var partida: Partida
var jogador: Jogador
var container: SubViewportContainer
var viewport: SubViewport
var camera: Camera3D
var camada: Control

var foco := Vector3(40, 0, 40)
var zoom := 24.0
var giro := 0.0  # rotação da câmera em torno do foco
var _giro_alvo := NAN  # giro animado (passos de 45°); NAN = parado
var inclinacao := PITCH  # calculada: curva do zoom + _incl_extra
var _incl_extra := 0.0  # ajuste manual da inclinação (botão do meio, Ctrl+W/S)
var _zoom_alvo := NAN  # zoom suave da roda; NAN = parado
var _girando := false
var _mostrar_fps := false
var _grade: MeshInstance3D
var _grade_chave := ""
var _f_normal: Font = preload("res://assets/fonts/Inter-Regular.otf")
var _f_forte: Font = preload("res://assets/fonts/Inter-SemiBold.otf")
var _f_titulo: Font = preload("res://assets/fonts/EBGaramond12-Bold.ttf")
var _estilos: Dictionary = {}
var cursor_fixo := false  # testes automáticos: o mouse real não mexe no cursor
var cursor := Vector2(200, 200)
var escala := 1.0
var selecao: Array = []
var grupos: Dictionary = {}
var aba := 0
var item_sel := 0
var modo := ""          # "", "atacar", "construir"
var tipo_construcao := ""
var mensagens: Array = []

var _caixa_ativa := false
var _caixa_ini := Vector2.ZERO
var _linha_ativa := false
var _linha_ini := Vector2i.ZERO
var _fantasma: Node3D
var _fantasmas_linha: Array[MeshInstance3D] = []
var _mat_ok: StandardMaterial3D
var _mat_ruim: StandardMaterial3D
var _arrastando_camera := false
var _t_ultimo_clique := -10.0
var _pos_ultimo_clique := Vector2.ZERO
var _minimapa_tex: ImageTexture
var _minimapa_base: Image
var _t_minimapa := 0.0
var _r := {}  # retângulos do HUD
var _lt := false
var _t_ultimo_grupo := {}
var _a_segurado := false
var _a_ini := Vector2.ZERO
## Mira de habilidade/poder: {"tipo": "hab"|"poder", "i": int, "u": Unidade, "raio": float}
var _mira: Dictionary = {}
var _anel_mira: MeshInstance3D
## Alertas com lugar: pings no minimapa e Espaço pula para o último.
var _pings: Array = []  # [{"pos": Vector3, "cor": Color, "t": float}]
var _ultimo_alerta := Vector3.INF
var _t_alerta := -100.0
var _hist_ouro: Array = []  # [tempo, ouro coletado] do último minuto
var _t_hist := 0.0
const NOMES_FORMACAO := ["Livre", "Linha", "Cunha", "Quadrado"]
const DESC_FORMACAO := ["Sem formação.", "Linha larga: +15% de dano.", "Cunha em V: +15% de velocidade.", "Quadrado fechado: 25% menos dano recebido, um pouco mais lento."]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	container = SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.process_mode = Node.PROCESS_MODE_INHERIT
	add_child(container)
	viewport = SubViewport.new()
	viewport.world_3d = partida.world3d
	viewport.handle_input_locally = false
	viewport.process_mode = Node.PROCESS_MODE_PAUSABLE
	viewport.positional_shadow_atlas_size = 1024
	if partida.qualidade == "baixa":
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		viewport.scaling_3d_scale = 0.7
	container.add_child(viewport)
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.far = 420.0
	camera.current = true
	var camada_priv := Partida.camada_privada(jogador.idx) if jogador else 1
	camera.cull_mask = 1 | (1 << (camada_priv - 1))
	viewport.add_child(camera)
	if partida.qualidade != "baixa" and not OS.get_cmdline_user_args().has("--sem_contorno"):
		_criar_contorno(camada_priv if jogador else 20)
	camada = Control.new()
	camada.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.set_anchors_preset(Control.PRESET_FULL_RECT)
	camada.draw.connect(_desenhar_hud)
	add_child(camada)
	_mat_ok = _mat_fantasma(Color(0.3, 1.0, 0.4, 0.45))
	_mat_ruim = _mat_fantasma(Color(1.0, 0.25, 0.2, 0.45))


## Contorno de silhueta (pós-processo em tela cheia, só desta câmera).
func _criar_contorno(camada_priv: int) -> void:
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	quad.mesh = qm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/contorno.gdshader")
	mat.render_priority = 10
	mat.set_shader_parameter("espessura", clampf(get_viewport().get_visible_rect().size.y / 800.0, 1.0, 2.0))
	quad.material_override = mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.extra_cull_margin = 16384.0
	quad.layers = 1 << (camada_priv - 1)
	camera.cull_mask |= quad.layers
	quad.position = Vector3(0, 0, -1)
	camera.add_child(quad)


func _mat_fantasma(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = false
	return m


func definir_retangulo(r: Rect2) -> void:
	position = r.position
	size = r.size
	escala = clampf(minf(r.size.x / 1100.0, r.size.y / 620.0), 0.62, 1.25)
	cursor = size * 0.4


func iniciar() -> void:
	if jogador:
		var f := jogador.fortaleza()
		if f:
			foco = f.global_position + Vector3(0, 0, -2)
		jogador.mensagem.connect(_nova_mensagem)
	else:
		foco = Vector3(partida.mapa.largura * 0.5, 0, partida.mapa.altura * 0.5)
		zoom = 70.0
	_minimapa_base = partida.mapa.imagem_minimapa()
	_minimapa_tex = ImageTexture.create_from_image(_minimapa_base)
	partida.mapa.terreno_alterado.connect(func() -> void:
		_minimapa_base = partida.mapa.imagem_minimapa()
		_grade_chave = "")
	_criar_nevoa()
	_atualizar_camera()


## Efeito de tela da névoa de guerra: um quadro preso à câmera, só nesta tela.
func _criar_nevoa() -> void:
	if partida.nevoa == null or jogador == null or not partida.nevoa.textura.has(jogador.time):
		return
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/nevoa.gdshader")
	mat.set_shader_parameter("nevoa", partida.nevoa.textura[jogador.time])
	mat.set_shader_parameter("tamanho_mapa", Vector2(partida.mapa.largura, partida.mapa.altura))
	mat.render_priority = 100
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.extra_cull_margin = 16384.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0, -1)
	mi.layers = 1 << (Partida.camada_privada(jogador.idx) - 1)
	camera.add_child(mi)


func _ve(e: Entidade) -> bool:
	return partida.nevoa == null or jogador == null or partida.nevoa.entidade_visivel(e, jogador.time)


func foco_mundo() -> Vector3:
	return foco


func _nova_mensagem(texto: String, cor: Color, pos := Vector3.INF) -> void:
	for m in mensagens:
		if m["texto"] == texto:
			m["t"] = 5.5  # repetida: só renova
			return
	mensagens.append({"texto": texto, "cor": cor, "t": 5.5, "pos": pos})
	if mensagens.size() > 5:
		mensagens.pop_front()
	if pos != Vector3.INF:
		_pings.append({"pos": pos, "cor": cor, "t": 4.0})
		_ultimo_alerta = pos
		_t_alerta = partida.tempo


func mina_mudou() -> void:
	_grade_chave = ""


func avisar(texto: String, cor := Color("#ffcf6a")) -> void:
	_nova_mensagem(texto, cor)
	if jogador and jogador.humano:
		Som.ui("nao")


func entidade_morreu(e: Entidade) -> void:
	selecao.erase(e)


# --- Câmera ------------------------------------------------------------------------

func _atualizar_camera() -> void:
	var m := partida.mapa
	foco.x = clampf(foco.x, 2.0, m.largura - 2.0)
	foco.z = clampf(foco.z, 2.0, m.altura - 2.0)
	foco.y = lerpf(foco.y, Mapa.altura_em(foco), 0.15)
	var zmax := ZOOM_MAX_ESPECTADOR if jogador == null else ZOOM_MAX
	if not is_nan(_zoom_alvo):
		_zoom_alvo = clampf(_zoom_alvo, ZOOM_MIN, zmax)
		zoom = lerpf(zoom, _zoom_alvo, minf(1.0, get_process_delta_time() * 12.0))
		if absf(zoom - _zoom_alvo) < 0.02:
			zoom = _zoom_alvo
			_zoom_alvo = NAN
	zoom = clampf(zoom, ZOOM_MIN, zmax)
	# o ângulo acompanha o zoom: de perto, quase de lado; de longe, de cima
	var curva := inclinacao_do_zoom(zoom)
	_incl_extra = clampf(_incl_extra, 0.45 - curva, 1.45 - curva)
	inclinacao = curva + _incl_extra
	if not is_nan(_giro_alvo):
		giro = lerp_angle(giro, _giro_alvo, minf(1.0, get_process_delta_time() * 9.0))
		if absf(angle_difference(giro, _giro_alvo)) < 0.002:
			giro = _giro_alvo
			_giro_alvo = NAN
	var off := Vector3(sin(giro) * cos(inclinacao), sin(inclinacao), cos(giro) * cos(inclinacao)) * zoom
	var tremor := Vector3.ZERO
	if _trauma > 0.0:  # tremor de câmera (só visual)
		var k := _trauma * _trauma * zoom * 0.022
		var t := Time.get_ticks_msec() * 0.001
		tremor = Vector3(sin(t * 47.0) + sin(t * 31.0) * 0.5, sin(t * 53.0) * 0.6, cos(t * 41.0) + cos(t * 23.0) * 0.5) * k
	camera.global_position = foco + off + tremor
	camera.look_at(foco + tremor * 0.6, Vector3.UP)


var _trauma := 0.0


func tremer(pos: Vector3, forca: float) -> void:
	var d := Vector2(pos.x - foco.x, pos.z - foco.z).length()
	var perto := clampf(1.0 - d / (18.0 + zoom), 0.0, 1.0)
	_trauma = minf(1.0, _trauma + forca * perto)


## Gira a câmera em passos de 45° (animado), em torno do foco.
func girar_passo(sentido: int) -> void:
	var base := giro if is_nan(_giro_alvo) else _giro_alvo
	_giro_alvo = roundf(base / (PI * 0.25)) * PI * 0.25 + sentido * PI * 0.25
	Som.ui("mover")


func girar_norte() -> void:
	_giro_alvo = roundf(giro / TAU) * TAU
	_incl_extra = 0.0


## Inclinação padrão para um zoom: 0,62 rad colado no chão, 0,98 no zoom normal, 1,32 lá do alto.
static func inclinacao_do_zoom(z: float) -> float:
	if z <= 24.0:
		return lerpf(0.62, PITCH, clampf((z - ZOOM_MIN) / (24.0 - ZOOM_MIN), 0.0, 1.0))
	return lerpf(PITCH, 1.32, clampf((z - 24.0) / (ZOOM_MAX - 24.0), 0.0, 1.0))


## Zoom pela roda (suave); a inclinação segue o zoom.
func zoom_roda(sentido: int) -> void:
	var base := zoom if is_nan(_zoom_alvo) else _zoom_alvo
	_zoom_alvo = base + sentido * (1.0 + base * 0.1)


## Move o foco em coordenadas da tela (x: direita, y: para baixo), seguindo o giro.
func _pan(tela: Vector2) -> void:
	var direita := Vector3(cos(giro), 0, -sin(giro))
	var baixo := Vector3(sin(giro), 0, cos(giro))
	foco += direita * tela.x + baixo * tela.y


func chao(p: Vector2) -> Vector3:
	var o := camera.project_ray_origin(p)
	var d := camera.project_ray_normal(p)
	if absf(d.y) < 0.0001:
		return foco
	return partida.mapa.raio_no_chao(o, d)


func _na_vista(p: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(p) and not _r.get("lateral", Rect2()).has_point(p) \
		and not _r.get("tropas_area", Rect2()).has_point(p) \
		and not _r.get("tut_card", Rect2()).has_point(p)


# --- Ciclo -------------------------------------------------------------------------

func _process(delta: float) -> void:
	_trauma = maxf(0.0, _trauma - delta * 1.8)
	if Partida.desligar.has("area"):
		return
	if partida == null or partida.mapa == null:
		return
	_layout_hud()
	var pausado := get_tree().paused
	for m in mensagens:
		m["t"] -= delta
	mensagens = mensagens.filter(func(m: Dictionary) -> bool: return m["t"] > 0.0)
	for pg in _pings:
		pg["t"] -= delta
	_pings = _pings.filter(func(pg: Dictionary) -> bool: return pg["t"] > 0.0)
	if jogador:
		_t_hist -= delta
		if _t_hist <= 0.0:
			_t_hist = 1.0
			_hist_ouro.append([partida.tempo, jogador.ouro_coletado])
			while _hist_ouro.size() > 2 and partida.tempo - float(_hist_ouro[0][0]) > 60.0:
				_hist_ouro.pop_front()
	if not pausado:
		_entrada_continua(delta)
	_atualizar_camera()
	selecao = selecao.filter(func(e: Entidade) -> bool: return is_instance_valid(e) and (e.vivo or e is Ponte) \
		and not (e is Unidade and (e as Unidade).a_bordo != null))
	_atualizar_fantasma()
	_atualizar_mira()
	_atualizar_grade()
	_t_minimapa -= delta
	if _t_minimapa <= 0.0:
		_t_minimapa = 0.35
		_desenhar_minimapa()
	camada.queue_redraw()


func _entrada_continua(delta: float) -> void:
	var dev := jogador.dispositivo if jogador else -1
	var pan := Vector2.ZERO
	var vel_pan := zoom * 1.2
	if dev == -1:
		var mp := get_local_mouse_position()
		var dentro := Rect2(Vector2.ZERO, size).has_point(mp)
		if dentro and not cursor_fixo:
			cursor = mp
		# WASD ou setas: câmera (com Ctrl: girar e inclinar)
		var esq := Input.is_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)
		var dir := Input.is_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)
		var cima := Input.is_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W)
		var baixo := Input.is_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S)
		if Input.is_key_pressed(KEY_CTRL):
			if esq or dir: _giro_alvo = NAN
			if esq: giro -= 1.6 * delta
			if dir: giro += 1.6 * delta
			if cima: _incl_extra += 0.9 * delta
			if baixo: _incl_extra -= 0.9 * delta
		else:
			if esq: pan.x -= 1
			if dir: pan.x += 1
			if cima: pan.y -= 1
			if baixo: pan.y += 1
		if dentro and DisplayServer.window_is_focused() and not _arrastando_camera and not _girando:
			var borda := 6.0
			var gm := get_viewport().get_mouse_position()
			var tela := get_viewport_rect().size
			if mp.x < borda or gm.x < borda: pan.x -= 1
			if mp.x > size.x - borda or gm.x > tela.x - borda: pan.x += 1
			if mp.y < borda or gm.y < borda: pan.y -= 1
			if mp.y > size.y - borda or gm.y > tela.y - borda: pan.y += 1
	elif dev >= 0:
		var ls := Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y))
		if ls.length() > 0.18:
			var k := (ls.length() - 0.18) / 0.82
			cursor += ls.normalized() * k * k * 1100.0 * escala * delta
		cursor = cursor.clamp(Vector2(4, 4), size - Vector2(4, 4))
		var rs := Vector2(Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y))
		var lt_seg := Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) > 0.5
		if rs.length() > 0.2:
			if lt_seg:
				giro += rs.x * 2.0 * delta
				_incl_extra -= rs.y * 1.2 * delta
			else:
				pan += rs
		# cursor encostado na borda da vista empurra a câmera
		var vista := Rect2(Vector2.ZERO, Vector2(_r.get("lateral", Rect2(size, Vector2.ZERO)).position.x, size.y))
		if cursor.x < 10: pan.x -= 0.8
		if cursor.x > vista.size.x - 10 and cursor.x < vista.size.x + 2: pan.x += 0.8
		if cursor.y < 10: pan.y -= 0.8
		if cursor.y > size.y - 10: pan.y += 0.8
		_lt = Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) > 0.5
	_pan(pan * vel_pan * delta)


func _input(evento: InputEvent) -> void:
	if partida == null or partida.mapa == null:
		return
	var dev := jogador.dispositivo if jogador else -1
	# pausa: Esc no teclado, Start no controle
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_ESCAPE and dev == -1:
		if modo != "" or _caixa_ativa:
			_cancelar_modo()
		else:
			partida.alternar_pausa()
		get_viewport().set_input_as_handled()
		return
	if evento is InputEventJoypadButton and evento.device == dev and evento.pressed and evento.button_index == JOY_BUTTON_START:
		partida.alternar_pausa()
		get_viewport().set_input_as_handled()
		return
	if get_tree().paused or partida.terminou:
		return
	if dev == -1:
		if evento is InputEventMouseButton:
			var lp: Vector2 = evento.position - global_position
			if not Rect2(Vector2.ZERO, size).has_point(lp) and not (_caixa_ativa or _linha_ativa):
				return
			cursor = lp
			_mouse_botao(evento as InputEventMouseButton)
		elif evento is InputEventMouseMotion and _girando:
			var rel: Vector2 = evento.relative
			_giro_alvo = NAN
			giro -= rel.x * 0.006
			_incl_extra += rel.y * 0.004
		elif evento is InputEventMouseMotion and _arrastando_camera:
			var rel: Vector2 = evento.relative
			_pan(-rel * zoom * 0.0022)
		elif evento is InputEventKey and evento.pressed and not evento.echo:
			_tecla(evento as InputEventKey)
	elif dev >= 0:
		if evento is InputEventJoypadButton and evento.device == dev:
			_botao_controle(evento as InputEventJoypadButton)


# --- Mouse e teclado -------------------------------------------------------------------

func _mouse_botao(e: InputEventMouseButton) -> void:
	match e.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if e.pressed and _na_vista(cursor):
				if e.ctrl_pressed or e.alt_pressed:
					girar_passo(-1)
				else:
					zoom_roda(-1)
		MOUSE_BUTTON_WHEEL_DOWN:
			if e.pressed and _na_vista(cursor):
				if e.ctrl_pressed or e.alt_pressed:
					girar_passo(1)
				else:
					zoom_roda(1)
		MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT:
			# roda lateral (ou dois dedos de lado no touchpad): giro livre
			if e.pressed and _na_vista(cursor):
				_giro_alvo = NAN
				giro += (0.06 if e.button_index == MOUSE_BUTTON_WHEEL_RIGHT else -0.06) * maxf(e.factor, 1.0)
		MOUSE_BUTTON_MIDDLE:
			if e.pressed:
				# clicar a roda e arrastar gira; com Shift, arrasta o mapa
				_arrastando_camera = e.shift_pressed
				_girando = not _arrastando_camera
			else:
				_girando = false
				_arrastando_camera = false
		MOUSE_BUTTON_LEFT:
			if e.pressed:
				_primario_pressionado(cursor, e.shift_pressed, e.double_click)
			else:
				_primario_solto(cursor, e.shift_pressed)
		MOUSE_BUTTON_RIGHT:
			if e.pressed:
				if _r.get("lateral", Rect2()).has_point(cursor):
					var i := _item_em(cursor)
					if i >= 0:
						_cancelar_item(i)
				elif modo != "":
					_cancelar_modo()
				else:
					comando(cursor, false)


func _tecla(e: InputEventKey) -> void:
	var k := e.keycode
	if jogador == null:
		return
	if k >= KEY_1 and k <= KEY_9:
		var n := k - KEY_0
		if e.ctrl_pressed:
			grupos[n] = selecao.duplicate()
			avisar("Grupo %d salvo." % n, Color("#a8e0ff"))
		elif grupos.has(n):
			_selecionar((grupos[n] as Array).filter(func(x: Entidade) -> bool: return is_instance_valid(x) and x.vivo), e.shift_pressed)
			if partida.tempo - _t_ultimo_grupo.get(n, -10.0) < 0.4 and not selecao.is_empty():
				foco = selecao[0].global_position
			_t_ultimo_grupo[n] = partida.tempo
		return
	var idx := TECLAS_ITENS.find(k)
	if idx >= 0:
		_acionar_item(idx)
		return
	var ia := TECLAS_ACOES.find(k)
	if ia >= 0:
		_executar_acao(ia)
		return
	match k:
		KEY_TAB:
			aba = (aba + (3 if e.shift_pressed else 1)) % Dados.ABAS.size()
			item_sel = 0
		KEY_F1, KEY_F2, KEY_F3, KEY_F4:
			aba = k - KEY_F1
			item_sel = 0
		KEY_R:
			if _tem_unidades():
				modo = "atacar"
		KEY_F:
			partida.cmd(jogador, ["parar", partida.nids(_unidades_sel())])
		KEY_G:
			_esvaziar()
		KEY_DELETE:
			_demolir()
		KEY_SPACE:
			if _ultimo_alerta != Vector3.INF and partida.tempo - _t_alerta < 12.0:
				foco = Vector3(_ultimo_alerta.x, foco.y, _ultimo_alerta.z)
				_ultimo_alerta = Vector3.INF
			else:
				_centralizar_base()
		KEY_H:
			_centralizar_base()
		KEY_Q:
			_selecionar_exercito(false)
		KEY_E:
			_selecionar_coletores_parados()
		KEY_T:
			_mirar_poder()
		KEY_K:
			_trocar_formacao()
		KEY_HOME:
			girar_norte()
			zoom = 24.0
		KEY_PAGEUP:
			girar_passo(-1)
		KEY_PAGEDOWN:
			girar_passo(1)
		KEY_F3:
			_mostrar_fps = not _mostrar_fps


# --- Controle ---------------------------------------------------------------------------

func _botao_controle(e: InputEventJoypadButton) -> void:
	if jogador == null:
		return
	var b := e.button_index
	if b == JOY_BUTTON_A:
		if e.pressed:
			_a_segurado = true
			_primario_pressionado(cursor, false, partida.tempo - _t_ultimo_clique < 0.35 and cursor.distance_to(_pos_ultimo_clique) < 20.0)
		else:
			_a_segurado = false
			_primario_solto(cursor, false)
		return
	if not e.pressed:
		return
	if _lt and b in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT]:
		_executar_acao([JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT].find(b))
		return
	if _lt and b == JOY_BUTTON_DPAD_DOWN:
		_mirar_poder()
		return
	if _lt and b == JOY_BUTTON_BACK:
		_trocar_formacao()
		return
	match b:
		JOY_BUTTON_X:
			if modo == "construir":
				_cancelar_modo()
			comando(cursor, _lt)
		JOY_BUTTON_Y:
			if _lt:
				_cancelar_item(item_sel)
			else:
				_acionar_item(item_sel)
		JOY_BUTTON_B:
			if modo != "" or _caixa_ativa or _linha_ativa:
				_cancelar_modo()
			else:
				_selecionar([], false)
		JOY_BUTTON_LEFT_SHOULDER:
			aba = (aba + Dados.ABAS.size() - 1) % Dados.ABAS.size()
			item_sel = 0
		JOY_BUTTON_RIGHT_SHOULDER:
			aba = (aba + 1) % Dados.ABAS.size()
			item_sel = 0
		JOY_BUTTON_DPAD_UP:
			item_sel = maxi(0, item_sel - 2)
		JOY_BUTTON_DPAD_DOWN:
			item_sel = mini(_itens().size() - 1, item_sel + 2)
		JOY_BUTTON_DPAD_LEFT:
			item_sel = maxi(0, item_sel - 1)
		JOY_BUTTON_DPAD_RIGHT:
			item_sel = mini(_itens().size() - 1, item_sel + 1)
		JOY_BUTTON_BACK:
			if not _esvaziar():
				partida.cmd(jogador, ["parar", partida.nids(_unidades_sel())])
		JOY_BUTTON_LEFT_STICK:
			_centralizar_base()
		JOY_BUTTON_RIGHT_STICK:
			# alterna entre perto, médio e longe; com LT volta a câmera ao padrão
			if _lt:
				giro = 0.0
				_incl_extra = 0.0
			else:
				zoom = 24.0 if zoom < 20.0 else (48.0 if zoom < 40.0 else 14.0)
		_:
			pass
	# RT como botão (alguns controles mandam o gatilho como botão)
	if b == JOY_BUTTON_RIGHT_SHOULDER + 100:
		_selecionar_exercito(false)


func _unhandled_input(evento: InputEvent) -> void:
	# RT analógico: seleciona todo o exército quando passa do meio
	if jogador == null or jogador.dispositivo < 0:
		return
	if evento is InputEventJoypadMotion and evento.device == jogador.dispositivo and evento.axis == JOY_AXIS_TRIGGER_RIGHT:
		if evento.axis_value > 0.6 and not _rt_ativo:
			_rt_ativo = true
			_selecionar_exercito(false)
		elif evento.axis_value < 0.3:
			_rt_ativo = false


var _rt_ativo := false


# --- Ações primárias ---------------------------------------------------------------------

func _primario_pressionado(p: Vector2, shift: bool, duplo: bool) -> void:
	if jogador == null:
		return
	_t_ultimo_clique = partida.tempo
	_pos_ultimo_clique = p
	var acoes: Array = _r.get("acoes", [])
	for i in acoes.size():
		if (acoes[i] as Rect2).has_point(p):
			_executar_acao(i)
			return
	if _r.get("poder", Rect2()).has_point(p):
		_mirar_poder()
		return
	if _r.get("ociosos", Rect2()).has_point(p):
		_selecionar_coletores_parados()
		return
	if partida.tutorial != null and not partida.terminou:
		if _r.get("tut_ir", Rect2()).has_point(p):
			partida.tutorial.ir_ao_alvo()
			return
		if _r.get("tut_pular", Rect2()).has_point(p):
			partida.tutorial.pular_passo()
			return
		if _r.get("tut_card", Rect2()).has_point(p):
			return
	if _r.get("tropas_area", Rect2()).has_point(p):
		_clique_tropas(p, shift, duplo)
		return
	for k in _r.get("grupos", {}):
		if (_r["grupos"][k] as Rect2).has_point(p):
			_selecionar((grupos[k] as Array).filter(func(x) -> bool: return is_instance_valid(x) and x.vivo), shift)
			if duplo and not selecao.is_empty():
				foco = selecao[0].global_position
			return
	if modo == "mirar":
		if _na_vista(p) or _r.get("minimapa", Rect2()).has_point(p):
			var alvo_m := _minimapa_para_mundo(p) if _r.get("minimapa", Rect2()).has_point(p) else chao(p)
			_soltar_mira(alvo_m)
		return
	if _r.get("giro_esq", Rect2()).has_point(p):
		girar_passo(-1)
		return
	if _r.get("giro_dir", Rect2()).has_point(p):
		girar_passo(1)
		return
	if _r.get("bussola", Rect2()).has_point(p):
		girar_norte()
		return
	if _r.get("minimapa", Rect2()).has_point(p):
		_minimapa_ir(p)
		return
	if _r.get("lateral", Rect2()).has_point(p):
		_clique_lateral(p)
		return
	match modo:
		"construir":
			var c := _celula_construcao(chao(p))
			if Dados.ESTRUTURAS[tipo_construcao].get("arrastar", false):
				_linha_ativa = true
				_linha_ini = c
			else:
				var erro := partida.cmd(jogador, ["construir", tipo_construcao, c])
				if erro != "":
					avisar(erro)
				else:
					_grade_chave = ""  # a grade se refaz com o prédio novo
					if partida.tutorial != null:
						_cancelar_modo()
			return
		"atacar":
			comando(p, true)
			modo = ""
			return
	if duplo:
		var e := entidade_em(p)
		if e != null and e.jogador == jogador and e is Unidade:
			var mesmos: Array = []
			for u: Unidade in jogador.unidades:
				if u.vivo and u.a_bordo == null and u.tipo == e.tipo and _na_tela(u.global_position):
					mesmos.append(u)
			_selecionar(mesmos, shift)
			return
	_caixa_ativa = true
	_caixa_ini = p


func _primario_solto(p: Vector2, shift: bool) -> void:
	if _linha_ativa:
		_linha_ativa = false
		var fim := _celula_construcao(chao(p))
		var erro_l := partida.cmd(jogador, ["linha", tipo_construcao, _linha_ini, fim])
		if erro_l != "":
			avisar(erro_l)
		_limpar_linha()
		_grade_chave = ""
		if partida.tutorial != null and ((tipo_construcao == "palicada" and partida.tutorial._muralhas_nos_lotes() >= 6) \
				or (tipo_construcao == "estacas" and partida.tutorial._estacas_nos_lotes() >= 3) \
				or (tipo_construcao == "cano" and partida.tutorial._canos_nos_lotes(false) >= 3)):
			_cancelar_modo()
		return
	if not _caixa_ativa:
		return
	_caixa_ativa = false
	if _caixa_ini.distance_to(p) < 8.0:
		var e := entidade_em(p)
		if e != null and e.jogador == jogador:
			if shift and e in selecao:
				selecao.erase(e)
				e.definir_selecao(false)
			else:
				_selecionar([e], shift)
		elif not shift:
			_selecionar([] if e == null else [e], false)
		return
	var r := Rect2(_caixa_ini, p - _caixa_ini).abs()
	var lista: Array = []
	for u: Unidade in jogador.unidades:
		if u.vivo and u.a_bordo == null and r.has_point(camera.unproject_position(u.centro())) and not camera.is_position_behind(u.global_position):
			lista.append(u)
	if lista.is_empty():
		for e: Estrutura in jogador.estruturas:
			if e.vivo and r.has_point(camera.unproject_position(e.global_position)):
				lista.append(e)
	_selecionar(lista, shift)


func _selecionar(lista: Array, adicionar: bool) -> void:
	if not adicionar:
		for e in selecao:
			if is_instance_valid(e):
				e.definir_selecao(false)
		selecao.clear()
	for e in lista:
		if is_instance_valid(e) and e.vivo and not e in selecao and (e as Entidade).jogador == jogador:
			selecao.append(e)
			e.definir_selecao(true)
		elif is_instance_valid(e) and not adicionar and (e as Entidade).jogador != jogador:
			selecao = [e]  # inimigo/mina: só para ver as informações
	if not selecao.is_empty() and selecao[0] is Unidade and jogador.humano:
		Som.ui("mover")


func _unidades_sel() -> Array:
	return selecao.filter(func(e) -> bool: return e is Unidade and e.jogador == jogador and e.vivo)


func _tem_unidades() -> bool:
	return not _unidades_sel().is_empty()


func _na_tela(p: Vector3) -> bool:
	if camera.is_position_behind(p):
		return false
	var s := camera.unproject_position(p)
	return Rect2(Vector2.ZERO, size).has_point(s)


## Entidade sob o cursor (unidades primeiro, depois estruturas e minas).
func entidade_em(p: Vector2) -> Entidade:
	var g := chao(p)
	var melhor: Entidade = null
	var melhor_d := 26.0 * escala
	for e: Entidade in partida._entidades_em(g, 3.0):
		if not e.vivo or e.eh_estrutura or not _ve(e):
			continue
		var s := camera.unproject_position(e.centro())
		var d := s.distance_to(p)
		if d < melhor_d:
			melhor_d = d
			melhor = e
	if melhor != null:
		return melhor
	if partida.eventos and partida.eventos.mercador:
		var mc := partida.eventos.mercador
		if camera.unproject_position(mc.centro()).distance_to(p) < 34.0 * escala:
			return mc
	var c := Mapa.celula_de(g)
	var pt := partida.ponte_em(c)
	if pt != null:
		return pt
	var o = partida.mapa.ocupante.get(c)
	if o != null and is_instance_valid(o) and (o as Entidade).vivo and _ve(o):
		return o
	# torres altas: tenta um pouco acima do chão
	var g2 := g + Vector3(0, 0, -1.0)
	o = partida.mapa.ocupante.get(Mapa.celula_de(g2))
	if o != null and is_instance_valid(o) and (o as Entidade).eh_estrutura and (o as Entidade).vivo and o is Estrutura:
		return o
	return null


# --- Ordens ----------------------------------------------------------------------------------

func comando(p: Vector2, atacar_mover: bool) -> void:
	if jogador == null:
		return
	if _r.get("minimapa", Rect2()).has_point(p):
		var w := _minimapa_para_mundo(p)
		_ordem_no_chao(w, atacar_mover)
		return
	if not _na_vista(p):
		return
	var g := chao(p)
	var alvo := entidade_em(p)
	if alvo is Ponte and (not atacar_mover or (alvo as Ponte).destruida):
		alvo = null  # botão direito na ponte = andar; atacar a ponte só com R (ataque)
	var unidades := _unidades_sel()
	var barcos := unidades.filter(func(u: Unidade) -> bool: return u.barco)
	if not barcos.is_empty():
		unidades = unidades.filter(func(u: Unidade) -> bool: return not u.barco)
		var cel := Mapa.celula_de(g)
		if partida.mapa.navegavel(cel) or partida.mapa.congelado:
			for i in barcos.size():
				var off := Vector3((i % 3) - 1, 0, (i / 3) - 1) * 1.6 if barcos.size() > 1 else Vector3.ZERO
				partida.cmd(jogador, ["ir", [(barcos[i] as Unidade).nid], g + off, false])
			Efeitos.marcador(partida, g, Color("#8fe3ff"), Partida.camada_privada(jogador.idx))
		else:
			var com_carga := barcos.filter(func(b: Unidade) -> bool: return not b.carga_barco.is_empty())
			if not com_carga.is_empty():
				partida.cmd(jogador, ["desembarcar", partida.nids(com_carga), g, false, atacar_mover or true])
				Efeitos.marcador(partida, g, Color("#ffb86a"), Partida.camada_privada(jogador.idx))
				avisar("Barco indo desembarcar na margem.", Color("#a8e0ff"))
			else:
				var c2 := partida.mapa.margem_para_barco(cel, 10)
				if c2.x >= 0:
					for b: Unidade in barcos:
						partida.cmd(jogador, ["ir", [b.nid], Mapa.centro_celula(c2), false])
		Som.ui("mover")
		if unidades.is_empty():
			return
	if alvo is Unidade and alvo.jogador == jogador and (alvo as Unidade).barco and not unidades.is_empty():
		var b2 := alvo as Unidade
		var erro_b := partida.cmd(jogador, ["embarcar", partida.nids(unidades), b2.nid])
		if erro_b != "":
			avisar(erro_b)
		else:
			Efeitos.marcador(partida, b2.global_position, Color("#8fe3ff"), Partida.camada_privada(jogador.idx))
			Som.ui("ok")
		return
	var produtores := selecao.filter(func(e) -> bool: return e is Estrutura and e.jogador == jogador and e.produz())
	if unidades.is_empty():
		if not produtores.is_empty():
			partida.cmd(jogador, ["encontro", partida.nids(produtores), g])
		if not produtores.is_empty():
			Efeitos.marcador(partida, g, jogador.cor, Partida.camada_privada(jogador.idx))
		return
	if alvo != null and alvo.inimigo_de(jogador.time):
		partida.cmd(jogador, ["atacar", partida.nids(unidades), alvo.nid])
		Efeitos.marcador(partida, alvo.global_position, Color("#ff4a3a"), Partida.camada_privada(jogador.idx))
		Som.ui("ok")
		return
	if alvo is Mina:
		partida.cmd(jogador, ["coletar", partida.nids(unidades), alvo.nid, g])
		Efeitos.marcador(partida, alvo.global_position, Color("#ffcf3a"), Partida.camada_privada(jogador.idx))
		return
	if alvo is Estrutura and alvo.jogador == jogador and (alvo as Estrutura).capacidade_guarnicao() > 0:
		var est := alvo as Estrutura
		partida.cmd(jogador, ["guarnecer", partida.nids(unidades), est.nid, g, atacar_mover])
		Efeitos.marcador(partida, est.global_position, Color("#8fe3ff"), Partida.camada_privada(jogador.idx))
		return
	# botão direito numa árvore: derrubar (abre caminho na floresta)
	var cel_g := Mapa.celula_de(g)
	if alvo == null and not atacar_mover and partida.mapa.tipo_terreno(cel_g) == Mapa.Terreno.ARVORE:
		var lenhadores := unidades.filter(func(u: Unidade) -> bool: return not u.voa and not u.barco)
		if not lenhadores.is_empty():
			partida.cmd(jogador, ["derrubar", partida.nids(lenhadores), cel_g])
			Efeitos.marcador(partida, Mapa.centro_celula(cel_g), Color("#8adf6a"), Partida.camada_privada(jogador.idx))
			Som.ui("ok")
			return
	_ordem_no_chao(g, atacar_mover)


func _ordem_no_chao(g: Vector3, atacar_mover: bool) -> void:
	var unidades := _unidades_sel()
	if unidades.is_empty():
		return
	_formacao(unidades, g, atacar_mover)
	Efeitos.marcador(partida, g, Color("#ff6a4a") if atacar_mover else jogador.cor, Partida.camada_privada(jogador.idx))
	Som.ui("mover")


func _formacao(unidades: Array, g: Vector3, atacar_mover: bool) -> void:
	partida.cmd(jogador, ["mover", partida.nids(unidades), g, atacar_mover])


func _esvaziar() -> bool:
	var barcos := _unidades_sel().filter(func(u: Unidade) -> bool: return u.barco and not u.carga_barco.is_empty())
	if not barcos.is_empty():
		var r := partida.cmd(jogador, ["desembarcar", partida.nids(barcos), Vector3.ZERO, true, false])
		if r != "":
			avisar(r)
		return true
	var ests: Array = selecao.filter(func(e) -> bool: return e is Estrutura and e.jogador == jogador and not (e as Estrutura).guarnicao.is_empty())
	var us: Array = _unidades_sel().filter(func(u) -> bool: return (u as Unidade).guarnicao != null)
	if ests.is_empty() and us.is_empty():
		return false
	partida.cmd(jogador, ["esvaziar", partida.nids(ests), partida.nids(us)])
	return true


func _demolir() -> void:
	var ests: Array = selecao.filter(func(e) -> bool: return e is Estrutura and e.jogador == jogador and e.vivo)
	if not ests.is_empty():
		var erro := partida.cmd(jogador, ["demolir", partida.nids(ests)])
		if erro != "":
			avisar(erro)
		else:
			Som.ui("ok")
			_grade_chave = ""


func _centralizar_base() -> void:
	if jogador and jogador.fortaleza():
		foco = jogador.fortaleza().global_position + Vector3(0, 0, -1)


func _selecionar_exercito(so_tela: bool) -> void:
	var lista: Array = []
	for u: Unidade in jogador.unidades:
		if u.vivo and not u.eh_coletor() and u.guarnicao == null and u.a_bordo == null and not u.barco and (not so_tela or _na_tela(u.global_position)):
			lista.append(u)
	_selecionar(lista, false)
	if not lista.is_empty():
		avisar("%d soldados selecionados." % lista.size(), Color("#a8e0ff"))


func _selecionar_coletores_parados() -> void:
	var lista: Array = []
	for u: Unidade in jogador.unidades:
		if u.vivo and u.eh_coletor() and u.ordem != Unidade.Ordem.COLETAR:
			lista.append(u)
	_selecionar(lista, false)
	if lista.is_empty():
		avisar("Nenhum coletor parado.", Color("#a8e0ff"))
	else:
		foco = lista[0].global_position


# --- Ações da seleção (U · I · O) ---------------------------------------------------------------

## Botões da seleção atual: [{nome, custo, desc, cb}].
func _acoes() -> Array:
	var res: Array = []
	if jogador == null or selecao.is_empty():
		return res
	var e: Entidade = selecao[0]
	var heroi: Unidade = null
	for x in selecao:
		if x is Unidade and (x as Unidade).heroi and x.jogador == jogador:
			heroi = x
	if heroi:
		var habs: Array = heroi.info.get("habilidades", [])
		for i in habs.size():
			var h: Dictionary = Dados.HABILIDADES[habs[i]]
			var k := i
			var rec: float = heroi.recargas_hab[i]
			res.append({"nome": h["nome"] + ("  (%ds)" % ceili(rec) if rec > 0.0 else ""), "custo": 0,
				"desc": "%s\nNível %d do herói: força x%.2f. Recarga %ds." % [h["desc"], heroi.nivel(), heroi.poder_hab(), int(h["recarga"])],
				"recarga": rec, "cb": func() -> void: _usar_habilidade(heroi, k)})
		return res
	if e is Ponte:
		var pt := e as Ponte
		if pt.pode_reconstruir():
			res.append({"nome": "Reconstruir ponte", "custo": Ponte.CUSTO_RECONSTRUIR,
				"desc": "Refaz a ponte em %ds. Qualquer lado pode usar a ponte depois." % int(Ponte.TEMPO_RECONSTRUIR),
				"cb": func() -> void:
					var r := partida.cmd(jogador, ["reconstruir", pt.nid])
					if r != "":
						avisar(r)
					else:
						Som.ui("ok")})
		return res
	if e is Mercador:
		var mc := e as Mercador
		for item: String in Mercador.ORDEM:
			var inf: Dictionary = Mercador.ITENS[item]
			var k := item
			var motivo := mc.motivo_nao_comprar(jogador, item)
			res.append({"nome": inf["nome"], "custo": int(inf["custo"]),
				"desc": inf["desc"] + ("\n" + motivo if motivo != "" and motivo != "Ouro insuficiente" else ""),
				"cb": func() -> void: _cmd_todos(["comprar", k])})
		return res
	if e is Unidade and e.jogador == jogador and (e as Unidade).barco:
		var bs := _unidades_sel().filter(func(u: Unidade) -> bool: return u.barco)
		res.append({"nome": "Desembarcar aqui", "custo": 0,
			"desc": "Põe as tropas na margem ao lado (G). Clique direito na margem: o barco vai até lá e desembarca.",
			"cb": func() -> void:
				var r := partida.cmd(jogador, ["desembarcar", partida.nids(bs), Vector3.ZERO, true, false])
				if r != "":
					avisar(r)})
		return res
	if e is Unidade and e.jogador == jogador:
		var f := (e as Unidade).formacao
		var prox := (f + 1) % 4
		res.append({"nome": "Formação: " + NOMES_FORMACAO[f], "custo": 0,
			"desc": DESC_FORMACAO[f] + "\nClique (ou K) para trocar para " + NOMES_FORMACAO[prox] + ".",
			"cb": func() -> void: _trocar_formacao()})
		return res
	if e is Estrutura and e.jogador == jogador:
		var est := e as Estrutura
		var mesmos: Array = selecao.filter(func(x) -> bool: return x is Estrutura and x.tipo == est.tipo and x.jogador == jogador and x.vivo)
		var n := mesmos.size()
		var vezes := " (x%d)" % n if n > 1 else ""
		var para: String = est.info.get("evolui", "")
		if para != "":
			res.append({"nome": "Evoluir: " + Dados.nome(para, jogador.faccao) + vezes, "custo": Dados.custo_evolucao(est.tipo) * n,
				"desc": Dados.info(para).get("desc", ""), "cb": func() -> void: _evoluir(mesmos)})
		if est.info.get("caldeirao", false) and not est.caldeirao:
			res.append({"nome": "Caldeirão de Óleo" + vezes, "custo": Dados.CALDEIRAO["custo"] * n,
				"desc": "Despeja óleo fervente em quem bate no muro: fogo e lentidão.",
				"cb": func() -> void: _cmd_todos(["caldeirao", partida.nids(mesmos)])})
		if est.pode_ramo():
			for i in 2:
				var r: Dictionary = Dados.RAMOS[est.tipo][i]
				var k := i
				res.append({"nome": r["nome"] + vezes, "custo": Dados.custo_ramo(est.tipo) * n, "desc": "Nível 2 (escolha um): " + r["desc"],
					"cb": func() -> void: _cmd_todos(["ramo", partida.nids(mesmos), k])})
		if est.info.get("sobre_agua", false) and est.construida:
			res.append({"nome": "Levantar ponte" if est.abaixada else "Abaixar ponte", "custo": 0,
				"desc": "Abaixada, todos passam (inimigos também). Levantada, ninguém passa.",
				"cb": func() -> void: _cmd_todos(["ponte_lev", partida.nids(mesmos)])})
		res = res.slice(0, 3)
		# demolir: qualquer prédio, cano, torre ou muro selecionado
		var todos: Array = selecao.filter(func(x) -> bool: return x is Estrutura and x.jogador == jogador and x.vivo)
		var volta := 0
		for x: Estrutura in todos:
			volta += Partida.reembolso_demolir(x)
		var qtd := " (x%d)" % todos.size() if todos.size() > 1 else ""
		res.append({"nome": "Demolir" + qtd, "custo": 0, "tecla": "Del", "perigo": true,
			"desc": "Derruba e devolve %d de ouro (%d%% do custo; obra não terminada devolve 90%%).%s" % [volta, int(Dados.REEMBOLSO_DEMOLIR * 100),
				"\nA bomba de elixir é desmontada sem explodir." if est.info.has("explode") else ""],
			"cb": func() -> void: _demolir()})
		return res
	return res.slice(0, 3)


func _usar_habilidade(u: Unidade, i: int) -> void:
	var h: Dictionary = Dados.HABILIDADES[u.info["habilidades"][i]]
	if u.recargas_hab[i] > 0.0:
		avisar("Recarregando (%ds)" % ceili(u.recargas_hab[i]))
		return
	if h.get("alvo", "") == "ponto":
		_cancelar_modo()
		modo = "mirar"
		var ef: Dictionary = h["efeito"]
		_mira = {"tipo": "hab", "i": i, "u": u, "raio": float(ef.get("raio", 1.2)), "alcance": float(h.get("alcance", 8.0))}
		avisar("%s: clique no alvo (botão direito cancela)" % h["nome"], Color("#a8e0ff"))
	else:
		var r := partida.cmd(jogador, ["hab", u.nid, i, u.global_position])
		if r != "":
			avisar(r)
		else:
			Som.ui("ok")


func _mirar_poder() -> void:
	var pw: Dictionary = Dados.PODERES.get(jogador.faccao, {})
	if pw.is_empty():
		return
	if jogador.t_poder > 0.0:
		avisar("%s: falta %ds" % [pw["nome"], ceili(jogador.t_poder)])
		return
	_cancelar_modo()
	modo = "mirar"
	var ef: Dictionary = pw["efeito"]
	_mira = {"tipo": "poder", "raio": float(ef.get("raio", 2.5))}
	avisar("%s: clique no alvo (botão direito cancela)" % pw["nome"], Color("#ffd870"))


func _soltar_mira(alvo: Vector3) -> void:
	var r := ""
	if _mira.get("tipo", "") == "hab":
		r = partida.cmd(jogador, ["hab", (_mira["u"] as Unidade).nid, _mira["i"], alvo])
	elif _mira.get("tipo", "") == "poder":
		r = partida.cmd(jogador, ["poder", alvo])
	if r != "":
		avisar(r)
	else:
		Som.ui("ok")
	_cancelar_modo()


func _atualizar_mira() -> void:
	if modo != "mirar" or _mira.is_empty():
		if _anel_mira:
			_anel_mira.visible = false
		return
	if _mira.get("tipo", "") == "hab" and not (is_instance_valid(_mira["u"]) and (_mira["u"] as Unidade).vivo):
		_cancelar_modo()
		return
	if _anel_mira == null:
		_anel_mira = Efeitos.criar_anel(2.0, Color("#ffd870"), 0.6, Partida.camada_privada(jogador.idx) if jogador else 1)
		partida.mundo.add_child(_anel_mira)
	var g := chao(cursor)
	if _mira.get("tipo", "") == "hab":
		var u: Unidade = _mira["u"]
		var d := Vector2(g.x - u.global_position.x, g.z - u.global_position.z)
		if d.length() > _mira["alcance"]:
			g = u.global_position + Vector3(d.x, 0, d.y).normalized() * float(_mira["alcance"])
	_anel_mira.visible = true
	_anel_mira.global_position = Vector3(g.x, Mapa.altura_em(g) + 0.1, g.z)
	var r: float = _mira["raio"]
	_anel_mira.scale = Vector3(r, 1, r)


func _trocar_formacao() -> void:
	var us := _unidades_sel().filter(func(u: Unidade) -> bool: return not u.eh_coletor())
	if us.is_empty():
		return
	var f := ((us[0] as Unidade).formacao + 1) % 4
	partida.cmd(jogador, ["formacao", partida.nids(us), f])
	avisar("Formação: %s — %s" % [NOMES_FORMACAO[f], DESC_FORMACAO[f]], Color("#a8e0ff"))


func _executar_acao(i: int) -> void:
	var acoes := _acoes()
	if i < 0 or i >= acoes.size():
		return
	(acoes[i]["cb"] as Callable).call()


func _cmd_todos(c: Array) -> void:
	var erro := partida.cmd(jogador, c)
	if erro != "":
		avisar(erro)
	else:
		Som.ui("ok")


## Roda o comando em cada estrutura; avisa o primeiro erro.
func _em_todos(lista: Array, f: Callable) -> void:
	var erro := ""
	var feitos := 0
	for x in lista:
		if is_instance_valid(x) and x.vivo:
			var r: String = f.call(x)
			if r == "":
				feitos += 1
			elif erro == "":
				erro = r
	if feitos > 0:
		Som.ui("ok")
	elif erro != "":
		avisar(erro)


func _evoluir(lista: Array) -> void:
	var celulas: Array = []
	for x in lista:
		if is_instance_valid(x) and x.vivo:
			celulas.append((x as Estrutura).celula)
	var erro := partida.cmd(jogador, ["evoluir", partida.nids(lista)])
	if erro != "":
		avisar(erro)
		return
	Som.ui("ok")
	if partida.rede:
		return  # roda daqui a pouco, no passo combinado
	var nova: Array = []
	for c: Vector2i in celulas:
		var o = partida.mapa.ocupante.get(c)
		if o != null and is_instance_valid(o) and o is Estrutura and (o as Estrutura).jogador == jogador:
			nova.append(o)
	_selecionar(nova, false)


# --- Construção --------------------------------------------------------------------------------

func _itens() -> Array:
	return Dados.itens_aba(aba, jogador.faccao) if jogador else []


func _acionar_item(i: int) -> void:
	var itens := _itens()
	if i < 0 or i >= itens.size():
		return
	item_sel = i
	var t: String = itens[i]
	if Dados.eh_unidade(t):
		var erro := partida.cmd(jogador, ["treinar", t])
		if erro != "":
			avisar(erro)
		else:
			Som.ui("ok")
	else:
		if not jogador.requisito_ok(t):
			avisar("Requer %s" % Dados.nome(Dados.requisito(t), jogador.faccao))
			return
		if not jogador.pode_pagar(Dados.ESTRUTURAS[t]["custo"]):
			avisar("Ouro insuficiente")
			return
		_iniciar_construcao(t)


func _cancelar_item(i: int) -> void:
	var itens := _itens()
	if i < 0 or i >= itens.size():
		return
	if Dados.eh_unidade(itens[i]) and partida.na_fila(jogador, itens[i]) > 0:
		partida.cmd(jogador, ["cancelar", itens[i]])
		Som.ui("fechar")


func _iniciar_construcao(t: String) -> void:
	_cancelar_modo()
	modo = "construir"
	tipo_construcao = t
	_fantasma = Node3D.new()
	var inf: Dictionary = Dados.ESTRUTURAS[t]
	if inf["categoria"] == "barreira":
		var m := ModelosRTS.barreira(t, jogador.faccao, jogador.cor)
		_fantasma.add_child(_mi_fantasma(m["poste"]))
	else:
		var m := ModelosRTS.estrutura(t, jogador.faccao, jogador.cor)
		var tam: Vector2i = inf["tam"]
		var base := _mi_fantasma(m["base"])
		base.position = Vector3(-tam.x * 0.5, 0, -tam.y * 0.5)
		_fantasma.add_child(base)
		if m["topo"] != null:
			var tp := _mi_fantasma(m["topo"])
			tp.position.y = m["altura_topo"]
			_fantasma.add_child(tp)
		# raio de alcance das torres
		var alc: float = inf.get("alcance_ataque", inf.get("alcance", 0.0))
		if alc > 0.0:
			_fantasma.add_child(Efeitos.criar_anel(alc * 2.0 + tam.x, Color(1, 1, 1), 0.35, 1))
	partida.mundo.add_child(_fantasma)
	_definir_camada(_fantasma)


func _mi_fantasma(m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = _mat_ok
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _definir_camada(n: Node) -> void:
	for f in n.find_children("*", "VisualInstance3D", true, false):
		(f as VisualInstance3D).layers = 1 << (Partida.camada_privada(jogador.idx) - 1)


func _cancelar_modo() -> void:
	modo = ""
	_mira = {}
	if _anel_mira:
		_anel_mira.visible = false
	_caixa_ativa = false
	_linha_ativa = false
	if _fantasma:
		_fantasma.queue_free()
		_fantasma = null
	_limpar_linha()


func _limpar_linha() -> void:
	for f in _fantasmas_linha:
		f.queue_free()
	_fantasmas_linha.clear()


func _celula_construcao(g: Vector3) -> Vector2i:
	var tam: Vector2i = Dados.ESTRUTURAS[tipo_construcao]["tam"]
	var c := Vector2i(roundi(g.x - tam.x * 0.5), roundi(g.z - tam.y * 0.5))
	if partida.tutorial != null and not _linha_ativa:
		c = partida.tutorial.ajustar_celula_construcao(tipo_construcao, g, c)
	return c


func _atualizar_fantasma() -> void:
	if modo != "construir" or _fantasma == null:
		return
	var c := _celula_construcao(chao(cursor))
	var tam: Vector2i = Dados.ESTRUTURAS[tipo_construcao]["tam"]
	_fantasma.global_position = Vector3(c.x + tam.x * 0.5, (Mapa.topo_celula(c) if Dados.ESTRUTURAS.get(tipo_construcao, {}).get("cano", false) else Mapa.altura_celula(c)) + 0.02, c.y + tam.y * 0.5)
	_fantasma.visible = _na_vista(cursor)
	var ok := partida.motivo_nao_construir(jogador, tipo_construcao, c) == ""
	for f in _fantasma.get_children():
		if f is MeshInstance3D and f.mesh is ArrayMesh:
			(f as MeshInstance3D).material_override = _mat_ok if ok else _mat_ruim
	if _linha_ativa:
		var cel := Partida.linha_celulas(_linha_ini, c)
		var m := ModelosRTS.barreira(tipo_construcao, jogador.faccao, jogador.cor)
		while _fantasmas_linha.size() < cel.size():
			var mi := _mi_fantasma(m["poste"])
			partida.mundo.add_child(mi)
			mi.layers = 1 << (Partida.camada_privada(jogador.idx) - 1)
			_fantasmas_linha.append(mi)
		var custo: int = Dados.ESTRUTURAS[tipo_construcao]["custo"]
		var ouro := jogador.ouro
		for i in _fantasmas_linha.size():
			var mi := _fantasmas_linha[i]
			mi.visible = i < cel.size()
			if i < cel.size():
				mi.global_position = Mapa.centro_celula(cel[i])
				var valido := partida.motivo_nao_construir(jogador, tipo_construcao, cel[i]) == "" and ouro >= custo
				if valido:
					ouro -= custo
				mi.material_override = _mat_ok if valido else _mat_ruim


# --- Minimapa -----------------------------------------------------------------------------------

func _desenhar_minimapa() -> void:
	if _minimapa_base == null:
		return
	var img := _minimapa_base.duplicate() as Image
	for m: Mina in partida.minas:
		var cor := Color("#ffd23f") if m.ouro > 0 else Color("#6a6050")
		img.fill_rect(Rect2i(m.celula, Mina.TAM), cor)
	for e: Estrutura in partida.estruturas:
		if e.vivo and e.jogador and _ve(e):
			img.fill_rect(Rect2i(e.celula, e.tam), e.jogador.cor.lightened(0.15) if e.info["categoria"] != "barreira" else e.jogador.cor.darkened(0.3))
	for u: Unidade in partida.unidades:
		if u.vivo and u.jogador and _ve(u):
			var c := Mapa.celula_de(u.global_position)
			img.fill_rect(Rect2i(c, Vector2i(2, 2)).intersection(Rect2i(Vector2i.ZERO, img.get_size())), u.jogador.cor.lightened(0.35))
	_minimapa_tex.update(img)


func _minimapa_para_mundo(p: Vector2) -> Vector3:
	var r: Rect2 = _r["minimapa"]
	var k := (p - r.position) / r.size
	return Vector3(k.x * partida.mapa.largura, 0, k.y * partida.mapa.altura)


func _minimapa_ir(p: Vector2) -> void:
	var w := _minimapa_para_mundo(p)
	foco = Vector3(w.x, foco.y, w.z)


# --- Grade de construção ----------------------------------------------------------------------

## Pinta as células em volta do cursor: verde onde dá para construir, vermelho
## onde está ocupado (só dentro do alcance da base; some suave nas bordas).
func _atualizar_grade() -> void:
	if partida.tutorial != null or modo != "construir" or not _na_vista(cursor):
		if _grade:
			_grade.visible = false
		return
	var mapa := partida.mapa
	var c := Mapa.celula_de(chao(cursor))
	var chave := "%s|%d|%d|%d|%d" % [tipo_construcao, c.x, c.y, partida.estruturas.size(), int(partida.tempo * 2.0)]
	if _grade:
		_grade.visible = true
	if chave == _grade_chave:
		return
	_grade_chave = chave
	if _grade == null:
		_grade = MeshInstance3D.new()
		_grade.mesh = ImmediateMesh.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_grade.material_override = mat
		_grade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		partida.mundo.add_child(_grade)
		_grade.layers = 1 << (Partida.camada_privada(jogador.idx) - 1)
	var im := _grade.mesh as ImmediateMesh
	im.clear_surfaces()
	var plano: bool = Dados.ESTRUTURAS[tipo_construcao]["categoria"] != "barreira"
	var raio := 15
	var tem := false
	for x in range(c.x - raio, c.x + raio + 1):
		for z in range(c.y - raio, c.y + raio + 1):
			var q := Vector2i(x, z)
			if not mapa.dentro(q):
				continue
			var d := Vector2(q - c).length()
			if d > raio:
				continue
			var t := mapa.tipo_terreno(q)
			var sobre_agua: bool = Dados.ESTRUTURAS[tipo_construcao].get("sobre_agua", false)
			if (t == Mapa.Terreno.AGUA and not sobre_agua) or t == Mapa.Terreno.ABISMO:
				continue
			if not partida.em_alcance_construcao(jogador, q, Vector2i.ONE):
				continue
			var livre := (mapa.construivel(q) if plano else mapa.terreno_livre(q)) and not mapa.ocupante.has(q)
			if sobre_agua:
				if t != Mapa.Terreno.AGUA:
					continue
				livre = mapa.cabe_ponte(q)
			elif Dados.ESTRUTURAS[tipo_construcao].get("fosso", false):
				livre = mapa.construivel(q) and not mapa.ocupante.has(q)
			var a := 1.0 - smoothstep(raio - 5.0, float(raio), d)
			var cor := Color(0.35, 1.0, 0.5, 0.28 * a) if livre else Color(1.0, 0.32, 0.25, 0.2 * a)
			if not tem:
				im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
				tem = true
			var y := Mapa.altura_celula(q) + (0.18 if t == Mapa.Terreno.RAMPA else 0.06)
			if t == Mapa.Terreno.AGUA:
				y = mapa.nivel[q.y * mapa.largura + q.x] * Mapa.ALTURA_NIVEL - 0.2
			var m := 0.06
			var p0 := Vector3(x + m, y, z + m)
			var p1 := Vector3(x + 1 - m, y, z + m)
			var p2 := Vector3(x + 1 - m, y, z + 1 - m)
			var p3 := Vector3(x + m, y, z + 1 - m)
			for v in [p0, p1, p2, p0, p2, p3]:
				im.surface_set_color(cor)
				im.surface_add_vertex(v)
	if tem:
		im.surface_end()


# --- Estilo da HUD -------------------------------------------------------------------------------

const OURO := Color("#e9c27a")
const OURO_ESCURO := Color("#8a6a34")
const TINTA := Color("#e4e8ee")
const TINTA_FRACA := Color("#8e98aa")
const FUNDO := Color(0.045, 0.055, 0.075, 0.9)
const COR_ELIXIR := Color("#ff6ae0")


func _estilo(nome: String, fundo: Color, borda: Color, larg := 1, raio := 6, sombra := 0) -> StyleBoxFlat:
	var chave := "%s|%.2f" % [nome, escala]
	if _estilos.has(chave):
		return _estilos[chave]
	var s := StyleBoxFlat.new()
	s.bg_color = fundo
	s.border_color = borda
	s.set_border_width_all(larg)
	s.set_corner_radius_all(int(raio * escala))
	s.anti_aliasing = true
	if sombra > 0:
		s.shadow_color = Color(0, 0, 0, 0.4)
		s.shadow_size = int(sombra * escala)
	_estilos[chave] = s
	return s


func _caixa(r: Rect2, nome: String, fundo: Color, borda: Color, larg := 1, raio := 6, sombra := 0) -> void:
	camada.draw_style_box(_estilo(nome, fundo, borda, larg, raio, sombra), r)


func _texto(p: Vector2, t: String, tam: float, cor: Color, fonte: Font = null, largura := -1.0, alin := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	camada.draw_string(fonte if fonte else _f_normal, p, t, alin, largura, int(tam * escala), cor)


func _icone_moeda(centro: Vector2, r: float) -> void:
	camada.draw_circle(centro, r, Color("#a8781c"))
	camada.draw_circle(centro, r * 0.82, Color("#f0c040"))
	camada.draw_circle(centro, r * 0.5, Color("#d8a020"))
	camada.draw_circle(centro + Vector2(-r * 0.3, -r * 0.3), r * 0.2, Color(1, 1, 0.85, 0.85))


func _icone_pop(centro: Vector2, r: float, cor: Color) -> void:
	camada.draw_circle(centro + Vector2(0, -r * 0.45), r * 0.38, cor)
	var corpo := PackedVector2Array([centro + Vector2(-r * 0.7, r * 0.85), centro + Vector2(-r * 0.55, r * 0.1),
		centro + Vector2(0, -r * 0.05), centro + Vector2(r * 0.55, r * 0.1), centro + Vector2(r * 0.7, r * 0.85)])
	camada.draw_colored_polygon(corpo, cor)


func _icone_cadeado(centro: Vector2, r: float, cor: Color) -> void:
	camada.draw_arc(centro + Vector2(0, -r * 0.2), r * 0.45, PI, TAU, 10, cor, maxf(1.5, r * 0.22))
	camada.draw_rect(Rect2(centro + Vector2(-r * 0.65, -r * 0.2), Vector2(r * 1.3, r * 1.05)), cor)


func _icone_relogio(centro: Vector2, r: float, cor: Color) -> void:
	camada.draw_arc(centro, r, 0, TAU, 18, cor, maxf(1.2, r * 0.2))
	camada.draw_line(centro, centro + Vector2(0, -r * 0.6), cor, maxf(1.2, r * 0.18))
	camada.draw_line(centro, centro + Vector2(r * 0.45, 0), cor, maxf(1.2, r * 0.18))


func _retrato(r: Rect2, t: String, faccao: String, cor: Color, apagado := false) -> void:
	var tex := Icones.obter(t, faccao, cor)
	_caixa(r, "retrato", Color(0.1, 0.12, 0.16, 1.0), Color(0, 0, 0, 0), 0, 5)
	if tex:
		camada.draw_texture_rect(tex, r.grow(-1.0), false, Color(0.35, 0.35, 0.38) if apagado else Color.WHITE)
	else:
		_texto(r.position + Vector2(0, r.size.y * 0.62), Dados.nome(t, faccao).substr(0, 2), 16, TINTA_FRACA, _f_forte, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _barra(r: Rect2, f: float, cor := Color(-1, 0, 0)) -> void:
	_caixa(r, "barra_fundo", Color(0.02, 0.02, 0.03, 0.9), Color(1, 1, 1, 0.08), 1, 3)
	var c := cor if cor.r >= 0 else Color("#e0442e").lerp(Color("#5ad65a"), clampf((f - 0.25) / 0.4, 0, 1))
	var w := (r.size.x - 2.0) * clampf(f, 0, 1)
	if w > 1.0:
		var cheio := Rect2(r.position + Vector2(1, 1), Vector2(w, r.size.y - 2.0))
		camada.draw_rect(cheio, c)
		camada.draw_rect(Rect2(cheio.position, Vector2(w, cheio.size.y * 0.4)), Color(1, 1, 1, 0.18))


# --- Layout da HUD ---------------------------------------------------------------------------------

func _layout_hud() -> void:
	var s := escala
	var larg_lat := 292.0 * s
	if jogador == null:
		larg_lat = 0.0
	var lat := Rect2(size.x - larg_lat, 0, larg_lat, size.y)
	_r["lateral"] = lat
	var pad := 12.0 * s
	var mm := larg_lat - pad * 2.0
	var y := 54.0 * s
	_r["minimapa"] = Rect2(lat.position.x + pad, y, mm, mm) if jogador else Rect2(size.x - 220 * s, 14 * s, 206 * s, 206 * s)
	y += mm + 12.0 * s
	var abas: Array = []
	var la := (larg_lat - pad * 2.0) / Dados.ABAS.size()
	for i in Dados.ABAS.size():
		abas.append(Rect2(lat.position.x + pad + la * i, y, la - 4.0 * s, 30.0 * s))
	_r["abas"] = abas
	y += 38.0 * s
	var itens: Array = []
	var lt := (larg_lat - pad * 2.0 - 6.0 * s) / 2.0
	# 7 fileiras de 2; encolhem um pouco em telas baixas para sobrar espaço à dica
	var at := clampf((size.y - y - 160.0 * s) / 7.0 - 6.0 * s, 40.0 * s, 52.0 * s)
	for i in 14:
		itens.append(Rect2(lat.position.x + pad + (i % 2) * (lt + 6.0 * s), y + (i / 2) * (at + 6.0 * s), lt, at))
	_r["itens"] = itens
	var fim_itens := y + 7 * (at + 6.0 * s)
	_r["dica"] = Rect2(lat.position.x + pad, fim_itens + 4.0 * s, larg_lat - pad * 2.0, size.y - fim_itens - 16.0 * s)
	_r["painel"] = Rect2(12.0 * s, size.y - 126.0 * s, minf(540.0 * s, lat.position.x - 24.0 * s), 114.0 * s)
	_r["topo"] = Rect2(12.0 * s, 10.0 * s, minf(600.0 * s, lat.position.x * 0.5 - 150.0 * s), 46.0 * s)


func _item_em(p: Vector2) -> int:
	var itens: Array = _r.get("itens", [])
	for i in mini(itens.size(), _itens().size()):
		if (itens[i] as Rect2).has_point(p):
			return i
	return -1


func _clique_lateral(p: Vector2) -> void:
	var abas: Array = _r.get("abas", [])
	for i in abas.size():
		if (abas[i] as Rect2).has_point(p):
			aba = i
			item_sel = 0
			Som.ui("mover")
			return
	var i := _item_em(p)
	if i >= 0:
		_acionar_item(i)


# --- Desenho da HUD ----------------------------------------------------------------------------------

func _desenhar_hud() -> void:
	if _r.is_empty() or _minimapa_tex == null:
		return
	var s := escala
	var c := camada
	# moldura fina entre as telas divididas
	if partida.areas.size() > 1:
		c.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.85), false, 3.0)
	if jogador == null:
		var mm0: Rect2 = _r["minimapa"]
		_caixa(mm0.grow(4 * s), "mm_moldura", FUNDO, OURO_ESCURO, 1, 6, 10)
		c.draw_texture_rect(_minimapa_tex, mm0, false)
		_pilula_tempo(Vector2(size.x * 0.5, 26 * s), "Espectador  ·  " + _tempo_txt())
		_desenhar_mensagens()
		return
	var lat: Rect2 = _r["lateral"]
	var fac: Dictionary = Dados.FACCOES[jogador.faccao]
	var cor_fac: Color = fac["cor_ui"]

	_desenhar_topo(fac)
	var amb := ""
	if partida.ambiente:
		amb = "   ·   " + partida.ambiente.texto_hora() + " · " + partida.ambiente.nome_estacao()
		if partida.ambiente.clima != "limpo":
			amb += " · " + Ambiente.CLIMAS[partida.ambiente.clima]["nome"]
		if partida.mapa.congelado:
			amb += " · Rios congelados"
	var cp := Vector2(maxf(lat.position.x * 0.5 + 120 * s, (_r["topo"] as Rect2).end.x + 190 * s), 33 * s)
	_pilula_tempo(cp, _tempo_txt() + amb + ("   ·   %d FPS" % Engine.get_frames_per_second() if _mostrar_fps else ""))
	if not partida.terminou:
		var y_etq := 70.0
		var horda := partida.sobrevivencia if partida.sobrevivencia else partida.invasao
		if horda:
			_etiqueta_central(Vector2(cp.x, y_etq * s), horda.texto_hud(), Color("#ff9a8a"))
			y_etq += 34.0
		if partida.regras:
			var tr := partida.regras.texto_hud(jogador)
			if tr != "":
				_etiqueta_central(Vector2(cp.x, y_etq * s), tr, Color("#ffd870"), "etq_regra", Color(0.1, 0.07, 0.02, 0.88))
	_desenhar_grupos()

	# lateral
	c.draw_rect(lat, Color(0.035, 0.042, 0.058, 0.94))
	c.draw_rect(Rect2(lat.position, Vector2(2.0 * s, lat.size.y)), OURO_ESCURO)
	c.draw_rect(Rect2(lat.position + Vector2(2.0 * s, 0), Vector2(10.0 * s, lat.size.y)), Color(0, 0, 0, 0.25))
	_texto(lat.position + Vector2(14 * s, 36 * s), String(fac["nome"]).to_upper(), 24, OURO, _f_titulo)
	c.draw_rect(Rect2(lat.position + Vector2(14 * s, 44 * s), Vector2(lat.size.x - 28 * s, 2 * s)), Color(cor_fac, 0.7))
	var mm: Rect2 = _r["minimapa"]
	_caixa(mm.grow(3 * s), "mm_moldura2", Color(0, 0, 0, 0.6), OURO_ESCURO, 1, 4)
	c.draw_texture_rect(_minimapa_tex, mm, false)
	if partida.nevoa and partida.nevoa.textura.has(jogador.time):
		c.draw_texture_rect(partida.nevoa.textura[jogador.time], mm, false, Color(0.05, 0.06, 0.09, 0.92))
	_desenhar_moldura_camera(mm)
	_desenhar_pings(mm)
	_desenhar_colina(mm)
	_desenhar_bussola(mm)

	# abas
	var abas: Array = _r["abas"]
	for i in abas.size():
		var r: Rect2 = abas[i]
		var ativa := i == aba
		var sob := r.has_point(cursor)
		if ativa:
			_caixa(r, "aba_ativa", Color(jogador.cor.darkened(0.45), 0.95), OURO, 1, 6)
		else:
			_caixa(r, "aba_sob" if sob else "aba", Color(0.12, 0.14, 0.18, 0.95) if sob else Color(0.08, 0.095, 0.125, 0.95), Color(1, 1, 1, 0.08), 1, 6)
		_texto(r.position + Vector2(0, r.size.y * 0.66), Dados.ABAS[i]["nome"], 13, Color.WHITE if ativa else TINTA_FRACA, _f_forte, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)

	# itens
	var itens := _itens()
	var rects: Array = _r["itens"]
	var cursor_item := _item_em(cursor)
	for i in mini(itens.size(), rects.size()):
		_desenhar_item(rects[i], itens[i], i, (i == item_sel and jogador.dispositivo >= 0) or i == cursor_item)
	var di := cursor_item if cursor_item >= 0 else item_sel
	if di >= 0 and di < itens.size():
		var rd: Rect2 = _r["dica"]
		var linhas := ceili(mini(itens.size(), rects.size()) / 2.0)
		if linhas > 0:
			var fim: float = (rects[(linhas - 1) * 2] as Rect2).end.y + 10.0 * s
			rd = Rect2(rd.position.x, fim, rd.size.x, minf(rd.end.y - fim, 230.0 * s))
		_desenhar_dica(rd, itens[di])

	_desenhar_painel()
	_desenhar_tropas()
	if partida.tutorial != null and not partida.terminou:
		_desenhar_tutorial()
	else:
		_r["tut_card"] = Rect2()
		_r["tut_ir"] = Rect2()
		_r["tut_pular"] = Rect2()
	_desenhar_mensagens()

	# caixa de seleção
	if _caixa_ativa and _caixa_ini.distance_to(cursor) >= 8.0:
		var r := Rect2(_caixa_ini, cursor - _caixa_ini).abs()
		c.draw_rect(r, Color(jogador.cor.lightened(0.2), 0.12))
		c.draw_rect(r, Color(jogador.cor.lightened(0.45), 0.9), false, 1.5)
	# dicas junto ao cursor
	if modo == "atacar":
		_etiqueta(cursor + Vector2(18, -4) * s, "ATACAR", Color("#ff7a5a"))
	elif modo == "construir":
		var dica := "  ·  arraste para fazer a linha" if Dados.ESTRUTURAS[tipo_construcao].get("arrastar", false) else ""
		_etiqueta(cursor + Vector2(20, 30) * s, Dados.nome(tipo_construcao, jogador.faccao) + dica, Color("#bfffc8"))
	# cursor do controle
	if jogador.dispositivo >= 0:
		var k := 13.0 * s
		var pts := PackedVector2Array([cursor, cursor + Vector2(k * 0.35, k * 1.25), cursor + Vector2(k * 0.62, k * 0.75), cursor + Vector2(k * 1.2, k * 0.6)])
		c.draw_colored_polygon(pts, jogador.cor.lightened(0.25))
		c.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color.BLACK, 1.5)
		if _lt:
			c.draw_arc(cursor, 14.0 * s, 0, TAU, 24, Color("#ff6a4a"), 2.0)


func _desenhar_topo(fac: Dictionary) -> void:
	var s := escala
	var r: Rect2 = _r["topo"]
	_caixa(r, "topo", FUNDO, Color(OURO_ESCURO, 0.9), 1, 8, 12)
	camada.draw_rect(Rect2(r.position + Vector2(8 * s, r.size.y - 2 * s), Vector2(r.size.x - 16 * s, 2 * s)), Color(jogador.cor, 0.85))
	var meio := r.position.y + r.size.y * 0.5
	var y := r.position.y + r.size.y * 0.64
	var x := r.position.x + 10 * s
	# estandarte do jogador
	if jogador.estandarte:
		var alt_b := r.size.y + 14 * s
		camada.draw_texture_rect(jogador.estandarte, Rect2(Vector2(x, r.position.y - 2 * s), Vector2(alt_b * 0.75, alt_b)), false)
		x += alt_b * 0.75 + 8 * s
	_texto(Vector2(x, y), jogador.nome, 16, (fac["cor_ui"] as Color).lightened(0.2), _f_forte, 96 * s)
	x += minf(96 * s, _f_forte.get_string_size(jogador.nome, HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * s)).x) + 16 * s
	# ouro e renda do último minuto
	_icone_moeda(Vector2(x + 8 * s, meio), 9 * s)
	_texto(Vector2(x + 22 * s, y), str(jogador.ouro), 19, Color("#ffd870"), _f_forte)
	var renda := 0
	if _hist_ouro.size() >= 2:
		var dt := maxf(1.0, partida.tempo - float(_hist_ouro[0][0]))
		renda = roundi((jogador.ouro_coletado - int(_hist_ouro[0][1])) * 60.0 / dt)
	var lo := _f_forte.get_string_size(str(jogador.ouro), HORIZONTAL_ALIGNMENT_LEFT, -1, int(19 * s)).x
	var txt_renda := "+%d/min" % renda
	_texto(Vector2(x + 26 * s + lo, y - 1 * s), txt_renda, 11, Color("#c8b070"), _f_forte)
	x += maxf(120 * s, 26 * s + lo + _f_forte.get_string_size(txt_renda, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s)).x + 14 * s)
	# elixir
	_icone_gota(Vector2(x + 8 * s, meio), 9 * s)
	var txt_el := str(int(jogador.elixir))
	_texto(Vector2(x + 22 * s, y), txt_el, 19, COR_ELIXIR, _f_forte)
	x += maxf(62 * s, 30 * s + _f_forte.get_string_size(txt_el, HORIZONTAL_ALIGNMENT_LEFT, -1, int(19 * s)).x)
	# população
	var cheio := jogador.pop >= jogador.pop_max
	_icone_pop(Vector2(x + 8 * s, meio), 9 * s, Color("#ff7a5a") if cheio else Color("#a8d0ff"))
	_texto(Vector2(x + 22 * s, y), "%d / %d" % [jogador.pop, jogador.pop_max], 19, Color("#ff8a6a") if cheio else TINTA, _f_forte)
	x += 98 * s
	# exército
	var ex := Estatisticas.exercito(jogador)
	_icone_espada(Vector2(x + 8 * s, meio), 9 * s, Color("#e0a890"))
	_texto(Vector2(x + 22 * s, y), str(ex), 19, TINTA, _f_forte)
	x += 62 * s
	# coletores parados (clique ou E)
	var parados := 0
	for u: Unidade in jogador.unidades:
		if u.vivo and u.eh_coletor() and u.ordem != Unidade.Ordem.COLETAR:
			parados += 1
	var ro := Rect2(Vector2(x, r.position.y + 7 * s), Vector2(r.end.x - x - 8 * s, r.size.y - 14 * s))
	_r["ociosos"] = ro if parados > 0 else Rect2()
	if parados > 0 and ro.size.x > 30 * s:
		var pisca := 0.55 + 0.45 * sin(partida.tempo * 4.0)
		var sob := ro.has_point(cursor)
		_caixa(ro, "ociosos_%s" % sob, Color(0.35, 0.22, 0.05, 0.6 + 0.3 * pisca), Color(OURO, 0.5 + 0.5 * pisca), 1, 6)
		_texto(Vector2(ro.position.x, ro.position.y + ro.size.y * 0.72), "%d parado%s (E)" % [parados, "s" if parados > 1 else ""], 12, Color("#ffe6a0"), _f_forte, ro.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _estrela2d(centro: Vector2, r: float, cor: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + PI * 0.2 * i
		pts.append(centro + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	camada.draw_colored_polygon(pts, cor)


func _icone_gota(centro: Vector2, r: float, cor := COR_ELIXIR) -> void:
	var pts := PackedVector2Array([centro + Vector2(0, -r * 1.15)])
	var c := centro + Vector2(0, r * 0.22)
	for i in 11:
		var a := lerpf(-PI * 0.2, PI * 1.2, float(i) / 10.0)
		pts.append(c + Vector2(cos(a), sin(a)) * r * 0.72)
	camada.draw_colored_polygon(pts, cor)
	camada.draw_circle(c + Vector2(-r * 0.25, -r * 0.12), r * 0.17, Color(1, 1, 1, 0.6))


func _icone_espada(centro: Vector2, r: float, cor: Color) -> void:
	camada.draw_line(centro + Vector2(-r * 0.75, r * 0.75), centro + Vector2(r * 0.75, -r * 0.75), cor, maxf(1.5, r * 0.28))
	camada.draw_line(centro + Vector2(-r * 0.75, -r * 0.1), centro + Vector2(-r * 0.1, r * 0.75), cor, maxf(1.5, r * 0.25))
	camada.draw_circle(centro + Vector2(-r * 0.8, r * 0.8), r * 0.18, cor)


## Grupos de controle salvos (Ctrl+1–9): botões pequenos embaixo do topo.
func _desenhar_grupos() -> void:
	var s := escala
	var r: Rect2 = _r["topo"]
	var rects := {}
	var x := r.position.x
	var y := r.end.y + 8 * s
	for k in range(1, 10):
		if not grupos.has(k):
			continue
		var vivos := (grupos[k] as Array).filter(func(e) -> bool: return is_instance_valid(e) and e.vivo)
		if vivos.is_empty():
			continue
		var rg := Rect2(Vector2(x, y), Vector2(52 * s, 26 * s))
		rects[k] = rg
		var sob := rg.has_point(cursor)
		_caixa(rg, "grupo_%s" % sob, Color(0.08, 0.1, 0.13, 0.9), OURO if sob else Color(1, 1, 1, 0.12), 1, 5)
		_texto(rg.position + Vector2(7 * s, 18 * s), str(k), 13, OURO, _f_forte)
		var e0: Entidade = vivos[0]
		var faccao := jogador.faccao
		var ri := Rect2(rg.position + Vector2(19 * s, 3 * s), Vector2(20 * s, 20 * s))
		_retrato(ri, e0.tipo, faccao, jogador.cor)
		_texto(Vector2(rg.end.x - 13 * s, rg.position.y + 18 * s), str(vivos.size()), 10, TINTA, _f_forte, 12 * s, HORIZONTAL_ALIGNMENT_RIGHT)
		x += 58 * s
	_r["grupos"] = rects


## Bússola e botões de girar a câmera, no canto do minimapa.
func _desenhar_bussola(mm: Rect2) -> void:
	var s := escala
	var c := camada
	var lado := 24.0 * s
	var y := mm.position.y + 4 * s
	var rb := Rect2(Vector2(mm.end.x - lado - 4 * s, y), Vector2(lado, lado))
	var rd := Rect2(rb.position - Vector2(lado + 3 * s, 0), Vector2(lado, lado))
	var re := Rect2(rd.position - Vector2(lado + 3 * s, 0), Vector2(lado, lado))
	_r["bussola"] = rb
	_r["giro_dir"] = rd
	_r["giro_esq"] = re
	for par in [[re, -1], [rd, 1]]:
		var r: Rect2 = par[0]
		var sob := r.has_point(cursor)
		_caixa(r, "giro_%s" % sob, Color(0.05, 0.06, 0.08, 0.88), OURO if sob else Color(1, 1, 1, 0.15), 1, 5)
		var ctr := r.get_center()
		var rr := lado * 0.27
		var sentido: int = par[1]
		# arco com ponta de seta: horário (+1) ou anti-horário (-1)
		var a0 := -PI * 0.8 if sentido > 0 else -PI * 0.2
		var a1 := PI * 0.3 if sentido > 0 else -PI * 1.3
		c.draw_arc(ctr, rr, minf(a0, a1), maxf(a0, a1), 14, TINTA, 1.8 * s)
		var fim := ctr + Vector2(cos(a1), sin(a1)) * rr
		var tang := Vector2(-sin(a1), cos(a1)) * float(sentido)
		var norm := Vector2(cos(a1), sin(a1))
		c.draw_colored_polygon(PackedVector2Array([fim + tang * 4.5 * s, fim - tang * 1.0 * s + norm * 3.5 * s, fim - tang * 1.0 * s - norm * 3.5 * s]), TINTA)
	var sob_b := rb.has_point(cursor)
	_caixa(rb, "bussola_%s" % sob_b, Color(0.05, 0.06, 0.08, 0.88), OURO if sob_b else Color(1, 1, 1, 0.15), 1, 12)
	# a agulha aponta para o "norte" do mapa (-z) visto pela câmera
	var ctr_b := rb.get_center()
	var n := Vector2(sin(giro), -cos(giro))
	var perp := Vector2(-n.y, n.x)
	var k := lado * 0.36
	c.draw_colored_polygon(PackedVector2Array([ctr_b + n * k, ctr_b + perp * k * 0.32, ctr_b - perp * k * 0.32]), Color("#ff5a4a"))
	c.draw_colored_polygon(PackedVector2Array([ctr_b - n * k, ctr_b + perp * k * 0.32, ctr_b - perp * k * 0.32]), Color("#d8dce4"))
	if sob_b or rd.has_point(cursor) or re.has_point(cursor):
		var dica := "Girar: segure a roda e arraste  ·  PgUp/PgDn  ·  Ctrl + roda  ·  bússola: norte"
		var larg := _f_normal.get_string_size(dica, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s)).x + 16 * s
		var rt := Rect2(Vector2(mm.end.x - larg, mm.end.y + 4 * s), Vector2(larg, 20 * s))
		_caixa(rt, "dica_giro", Color(0, 0, 0, 0.85), Color(OURO_ESCURO, 0.6), 1, 4)
		_texto(rt.position + Vector2(8 * s, 14 * s), dica, 11, TINTA)


func _desenhar_pings(mm: Rect2) -> void:
	for pg in _pings:
		var p: Vector3 = pg["pos"]
		var k: float = pg["t"]
		var centro := mm.position + Vector2(p.x / partida.mapa.largura, p.z / partida.mapa.altura) * mm.size
		var cor: Color = pg["cor"]
		var fase := fposmod(k, 1.0)
		camada.draw_arc(centro, (4.0 + (1.0 - fase) * 14.0) * escala, 0, TAU, 20, Color(cor, fase * minf(1.0, k)), 2.0)
		camada.draw_circle(centro, 2.5 * escala, Color(cor, minf(1.0, k)))


## Rei da Colina: a colina no minimapa, pulsando na cor de quem a segura.
func _desenhar_colina(mm: Rect2) -> void:
	if partida.regras == null or partida.regras.colina == Vector3.INF:
		return
	var p := partida.regras.colina
	var centro := mm.position + Vector2(p.x / partida.mapa.largura, p.z / partida.mapa.altura) * mm.size
	var r := Regras.RAIO_COLINA / partida.mapa.largura * mm.size.x
	var cor := Color("#f4ead8")
	if partida.regras.dono_colina >= 0:
		cor = partida.regras._cor_time(partida.regras.dono_colina)
	var pulso := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.006)
	camada.draw_circle(centro, r, Color(cor, 0.25 + 0.2 * pulso))
	camada.draw_arc(centro, r + 1.5 * escala, 0, TAU, 24, Color(cor, 0.9), 2.0 * escala)


func _etiqueta_central(centro: Vector2, txt: String, cor: Color, chave := "etq_central", fundo := Color(0.12, 0.03, 0.05, 0.88)) -> void:
	var s := escala
	var larg := _f_forte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * s)).x + 30 * s
	var r := Rect2(centro - Vector2(larg * 0.5, 14 * s), Vector2(larg, 28 * s))
	_caixa(r, chave, fundo, Color(cor, 0.7), 1, 14, 8)
	_texto(Vector2(r.position.x, r.position.y + 19 * s), txt, 14, cor, _f_forte, larg, HORIZONTAL_ALIGNMENT_CENTER)


func _pilula_tempo(centro: Vector2, txt: String) -> void:
	var s := escala
	var larg := _f_forte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * s)).x + 44 * s
	var r := Rect2(centro - Vector2(larg * 0.5, 15 * s), Vector2(larg, 30 * s))
	_caixa(r, "pilula", FUNDO, Color(OURO_ESCURO, 0.7), 1, 15, 8)
	_icone_relogio(r.position + Vector2(17 * s, 15 * s), 6.5 * s, OURO)
	_texto(r.position + Vector2(29 * s, 20.5 * s), txt, 15, Color("#efe4cc"), _f_forte)


func _etiqueta(p: Vector2, txt: String, cor: Color) -> void:
	var s := escala
	var larg := _f_forte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s)).x + 16 * s
	_caixa(Rect2(p - Vector2(0, 16 * s), Vector2(larg, 22 * s)), "etiqueta", Color(0, 0, 0, 0.7), Color(cor, 0.5), 1, 5)
	_texto(p + Vector2(8 * s, 0), txt, 13, cor, _f_forte)


func _desenhar_item(r: Rect2, t: String, i: int, destaque: bool) -> void:
	var s := escala
	var inf := Dados.info(t)
	var liberado := jogador.requisito_ok(t)
	var custo: int = inf.get("custo", 0)
	var pode := liberado and jogador.ouro >= custo
	var construindo := modo == "construir" and t == tipo_construcao
	var borda := OURO if destaque else (Color("#7fe08a") if construindo else Color(1, 1, 1, 0.07))
	var fundo := Color(0.11, 0.13, 0.17, 0.96) if destaque else Color(0.075, 0.09, 0.12, 0.96)
	if not liberado:
		fundo = Color(0.05, 0.055, 0.07, 0.96)
	_caixa(r, "item_%s_%s_%s" % [destaque, liberado, construindo], fundo, borda, 2 if (destaque or construindo) else 1, 7, 4 if destaque else 0)
	# retrato
	var lado := r.size.y - 10 * s
	var rr := Rect2(r.position + Vector2(5 * s, 5 * s), Vector2(lado, lado))
	_retrato(rr, t, jogador.faccao, jogador.cor, not liberado)
	if not liberado:
		_icone_cadeado(rr.get_center() + Vector2(0, 2 * s), 8 * s, Color(0.85, 0.85, 0.9, 0.9))
	# textos
	var x := rr.end.x + 8 * s
	var larg_txt := r.end.x - x - 4 * s
	var nome_it := Dados.nome(t, jogador.faccao)
	var tam_nome := 13.0
	while tam_nome > 9.5 and _f_forte.get_string_size(nome_it, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tam_nome * s)).x > larg_txt:
		tam_nome -= 0.5
	_texto(Vector2(x, r.position.y + 21 * s), nome_it, tam_nome, TINTA if liberado else Color("#5a6070"), _f_forte, larg_txt)
	_icone_moeda(Vector2(x + 6 * s, r.position.y + 37 * s), 5.5 * s)
	var cor_custo := Color("#ffd870") if pode else (Color("#ff7a5a") if liberado else Color("#5a6070"))
	_texto(Vector2(x + 15 * s, r.position.y + 42 * s), str(custo), 13, cor_custo, _f_forte)
	# tecla de atalho
	if jogador.dispositivo == -1 and i < NOMES_TECLAS.size():
		var rk := Rect2(Vector2(r.end.x - 19 * s, r.end.y - 19 * s), Vector2(15 * s, 15 * s))
		_caixa(rk, "tecla", Color(0, 0, 0, 0.5), Color(1, 1, 1, 0.15), 1, 3)
		_texto(rk.position + Vector2(0, 11.5 * s), NOMES_TECLAS[i], 10, TINTA_FRACA, _f_forte, rk.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if Dados.eh_unidade(t):
		var tem := jogador.contar(t)
		if tem > 0:
			_texto(Vector2(x + 52 * s, r.position.y + 42 * s), "· %d" % tem, 12, TINTA_FRACA)
		var n := partida.na_fila(jogador, t)
		if n > 0:
			var rb := Rect2(Vector2(rr.end.x - 16 * s, rr.position.y - 3 * s), Vector2(19 * s, 17 * s))
			_caixa(rb, "fila", Color("#3f8f3f"), Color("#bfffbf"), 1, 8)
			_texto(rb.position + Vector2(0, 12.5 * s), str(n), 11, Color.WHITE, _f_forte, rb.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			var p := partida.progresso_treino(jogador, t)
			_barra(Rect2(Vector2(rr.position.x, r.end.y - 6 * s), Vector2(r.size.x - 10 * s, 4 * s)), p, Color("#8fe05f"))


func _desenhar_dica(r: Rect2, t: String) -> void:
	var s := escala
	if r.size.y < 40 * s:
		return
	_caixa(r, "dica", Color(0.06, 0.07, 0.095, 0.96), Color(OURO_ESCURO, 0.6), 1, 8)
	var inf := Dados.info(t)
	var x := r.position.x + 12 * s
	var largura := r.size.x - 24 * s
	var y := r.position.y + 24 * s
	_texto(Vector2(x, y), Dados.nome(t, jogador.faccao), 17, OURO, _f_titulo, largura)
	var custo: int = inf.get("custo", 0)
	_icone_moeda(Vector2(r.end.x - 52 * s, y - 5 * s), 6 * s)
	_texto(Vector2(r.end.x - 43 * s, y), str(custo), 13, Color("#ffd870"), _f_forte)
	y += 10 * s
	camada.draw_rect(Rect2(x, y, largura, 1), Color(1, 1, 1, 0.08))
	y += 8 * s
	var linhas: Array = []  # [texto, cor]
	if inf.has("desc"):
		linhas.append([inf["desc"], Color("#c8ccd6")])
	if Dados.eh_unidade(t):
		linhas.append(["Vida %d  ·  Pop %d  ·  Armadura %s" % [inf["hp"], inf["pop"], inf["armadura"]], TINTA_FRACA])
		if inf.get("dano", 0) > 0:
			linhas.append(["Dano %d (%s)  ·  Alcance %.0f" % [inf["dano"], inf.get("tipo_dano", ""), inf.get("alcance", 0)], TINTA_FRACA])
		if inf.has("cura"):
			linhas.append(["Cura %d em área" % inf["cura"], Color("#9fe8a8")])
	else:
		linhas.append(["Vida %d  ·  Construção %ds" % [inf["hp"], int(inf["tempo"])], TINTA_FRACA])
		if inf.has("dano"):
			linhas.append(["Dano %d (%s)  ·  Alcance %.0f" % [inf["dano"], inf.get("tipo_dano", ""), inf.get("alcance_ataque", inf.get("alcance", 0))], TINTA_FRACA])
		if inf.get("guarnicao", 0) > 0:
			linhas.append(["Guarnição: %d soldados de longe" % inf["guarnicao"], Color("#8fdcff")])
	var req := Dados.requisito(t)
	if req != "" and not jogador.tem_predio(req):
		linhas.append(["Requer: %s" % Dados.nome(req, jogador.faccao), Color("#ff9a7a")])
	for l in linhas:
		var tam := int(12 * s)
		var alt := _f_normal.get_multiline_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, largura, tam).y
		if y + alt > r.end.y - 6 * s:
			break
		camada.draw_multiline_string(_f_normal, Vector2(x, y + tam), l[0], HORIZONTAL_ALIGNMENT_LEFT, largura, tam, -1, l[1])
		y += alt + 4 * s


func _desenhar_acoes(topo_painel: float) -> void:
	var s := escala
	var acoes := _acoes()
	var rects: Array = []
	var x := 12.0 * s
	var y := topo_painel - 46.0 * s
	var sob := -1
	for i in acoes.size():
		var a: Dictionary = acoes[i]
		var larg := maxf(150.0 * s, _f_forte.get_string_size(a["nome"], HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s)).x + 74.0 * s)
		var r := Rect2(x, y, larg, 38.0 * s)
		rects.append(r)
		x += larg + 8.0 * s
		var custo: int = a["custo"]
		var pode := jogador.ouro >= custo
		var dentro := r.has_point(cursor)
		if dentro:
			sob = i
		var perigo: bool = a.get("perigo", false)
		_caixa(r, "acao_%s_%s_%s" % [dentro, pode, perigo], Color(0.3, 0.08, 0.06, 0.96) if (dentro and perigo) else (Color(0.12, 0.14, 0.18, 0.96) if dentro else Color(0.07, 0.085, 0.11, 0.94)),
			Color("#ff7a5a") if perigo and dentro else (OURO if dentro else (Color("#a04a3a", 0.8) if perigo else Color(OURO_ESCURO, 0.7))), 2 if dentro else 1, 7, 8)
		_texto(r.position + Vector2(10 * s, 16 * s), a["nome"], 13, TINTA if pode else Color("#8a8f9a"), _f_forte, r.size.x - 44 * s)
		if custo > 0:
			_icone_moeda(r.position + Vector2(16 * s, 28 * s), 5 * s)
			_texto(r.position + Vector2(25 * s, 32.5 * s), str(custo), 12, Color("#ffd870") if pode else Color("#ff7a5a"), _f_forte)
		var rk := Rect2(Vector2(r.end.x - 22 * s, r.position.y + 11 * s), Vector2(16 * s, 16 * s))
		_caixa(rk, "tecla", Color(0, 0, 0, 0.5), Color(1, 1, 1, 0.15), 1, 3)
		var tecla: String = String(a.get("tecla", NOMES_ACOES[i] if i < 3 else "")) if jogador.dispositivo == -1 else (["◀", "▲", "▶"][i] if i < 3 else "")
		_texto(rk.position + Vector2(0, 12 * s), tecla, 10, TINTA_FRACA, _f_forte, rk.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_r["acoes"] = rects
	# poder da facção (T), acima dos botões da seleção
	var pw: Dictionary = Dados.PODERES.get(jogador.faccao, {})
	if not pw.is_empty():
		var pronto := jogador.t_poder <= 0.0
		var txt: String = pw["nome"] + ("  ·  pronto!" if pronto else "  ·  %ds" % ceili(jogador.t_poder))
		var lp := _f_forte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s)).x + 44 * s
		var rp := Rect2(12.0 * s, y - (44.0 * s if not acoes.is_empty() else 0.0), lp, 34.0 * s)
		_r["poder"] = rp
		var dentro_p := rp.has_point(cursor)
		_caixa(rp, "poder_%s_%s" % [pronto, dentro_p], Color(0.16, 0.12, 0.05, 0.95) if pronto else Color(0.07, 0.08, 0.1, 0.9),
			OURO if pronto else Color(1, 1, 1, 0.12), 2 if (pronto or dentro_p) else 1, 7, 6 if pronto else 0)
		var frac := 1.0 - jogador.t_poder / float(pw["recarga"])
		if not pronto:
			camada.draw_rect(Rect2(rp.position + Vector2(2, rp.size.y - 5 * s), Vector2((rp.size.x - 4) * clampf(frac, 0.0, 1.0), 3 * s)), Color(OURO, 0.7))
		_texto(rp.position + Vector2(10 * s, 22 * s), txt, 13, Color("#ffd870") if pronto else TINTA_FRACA, _f_forte)
		var rkp := Rect2(Vector2(rp.end.x - 22 * s, rp.position.y + 9 * s), Vector2(16 * s, 16 * s))
		_caixa(rkp, "tecla", Color(0, 0, 0, 0.5), Color(1, 1, 1, 0.15), 1, 3)
		_texto(rkp.position + Vector2(0, 12 * s), "T" if jogador.dispositivo == -1 else "▼", 10, TINTA_FRACA, _f_forte, rkp.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		if dentro_p and sob < 0:
			var rdp := Rect2(rp.position.x, rp.position.y - 44 * s, 380 * s, 38 * s)
			_caixa(rdp, "dica_acao", Color(0.04, 0.05, 0.07, 0.95), Color(OURO_ESCURO, 0.6), 1, 6)
			camada.draw_multiline_string(_f_normal, rdp.position + Vector2(10 * s, 22 * s), pw["desc"], HORIZONTAL_ALIGNMENT_LEFT, rdp.size.x - 20 * s, int(12 * s), -1, Color("#d8dce4"))
	if sob >= 0:
		var d: String = acoes[sob]["desc"]
		var rr: Rect2 = rects[sob]
		var larg_d := minf(360.0 * s, _f_normal.get_string_size(d, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * s)).x + 24 * s)
		var alt := _f_normal.get_multiline_string_size(d, HORIZONTAL_ALIGNMENT_LEFT, larg_d - 20 * s, int(12 * s)).y + 16 * s
		var rd := Rect2(rr.position.x, rr.position.y - alt - 6 * s, larg_d, alt)
		_caixa(rd, "dica_acao", Color(0.04, 0.05, 0.07, 0.95), Color(OURO_ESCURO, 0.6), 1, 6)
		camada.draw_multiline_string(_f_normal, rd.position + Vector2(10 * s, 8 * s + 12 * s), d, HORIZONTAL_ALIGNMENT_LEFT, larg_d - 20 * s, int(12 * s), -1, Color("#d8dce4"))


func _desenhar_painel() -> void:
	if selecao.is_empty():
		_desenhar_acoes(size.y - 4.0 * escala)
		return
	var s := escala
	var r: Rect2 = _r["painel"]
	if selecao.size() > 1:
		var tipos := {}
		for x in selecao:
			tipos[x.tipo] = true
		r.size.x = minf(r.size.x, maxf(230.0 * s, 28.0 * s + tipos.size() * 56.0 * s))
		r.size.y = 104.0 * s
		r.position.y = size.y - r.size.y - 12.0 * s
	_caixa(r, "painel", FUNDO, Color(OURO_ESCURO, 0.8), 1, 10, 14)
	_desenhar_acoes(r.position.y)
	var e: Entidade = selecao[0]
	var lado := r.size.y - 20 * s
	var rr := Rect2(r.position + Vector2(10 * s, 10 * s), Vector2(lado, lado))
	var x0 := rr.end.x + 14 * s
	var largura := r.end.x - x0 - 12 * s
	if selecao.size() == 1:
		var faccao := e.jogador.faccao if e.jogador else ""
		var cor_j := e.jogador.cor if e.jogador else Color("#ffd23f")
		if e is Mina or e is Mercador:
			_caixa(rr, "retrato", Color(0.1, 0.12, 0.16, 1.0), Color(0, 0, 0, 0), 0, 5)
			_icone_moeda(rr.get_center(), lado * 0.28)
		elif e is Ponte:
			_caixa(rr, "retrato", Color(0.1, 0.12, 0.16, 1.0), Color(0, 0, 0, 0), 0, 5)
			for k in 4:
				camada.draw_rect(Rect2(rr.position + Vector2(8 * s + k * (lado - 16 * s) / 4.0, lado * 0.45), Vector2((lado - 16 * s) / 4.0 - 2 * s, lado * 0.14)), Color("#8a6038"))
		else:
			_retrato(rr, e.tipo, faccao, cor_j)
		camada.draw_rect(Rect2(rr.position + Vector2(0, rr.size.y - 3 * s), Vector2(rr.size.x, 3 * s)), cor_j)
		var nome := Dados.nome(e.tipo, faccao) if e.tipo != "mina" else ("Mina de Meteoro" if (e as Mina).meteoro else ("Mina Infinita" if (e as Mina).infinita else "Mina de Ouro"))
		if e is Mercador:
			nome = "Mercador viajante"
		if e is Ponte:
			var pt := e as Ponte
			nome = "Ponte caída" if pt.destruida else "Ponte"
			if pt.reconstruindo > 0.0:
				nome = "Ponte (reconstruindo %ds)" % ceili(pt.reconstruindo)
		var y := r.position.y + 30 * s
		_texto(Vector2(x0, y), nome, 22, OURO, _f_titulo, largura)
		if e.jogador:
			_texto(Vector2(x0, y), e.jogador.nome, 13, cor_j.lightened(0.3), _f_forte, largura, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 14 * s
		if e is Mercador:
			var mc := e as Mercador
			_texto(Vector2(x0, y + 14 * s), "Vai embora em %d:%02d." % [int(mc.restante) / 60, int(mc.restante) % 60], 13, Color("#ffe6a0"), _f_forte, largura)
			_texto(Vector2(x0, y + 34 * s), "Compre com uma tropa sua a até %d m dele (botões acima)." % int(Mercador.RAIO), 12, TINTA_FRACA, null, largura)
			return
		if e is Mina:
			var mi := e as Mina
			if mi.infinita:
				_barra(Rect2(x0, y, largura, 12 * s), 1.0, Color("#ffe27a"))
				_texto(Vector2(x0, y + 32 * s), "Ouro: ∞  ·  nunca acaba", 13, Color("#ffd870"), _f_forte)
				_texto(Vector2(x0, y + 52 * s), "Rende %d de ouro/min sozinha para quem tem Fortaleza ou Depósito colado." % int(Dados.RENDA_MINA_INFINITA), 12, TINTA_FRACA, null, largura)
				return
			_barra(Rect2(x0, y, largura, 12 * s), float(mi.ouro) / maxf(1.0, mi.ouro_inicial), Color("#e8b830"))
			_texto(Vector2(x0, y + 32 * s), "Ouro restante: %d / %d" % [mi.ouro, mi.ouro_inicial], 13, Color("#ffd870"), _f_forte)
			return
		_barra(Rect2(x0, y, largura, 12 * s), e.hp / e.hp_max)
		_texto(Vector2(x0, y + 10.5 * s), "%d / %d" % [int(e.hp), int(e.hp_max)], 10, Color(1, 1, 1, 0.9), _f_forte, largura, HORIZONTAL_ALIGNMENT_CENTER)
		y += 34 * s
		if e is Estrutura:
			var est := e as Estrutura
			if not est.construida:
				_texto(Vector2(x0, y), "Construindo…  %d%%" % int(est.progresso * 100), 13, Color("#bfffc8"), _f_forte)
				_barra(Rect2(x0, y + 7 * s, largura, 5 * s), est.progresso, Color("#8fe05f"))
			elif not est.fila.is_empty():
				var txt := "Treinando: " + ", ".join(est.fila.map(func(t: String) -> String: return Dados.UNIDADES[t]["nome"]))
				_texto(Vector2(x0, y), txt, 13, Color("#bfffc8"), _f_forte, largura)
				_barra(Rect2(x0, y + 7 * s, largura, 5 * s), est.progresso_fila(), Color("#8fe05f"))
			elif est.info.has("elixir"):
				_icone_gota(Vector2(x0 + 6 * s, y - 4 * s), 6 * s)
				_texto(Vector2(x0 + 16 * s, y), "Suga %.1f de elixir/s  ·  explode se for destruída" % float(est.info["elixir"]), 13, COR_ELIXIR, _f_forte, largura)
			if est.capacidade_guarnicao() > 0:
				y += 24 * s
				var dica := "   (G / Select: esvaziar)" if not est.guarnicao.is_empty() and e.jogador == jogador else ""
				_texto(Vector2(x0, y), "Guarnição %d / %d%s" % [est.guarnicao.size(), est.capacidade_guarnicao(), dica], 13, Color("#8fdcff"))
		elif e is Unidade:
			var u := e as Unidade
			var info_txt := "Dano %d  ·  Alcance %.0f  ·  Armadura %s" % [int(u.dano), u.alcance, u.armadura]
			if u.eh_coletor():
				info_txt = "Carregando %d de ouro" % u.carga
			elif u.barco:
				info_txt = "A bordo: %d / %d" % [u.carga_barco.size(), u.capacidade_barco()]
				if partida.mapa.congelado:
					info_txt += "  ·  Preso no gelo"
				elif not u.carga_barco.is_empty() and u.jogador == jogador:
					info_txt += "  ·  G: desembarcar aqui"
			if u.guarnicao != null:
				info_txt += "  ·  Na guarnição (+alcance)"
			_texto(Vector2(x0, y), info_txt, 13, Color("#c8ccd6"), null, largura)
			var extra := ""
			if u.heroi:
				extra = "Herói · Nível %d · %d abates" % [u.nivel(), u.abates]
			elif u.estrelas > 0:
				extra = "Veterano: %d estrela%s · %d abates" % [u.estrelas, "s" if u.estrelas > 1 else "", u.abates]
			elif u.abates > 0:
				extra = "%d abates (estrela com %d)" % [u.abates, Dados.ESTRELAS[0]]
			if u.formacao > 0:
				extra += ("  ·  " if extra != "" else "") + "Formação " + NOMES_FORMACAO[u.formacao]
			if u.voa:
				extra += ("  ·  " if extra != "" else "") + "Voa"
			if extra != "":
				_texto(Vector2(x0, y + 20 * s), extra, 12, Color("#ffd870"), _f_forte, largura)
	else:
		# vários: retrato de cada tipo com a quantidade
		var contagem := {}
		var ordem: Array = []
		for x in selecao:
			if not contagem.has(x.tipo):
				ordem.append(x.tipo)
			contagem[x.tipo] = contagem.get(x.tipo, 0) + 1
		_texto(Vector2(r.position.x + 14 * s, r.position.y + 26 * s), "%d selecionados" % selecao.size(), 18, OURO, _f_titulo)
		var lado_m := 50.0 * s
		var x := r.position.x + 14 * s
		var y := r.position.y + 38 * s
		for t in ordem:
			if x + lado_m > r.end.x - 8 * s:
				break
			var rm := Rect2(x, y, lado_m, lado_m)
			_retrato(rm, t, jogador.faccao, jogador.cor)
			var rb := Rect2(Vector2(rm.end.x - 20 * s, rm.end.y - 15 * s), Vector2(22 * s, 16 * s))
			_caixa(rb, "contagem", Color(0, 0, 0, 0.75), Color(1, 1, 1, 0.2), 1, 4)
			_texto(rb.position + Vector2(0, 12 * s), str(contagem[t]), 11, Color.WHITE, _f_forte, rb.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			x += lado_m + 6 * s


# --- Cards das tropas (embaixo) --------------------------------------------------------

## Tropas do jogador por tipo, na ordem da facção (soldados antes, coletores no fim).
func _tropas_por_tipo() -> Array:
	var por_tipo := {}
	for u: Unidade in jogador.unidades:
		if not u.vivo or u.barco:
			continue
		if not por_tipo.has(u.tipo):
			por_tipo[u.tipo] = []
		(por_tipo[u.tipo] as Array).append(u)
	var ordem: Array = []
	var lista_fac := Dados.itens_aba(1, jogador.faccao)
	for t in lista_fac:
		if por_tipo.has(t) and not Dados.UNIDADES[t]["slot"] == "coletor":
			ordem.append(t)
	for t in por_tipo:
		if not t in ordem and Dados.UNIDADES[t]["slot"] != "coletor":
			ordem.append(t)
	for t in por_tipo:
		if not t in ordem:
			ordem.append(t)
	var res: Array = []
	for t in ordem:
		res.append({"tipo": t, "unidades": por_tipo[t]})
	return res


func _desenhar_tropas() -> void:
	var s := escala
	_r["tropas"] = []
	_r["tropas_area"] = Rect2()
	var grupos_t := _tropas_por_tipo()
	if grupos_t.is_empty():
		return
	var lat: Rect2 = _r["lateral"]
	var x_min: float = (_r["painel"] as Rect2).end.x + 14 * s
	var x_max := lat.position.x - 12 * s
	var n := grupos_t.size() + 1  # + card "Todas"
	var gap := 5.0 * s
	var larg := clampf((x_max - x_min - gap * (n - 1)) / n, 44.0 * s, 64.0 * s)
	var alt := 84.0 * s
	var cabem := maxi(1, int((x_max - x_min + gap) / (larg + gap)))
	n = mini(n, cabem)
	var total := n * larg + (n - 1) * gap
	var x := x_max - total
	var y := size.y - alt - 12 * s
	var area := Rect2(x - 6 * s, y - 20 * s, total + 12 * s, alt + 26 * s)
	_r["tropas_area"] = area
	_caixa(area, "tropas_fundo", Color(0.03, 0.035, 0.05, 0.72), Color(OURO_ESCURO, 0.5), 1, 8, 10)
	_texto(Vector2(area.position.x + 8 * s, area.position.y + 14 * s), "TROPAS", 10, Color(OURO, 0.85), _f_forte)
	_icone_gota(Vector2(area.end.x - 50 * s, area.position.y + 10 * s), 5 * s)
	_texto(Vector2(area.end.x - 42 * s, area.position.y + 14 * s), str(int(jogador.elixir)), 10, COR_ELIXIR, _f_forte)
	var cards: Array = []
	var sel_tipos := {}
	for e in selecao:
		if e is Unidade and e.jogador == jogador:
			sel_tipos[e.tipo] = true
	var dica_card := {}
	for i in n:
		var r := Rect2(x + i * (larg + gap), y, larg, alt)
		var sob := r.has_point(cursor)
		if i == 0:
			# card "Todas": todo o exército (sem coletores)
			var ex := 0
			for g: Dictionary in grupos_t:
				if Dados.UNIDADES[g["tipo"]]["slot"] != "coletor":
					ex += (g["unidades"] as Array).size()
			cards.append({"rect": r, "tipo": "#todas", "botao": Rect2()})
			_caixa(r, "card_todas_%s" % sob, Color(0.1, 0.09, 0.06, 0.95) if sob else Color(0.07, 0.075, 0.09, 0.95), OURO if sob else Color(OURO_ESCURO, 0.8), 2 if sob else 1, 6)
			_icone_espada(r.position + Vector2(larg * 0.5, alt * 0.36), larg * 0.26, Color("#e0a890"))
			_texto(Vector2(r.position.x, r.position.y + alt * 0.72), str(ex), 18, TINTA, _f_forte, larg, HORIZONTAL_ALIGNMENT_CENTER)
			_texto(Vector2(r.position.x, r.end.y - 7 * s), "Todas", 10, TINTA_FRACA, _f_forte, larg, HORIZONTAL_ALIGNMENT_CENTER)
			if sob:
				dica_card = {"r": r, "txt": "Todo o exército (Q)\nClique: selecionar  ·  duplo clique: ir até eles\nDepois, botão direito no mapa para mandar."}
			continue
		var g: Dictionary = grupos_t[i - 1]
		var t: String = g["tipo"]
		var us: Array = g["unidades"]
		var selecionado := sel_tipos.has(t)
		var nivel := jogador.nivel_elixir(t)
		var pode_mel := t in Dados.itens_aba(1, jogador.faccao) and nivel < Dados.ELIXIR_MAX_NIVEL
		var custo := Dados.custo_elixir(t, nivel)
		var rbot := Rect2(r.position.x + 3 * s, r.end.y - 19 * s, larg - 6 * s, 16 * s)
		cards.append({"rect": r, "tipo": t, "botao": rbot if pode_mel else Rect2()})
		var borda := jogador.cor.lightened(0.35) if selecionado else (OURO if sob else Color(1, 1, 1, 0.12))
		_caixa(r, "card_%s_%s" % [sob, selecionado], Color(jogador.cor.darkened(0.6), 0.95) if selecionado else (Color(0.11, 0.12, 0.15, 0.95) if sob else Color(0.065, 0.075, 0.095, 0.95)), borda, 2 if (sob or selecionado) else 1, 6)
		var rp := Rect2(r.position + Vector2(4 * s, 4 * s), Vector2(larg - 8 * s, alt - 32 * s))
		_retrato(rp, t, jogador.faccao, jogador.cor)
		# quantidade
		var txt_n := "×%d" % us.size()
		var ln := _f_forte.get_string_size(txt_n, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * s)).x + 8 * s
		var rn := Rect2(Vector2(rp.end.x - ln + 2 * s, rp.end.y - 15 * s), Vector2(ln, 16 * s))
		_caixa(rn, "card_qtd", Color(0, 0, 0, 0.8), Color(1, 1, 1, 0.2), 1, 4)
		_texto(rn.position + Vector2(0, 12 * s), txt_n, 12, Color.WHITE, _f_forte, rn.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		# vida média
		var soma := 0.0
		var parados := 0
		for u: Unidade in us:
			soma += u.hp / maxf(1.0, u.hp_max)
			if u.ordem == Unidade.Ordem.PARADO and u.guarnicao == null:
				parados += 1
		_barra(Rect2(r.position.x + 4 * s, rp.end.y + 2 * s, larg - 8 * s, 4 * s), soma / us.size())
		# estrelas de elixir + botão de melhorar
		var sob_b := pode_mel and rbot.has_point(cursor)
		var tem := jogador.elixir >= custo
		if pode_mel:
			_caixa(rbot, "card_bot_%s_%s" % [sob_b, tem], Color(0.3, 0.06, 0.26, 0.95) if sob_b else Color(0.12, 0.04, 0.12, 0.9), Color(COR_ELIXIR, 0.9 if (sob_b or tem) else 0.35), 1, 4)
		# 3 estrelas desenhadas: cheias = compradas
		var re := 4.2 * s
		var e0 := Vector2(rbot.position.x + 4 * s + re, rbot.get_center().y)
		var passo := re * 2.2
		if not pode_mel:
			e0.x = rbot.get_center().x - passo
		for k in Dados.ELIXIR_MAX_NIVEL:
			_estrela2d(e0 + Vector2(passo * k, 0), re, COR_ELIXIR if k < nivel else Color(0.45, 0.3, 0.45, 0.7))
		if pode_mel and larg >= 50 * s:
			_texto(Vector2(rbot.position.x, rbot.position.y + 12 * s), str(custo), 10, Color("#ffc8f4") if tem else Color("#a07a98"), _f_forte, rbot.size.x - 3 * s, HORIZONTAL_ALIGNMENT_RIGHT)
		if sob:
			var nome := Dados.nome(t, jogador.faccao)
			var linhas := "%s  ×%d" % [nome, us.size()] + ("  ·  %d parado%s" % [parados, "s" if parados > 1 else ""] if parados > 0 else "")
			linhas += "\nClique: selecionar  ·  Shift: somar  ·  duplo: ir até eles"
			if pode_mel:
				linhas += "\nBotão rosa: %s com %d de elixir (+%d%% vida e dano em todos)" % ["★".repeat(nivel + 1), custo, int(Dados.ELIXIR_BONUS * 100)]
			elif nivel >= Dados.ELIXIR_MAX_NIVEL:
				linhas += "\n★★★ máximo de elixir"
			dica_card = {"r": r, "txt": linhas}
	_r["tropas"] = cards
	if not dica_card.is_empty():
		var txt: String = dica_card["txt"]
		var rr: Rect2 = dica_card["r"]
		var larg_d := 0.0
		for l in txt.split("\n"):
			larg_d = maxf(larg_d, _f_normal.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * s)).x)
		larg_d += 22 * s
		var alt_d := txt.split("\n").size() * 17.0 * s + 12 * s
		var px := clampf(rr.position.x + rr.size.x * 0.5 - larg_d * 0.5, 8 * s, x_max - larg_d)
		var rd := Rect2(px, area.position.y - alt_d - 6 * s, larg_d, alt_d)
		_caixa(rd, "dica_card", Color(0.04, 0.05, 0.07, 0.96), Color(OURO_ESCURO, 0.7), 1, 6)
		var ly := rd.position.y + 20 * s
		var primeira := true
		for l in txt.split("\n"):
			_texto(Vector2(rd.position.x + 11 * s, ly), l, 13 if primeira else 12, OURO if primeira else Color("#d8dce4"), _f_forte if primeira else _f_normal)
			ly += 17 * s
			primeira = false


func _clique_tropas(p: Vector2, shift: bool, duplo: bool) -> void:
	for c: Dictionary in _r.get("tropas", []):
		if not (c["rect"] as Rect2).has_point(p):
			continue
		var t: String = c["tipo"]
		if (c["botao"] as Rect2).has_point(p):
			var erro := partida.cmd(jogador, ["elixir", t])
			if erro != "":
				avisar(erro)
			return
		var lista: Array = []
		if t == "#todas":
			_selecionar_exercito(false)
			lista = _unidades_sel()
		else:
			for u: Unidade in jogador.unidades:
				if u.vivo and u.tipo == t and u.a_bordo == null and u.guarnicao == null:
					lista.append(u)
			_selecionar(lista, shift)
		if duplo and not lista.is_empty():
			var soma := Vector3.ZERO
			for u: Unidade in lista:
				soma += u.global_position
			foco = soma / lista.size()
		return


func _desenhar_mensagens() -> void:
	var s := escala
	var x_ini := 0.0
	var r_tut: Rect2 = _r.get("tut_card", Rect2())
	if r_tut.size.x > 0.0:
		x_ini = r_tut.end.x + 8.0 * s
	var x_fim: float = _r.get("lateral", Rect2(size, Vector2.ZERO)).position.x if jogador else size.x
	var largura := maxf(200.0 * s, x_fim - x_ini)
	var y := 78.0 * s
	for m in mensagens:
		var a := clampf(m["t"], 0.0, 1.0)
		var cor: Color = m["cor"]
		var txt: String = m["texto"]
		var larg := _f_forte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * s)).x + 36 * s
		var r := Rect2(Vector2(x_ini + (largura - larg) * 0.5, y - 20 * s), Vector2(larg, 30 * s))
		camada.draw_style_box(_estilo("msg", Color(0.03, 0.035, 0.05, 0.82), Color(cor, 0.55), 1, 15), r)
		cor.a = a
		camada.modulate.a = 1.0
		_texto(Vector2(r.position.x, y), txt, 15, cor, _f_forte, larg, HORIZONTAL_ALIGNMENT_CENTER)
		y += 36.0 * s


func _desenhar_moldura_camera(mm: Rect2) -> void:
	var vista := Vector2(_r["lateral"].position.x, size.y)
	var cantos := [Vector2.ZERO, Vector2(vista.x, 0), vista, Vector2(0, vista.y)]
	var pts := PackedVector2Array()
	for p in cantos:
		var g := chao(p)
		pts.append(mm.position + Vector2(g.x / partida.mapa.largura, g.z / partida.mapa.altura) * mm.size)
	pts.append(pts[0])
	for i in pts.size():
		pts[i] = pts[i].clamp(mm.position, mm.end)
	camada.draw_polyline(pts, Color(1, 1, 1, 0.85), 1.4)


func _tempo_txt() -> String:
	var t := int(partida.tempo)
	return "%02d:%02d" % [t / 60, t % 60]


# --- Tutorial HUD -------------------------------------------------------------------------------

func _desenhar_tutorial() -> void:
	var est: Dictionary = partida.tutorial.estado_hud()
	_desenhar_destaque_tutorial(est.get("destaque", {}))
	var s := escala
	var larg := minf(395.0 * s, (_r["lateral"] as Rect2).position.x - 24.0 * s)
	var pad := 14.0 * s
	var inner := larg - pad * 2.0
	var tam_txt := int(12.5 * s)
	var tam_chk := int(12.0 * s)

	var desc: String = est["desc"]
	var cuidado: String = est["cuidado"]
	var itens: Array = est["itens"]

	var alt_desc := _f_normal.get_multiline_string_size(desc, HORIZONTAL_ALIGNMENT_LEFT, inner, tam_txt).y
	var alt_cuid := _f_normal.get_multiline_string_size(cuidado, HORIZONTAL_ALIGNMENT_LEFT, inner - 16.0 * s, tam_chk).y + 14.0 * s
	var alt_itens := 0.0
	for it: Dictionary in itens:
		var h := _f_forte.get_multiline_string_size(it["txt"], HORIZONTAL_ALIGNMENT_LEFT, inner - 22.0 * s, tam_chk).y
		alt_itens += maxf(18.0 * s, h) + 6.0 * s

	var alt_total := pad + 20.0 * s + 6.0 * s + 26.0 * s + 6.0 * s + alt_desc + 10.0 * s + alt_cuid + 10.0 * s + alt_itens + 36.0 * s + pad
	var y0: float = (_r["topo"] as Rect2).end.y + (42.0 * s if not _r.get("grupos", {}).is_empty() else 12.0 * s)
	var card := Rect2(12.0 * s, y0, larg, alt_total)
	_r["tut_card"] = card

	_caixa(card, "tut_card", Color(0.04, 0.052, 0.075, 0.94), OURO, 2, 10, 14)

	var x := card.position.x + pad
	var y := card.position.y + pad

	# Cabeçalho e barra de progresso
	var passo_n: int = est["passo"]
	var total_n: int = est["total"]
	_texto(Vector2(x, y + 12.0 * s), "TUTORIAL  ·  PASSO %d DE %d" % [passo_n, total_n], 11, OURO, _f_forte)
	var r_prog := Rect2(x, y + 18.0 * s, inner, 4.0 * s)
	_barra(r_prog, float(passo_n) / float(total_n), OURO)
	y += 28.0 * s

	# Título
	_texto(Vector2(x, y + 18.0 * s), est["titulo"], 20, Color("#fff2d0"), _f_titulo, inner)
	y += 28.0 * s

	# Descrição
	camada.draw_multiline_string(_f_normal, Vector2(x, y + tam_txt), desc, HORIZONTAL_ALIGNMENT_LEFT, inner, tam_txt, -1, Color("#d8dde6"))
	y += alt_desc + 10.0 * s

	# Caixa de Cuidado
	var r_cuid := Rect2(x, y, inner, alt_cuid)
	_caixa(r_cuid, "tut_cuid", Color(0.18, 0.11, 0.04, 0.92), Color("#e9a84a", 0.75), 1, 6)
	camada.draw_multiline_string(_f_normal, Vector2(x + 8.0 * s, y + 7.0 * s + tam_chk), cuidado, HORIZONTAL_ALIGNMENT_LEFT, inner - 16.0 * s, tam_chk, -1, Color("#ffe2a8"))
	y += alt_cuid + 10.0 * s

	# Checklist
	for it: Dictionary in itens:
		var ok: bool = it["ok"]
		var h := _f_forte.get_multiline_string_size(it["txt"], HORIZONTAL_ALIGNMENT_LEFT, inner - 22.0 * s, tam_chk).y
		var cy := y + 8.0 * s
		if ok:
			camada.draw_circle(Vector2(x + 7.0 * s, cy), 6.5 * s, Color("#3f9a4a"))
			_texto(Vector2(x + 2.0 * s, cy + 4.5 * s), "✓", 11, Color.WHITE, _f_forte, 11.0 * s, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			camada.draw_arc(Vector2(x + 7.0 * s, cy), 6.0 * s, 0, TAU, 16, OURO, 1.5 * s)
		camada.draw_multiline_string(_f_forte, Vector2(x + 20.0 * s, y + tam_chk), it["txt"], HORIZONTAL_ALIGNMENT_LEFT, inner - 22.0 * s, tam_chk, -1,
			Color("#9fe8a8") if ok else TINTA)
		y += maxf(18.0 * s, h) + 6.0 * s

	# Botões do rodapé
	y = card.end.y - pad - 28.0 * s
	var tem_alvo: bool = est.get("tem_alvo", false)
	var bw := (inner - 8.0 * s) * 0.5
	if tem_alvo:
		var r_ir := Rect2(x, y, bw, 28.0 * s)
		_r["tut_ir"] = r_ir
		var sob_ir := r_ir.has_point(cursor)
		_caixa(r_ir, "tut_ir_%s" % sob_ir, Color(0.14, 0.17, 0.22, 0.95) if sob_ir else Color(0.09, 0.11, 0.15, 0.95), OURO if sob_ir else Color(OURO_ESCURO, 0.8), 1, 6)
		_texto(Vector2(r_ir.position.x, r_ir.position.y + 19.0 * s), "Ir ao alvo", 12, Color("#ffe8b0") if sob_ir else TINTA, _f_forte, r_ir.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_r["tut_ir"] = Rect2()

	var r_pular := Rect2(x + (bw + 8.0 * s if tem_alvo else 0.0), y, bw if tem_alvo else inner, 28.0 * s)
	_r["tut_pular"] = r_pular
	var sob_p := r_pular.has_point(cursor)
	_caixa(r_pular, "tut_pular_%s" % sob_p, Color(0.14, 0.15, 0.19, 0.95) if sob_p else Color(0.08, 0.09, 0.12, 0.9), OURO if sob_p else Color(1, 1, 1, 0.16), 1, 6)
	_texto(Vector2(r_pular.position.x, r_pular.position.y + 19.0 * s), "Pular passo", 12, Color.WHITE if sob_p else TINTA_FRACA, _f_forte, r_pular.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _desenhar_destaque_tutorial(d: Dictionary) -> void:
	if d.is_empty():
		return
	var r := Rect2()
	if d.has("aba"):
		var alvo_aba: int = d["aba"]
		if aba != alvo_aba:
			var abas: Array = _r.get("abas", [])
			if alvo_aba >= 0 and alvo_aba < abas.size():
				r = abas[alvo_aba]
		elif d.has("item"):
			var idx := _itens().find(String(d["item"]))
			var rects: Array = _r.get("itens", [])
			if idx >= 0 and idx < rects.size():
				r = rects[idx]
	elif d.get("poder", false):
		r = _r.get("poder", Rect2())
	elif d.get("card_todas", false):
		var cards_t: Array = _r.get("tropas", [])
		if not cards_t.is_empty():
			r = cards_t[0].get("rect", Rect2())
	elif d.get("tropas", false):
		r = _r.get("tropas_area", Rect2())
	elif d.get("acao_demolir", false):
		var acoes_d: Array = _r.get("acoes", [])
		if not acoes_d.is_empty():
			r = acoes_d[acoes_d.size() - 1]
	elif d.has("acao"):
		var acoes: Array = _r.get("acoes", [])
		var ia: int = d["acao"]
		if ia >= 0 and ia < acoes.size():
			r = acoes[ia]
	if r.size.x <= 1.0 or r.size.y <= 1.0:
		return
	var pulso := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	var borda := r.grow((2.0 + 3.0 * pulso) * escala)
	camada.draw_rect(borda, Color(1.0, 0.85, 0.35, 0.45 + 0.55 * pulso), false, 3.0 * escala)
	camada.draw_rect(r, Color(1.0, 0.88, 0.45, 0.08 + 0.1 * pulso))
