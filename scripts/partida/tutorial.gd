class_name Tutorial
extends RefCounted
## Tutorial interativo completo (11 passos) com planta de base pré-determinada:
##   1. Câmera e seleção com o mouse (clique simples, caixa arrastada, clique duplo)
##   2. Movendo soldados e ordens com botão direito (chão, alvos, F, H)
##   3. Economia básica e população (Fazenda na lateral + Carroça + ociosos E)
##   4. Quartel e produção militar antes de evoluir
##   5. Comandando o exército: Cards de Tropas ("Todas"), Q, grupos (Ctrl+1), formação (K) e Atacar-Mover (R)
##   6. Ataque simulado: como se defender no gargalo
##   7. Quando fazer muralhas: fechando o gargalo com 6 Paliçadas + 1 Portão
##   8. Defesas da base: Torre de Flechas atrás do muro, Guarnição e Estacas
##   9. Remover construções (Demolir / Delete) e Extração de Ouro (Depósito, Extrator e Canos)
##  10. Evoluindo a base com segurança (Ferraria na retaguarda, Muralha de pedra e ramo da Torre)
##  11. Teste final: defesa contra ataque pesado com Bombardeiro e Poder Global (T)

const SEMENTE_TUTORIAL := 42
const TOTAL_PASSOS := 11

# Planta organizada da base (Fortaleza 4x4 em (12,79), Mina Infinita 3x3 em (12,72), 2ª Mina Leste 3x3 em (21,81)).
const SLOT_FAZENDA := Vector2i(8, 80)       # 2x2: lateral oeste protegida
const SLOT_QUARTEL := Vector2i(17, 74)      # 3x3: meio-frente, estende alcance até a entrada
const SLOT_PORTAO := Vector2i(15, 67)       # 1x1: centro do gargalo norte
const SLOTS_MURALHA: Array[Vector2i] = [    # 6x 1x1: fecham de uma mata à outra
	Vector2i(12, 67), Vector2i(13, 67), Vector2i(14, 67),
	Vector2i(16, 67), Vector2i(17, 67), Vector2i(18, 67),
]
const SLOT_TORRE := Vector2i(16, 69)        # 2x2: atrás da muralha, ao lado do corredor do portão
const SLOTS_ESTACAS: Array[Vector2i] = [    # 3x 1x1: na frente do portão
	Vector2i(14, 66), Vector2i(15, 66), Vector2i(16, 66),
]
const SLOT_OBSTACULO := Vector2i(19, 81)    # 1x1: Torre de Vigia antiga mal colocada (para ensinar Demolir)
const SLOT_DEPOSITO := Vector2i(9, 72)      # 2x2: ao lado da Mina Infinita (encurta entrega e libera Extrator/Canos)
const SLOT_EXTRATOR := Vector2i(19, 81)     # 2x2: colado na 2ª Mina Leste (ocupa 19..20, 81..82)
const SLOTS_CANOS: Array[Vector2i] = [      # 3x 1x1: ligam o Extrator direto à Fortaleza (12..15, 79..82)
	Vector2i(16, 81), Vector2i(17, 81), Vector2i(18, 81),
]
const SLOT_FERRARIA := Vector2i(13, 85)     # 2x2: retaguarda sul atrás da Fortaleza

var partida: Partida
var jogador: Jogador
var inimigo: Jogador
var area: AreaJogador

var passo := 0
var concluido := false
var tempo_passo := 0.0

var pos_frente := Vector3(15.5, 0.0, 66.5)
var pos_spawn := Vector3(15.5, 0.0, 48.5)

var _foco_inicial := Vector3.ZERO
var _zoom_inicial := 24.0
var _camera_moveu := false
var _selecionou_um := false
var _selecionou_varios := false
var _tropas_moveram := false
var _coletores_iniciais := 4
var _selecionou_exercito := false
var _trocou_formacao := false
var _usou_atacar_mover := false
var _obstaculo: Estrutura = null
var _onda_atual: Array = []
var _onda_lancada := false
var _espera_avanco := -1.0
var _t_softlock := 0.0
var _t_pulso := 0.0

# Marcador circular (usado para soldados / movimento / alertas)
var _marcador: Node3D
var _anel_marcador: MeshInstance3D
var _rotulo_marcador: Label3D

# Demarcação 3D dos lotes de construção no chão ("planta da base")
var _lotes_no: Node3D
var _malha_lotes: MeshInstance3D
var _rotulos_lotes: Array[Label3D] = []
var _ponto_alvo := Vector3.INF


func _init(p: Partida) -> void:
	partida = p
	jogador = p.jogadores[0]
	inimigo = p.jogadores[1] if p.jogadores.size() > 1 else null
	area = p.areas[0] as AreaJogador
	if inimigo:
		for u: Unidade in inimigo.unidades.duplicate():
			u.vivo = false
			p.unidades.erase(u)
			inimigo.unidades.erase(u)
			u.queue_free()
		for e: Estrutura in inimigo.estruturas.duplicate():
			p.remover_sem_destrocos(e)
	jogador.ouro = 700
	jogador.t_poder = 150.0
	_coletores_iniciais = jogador.contar(_tipo_coletor())
	pos_frente = Mapa.centro_celula(Vector2i(15, 66))
	pos_spawn = Mapa.centro_celula(partida.mapa.livre_mais_proxima(Vector2i(15, 48), 1, 8))
	# Estrutura antiga mal posicionada bloqueando a 2ª Mina Leste (para ensinar a remover construções no Passo 9).
	if partida.mapa.area_livre(SLOT_OBSTACULO, Vector2i.ONE):
		_obstaculo = partida.criar_estrutura("torre_vigia", jogador, SLOT_OBSTACULO, true)
		_obstaculo.set_meta("demolir_tutorial", true)
	_criar_marcador()
	_criar_visual_lotes()
	_foco_inicial = area.foco
	_zoom_inicial = area.zoom
	_entrar_passo(0)


## Chamado antes de `mapa.construir_visual()`: molda uma clareira plana para a
## base e fecha os flancos com bosques 3D reais, criando uma garganta natural de
## 7 células em z=67 (x=12..18).
static func preparar_mapa(m: Mapa) -> void:
	var b0 := m.bases[0]
	var nv: int = m.nivel[b0.y * m.largura + b0.x]
	var h_base := nv * Mapa.ALTURA_NIVEL
	var protegidos: Array[Rect2i] = [Rect2i(b0 - Vector2i(2, 2), Vector2i(4, 4))]
	for mg: Array in m.minas_geradas:
		var cm: Vector2i = mg[0]
		protegidos.append(Rect2i(cm - Vector2i.ONE, Vector2i(3, 3)))

	var eh_protegido := func(c: Vector2i) -> bool:
		for r in protegidos:
			if r.has_point(c):
				return true
		return false

	# 1) Clareira plana interna da base (z=68..89, x=6..24) e corredor norte de aproximação (z=52..67, x=12..18).
	for z in range(52, 90):
		for x in range(6, 25):
			var c := Vector2i(x, z)
			if not m.dentro(c) or eh_protegido.call(c):
				continue
			var dentro_base := z >= 68 and x >= 6 and x <= 24
			var corredor := z < 68 and x >= 12 and x <= 18
			var idx := z * m.largura + x
			if (dentro_base or corredor) and m.nivel[idx] == nv:
				m.terreno[idx] = Mapa.Terreno.GRAMA
				m.caminhavel[idx] = 1
				m.alt[idx] = h_base

	# 2) Bosque oeste: fecha de x=0 até x=11 na altura da muralha (z=64..69), encostando em (12, 67).
	for z in range(63, 71):
		for x in range(0, 12):
			var c := Vector2i(x, z)
			if not m.dentro(c) or eh_protegido.call(c):
				continue
			var borda := (z == 63 or z == 70) and ((x + z) % 2 == 0 and x < 11)
			var idx := z * m.largura + x
			if not borda and m.nivel[idx] == nv:
				m.terreno[idx] = Mapa.Terreno.ARVORE
				m.caminhavel[idx] = 0
				m.estrada[idx] = 0

	# 3) Bosque leste: encosta em (18, 67) a partir de x=19 e fecha o flanco leste até o sul.
	for z in range(63, m.altura):
		var x_ini := 19
		if z >= 70 and z <= 77:
			x_ini = 22
		elif z >= 78:
			x_ini = 25
		for x in range(x_ini, mini(m.largura, x_ini + 9)):
			var c := Vector2i(x, z)
			if not m.dentro(c) or eh_protegido.call(c):
				continue
			if z == 63 and (x + z) % 2 == 0 and x > 19:
				continue
			var idx := z * m.largura + x
			if m.terreno[idx] in [Mapa.Terreno.GRAMA, Mapa.Terreno.ARVORE, Mapa.Terreno.RAMPA]:
				m.terreno[idx] = Mapa.Terreno.ARVORE
				m.caminhavel[idx] = 0
				m.estrada[idx] = 0

	m._espalhar_enfeites()


func _criar_marcador() -> void:
	_marcador = Node3D.new()
	_marcador.name = "MarcadorTutorial"
	partida.mundo.add_child(_marcador)
	_anel_marcador = Efeitos.criar_anel(3.8, Color("#ffd870"), 0.85, 1)
	_marcador.add_child(_anel_marcador)
	_rotulo_marcador = _novo_rotulo(Color("#ffe8a0"))
	_rotulo_marcador.position = Vector3(0, 2.3, 0)
	_marcador.add_child(_rotulo_marcador)
	_marcador.visible = false


func _criar_visual_lotes() -> void:
	_lotes_no = Node3D.new()
	_lotes_no.name = "LotesTutorial"
	partida.mundo.add_child(_lotes_no)
	_malha_lotes = MeshInstance3D.new()
	_malha_lotes.mesh = ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_malha_lotes.material_override = mat
	_malha_lotes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lotes_no.add_child(_malha_lotes)
	for i in 5:
		var l := _novo_rotulo(Color("#ffe8a0"))
		l.visible = false
		_lotes_no.add_child(l)
		_rotulos_lotes.append(l)


func _novo_rotulo(cor: Color) -> Label3D:
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 40
	l.pixel_size = 0.0082
	l.outline_size = 12
	l.modulate = cor
	l.outline_modulate = Color(0.06, 0.04, 0.02, 0.94)
	l.font = Efeitos.FONTE_TEXTO
	return l


func _definir_marcador(pos: Vector3, texto: String, diametro := 3.8, cor := Color("#ffd870")) -> void:
	if pos == Vector3.INF:
		_marcador.visible = false
		return
	_marcador.visible = true
	_marcador.global_position = Vector3(pos.x, Mapa.altura_em(pos) + 0.05, pos.z)
	_anel_marcador.scale = Vector3(diametro, 1.0, diametro)
	_anel_marcador.set_instance_shader_parameter("cor", Color(cor.r, cor.g, cor.b, 0.85))
	_rotulo_marcador.text = texto
	_rotulo_marcador.modulate = cor.lightened(0.25)


func _focar_suave(pos: Vector3) -> void:
	if area == null or pos == Vector3.INF:
		return
	var destino := Vector3(pos.x, area.foco.y, pos.z)
	partida.create_tween().tween_property(area, "foco", destino, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _centro_soldados_iniciais() -> Vector3:
	var soma := Vector3.ZERO
	var n := 0
	for u: Unidade in jogador.unidades:
		if u.vivo and not u.eh_coletor():
			soma += u.global_position
			n += 1
	if n > 0:
		return soma / float(n)
	return jogador.fortaleza().global_position if jogador.fortaleza() else pos_frente


# --- Regras de construção e demolição nos lotes pré-determinados --------------

func motivo_nao_construir(tipo: String, celula: Vector2i) -> String:
	match tipo:
		"fazenda":
			if passo < 2:
				return "Aguarde o passo de Economia para construir a Fazenda"
			if celula != SLOT_FAZENDA:
				return "Construa a Fazenda no quadrado dourado à esquerda da Fortaleza"
			return ""
		"quartel":
			if passo < 3:
				return "Aguarde o passo de Produção Militar para construir o Quartel"
			if celula != SLOT_QUARTEL:
				return "Construa o Quartel no quadrado dourado demarcado"
			return ""
		"palicada", "muralha":
			if passo < 6:
				return "Aguarde o passo de Muralhas para fechar a entrada"
			if not (celula in SLOTS_MURALHA):
				if celula == SLOT_PORTAO:
					return "Deixe este quadrado central livre para o Portão!"
				return "Construa a muralha nos quadrados dourados da entrada"
			return ""
		"portao":
			if passo < 6:
				return "Aguarde o passo de Muralhas para colocar o Portão"
			if celula != SLOT_PORTAO:
				return "Coloque o Portão no quadrado azul no meio da muralha"
			return ""
		"torre_flechas":
			if passo < 7:
				return "Aguarde o passo de Defesas para erguer a Torre"
			if celula != SLOT_TORRE:
				return "Construa a Torre de Flechas no quadrado dourado atrás da muralha"
			return ""
		"estacas":
			if passo < 7:
				return "Aguarde o passo de Defesas para colocar as Estacas"
			if not (celula in SLOTS_ESTACAS):
				return "Coloque as Estacas nos 3 quadrados marcados em frente ao Portão"
			return ""
		"deposito":
			if passo < 8:
				return "Aguarde o passo de Extração de Ouro para construir o Depósito"
			if celula != SLOT_DEPOSITO:
				return "Construa o Depósito no quadrado dourado ao lado da Mina Infinita"
			return ""
		"extrator":
			if passo < 8:
				return "Aguarde o passo de Extração de Ouro para construir o Extrator"
			if _obstaculo_vivo():
				return "Primeiro remova a Torre de Vigia antiga (Delete ou botão Demolir)"
			if celula != SLOT_EXTRATOR:
				return "Construa o Extrator no quadrado dourado colado na Mina Leste"
			return ""
		"cano":
			if passo < 8:
				return "Aguarde o passo de Extração de Ouro para instalar os Canos"
			if not (celula in SLOTS_CANOS):
				return "Instale os Canos de Ouro nos 3 quadrados entre a Fortaleza e o Extrator"
			return ""
		"ferraria":
			if passo < 9:
				return "Aguarde o passo de Evolução para construir a Ferraria"
			if celula != SLOT_FERRARIA:
				return "Construa a Ferraria no quadrado protegido atrás da Fortaleza"
			return ""
	return "No tutorial, construa apenas o prédio pedido no passo atual"


## Permite demolir apenas a construção mal posicionada do Passo 9, protegendo os prédios certos.
func motivo_nao_demolir(e: Estrutura) -> String:
	if e.has_meta("demolir_tutorial"):
		if passo < 8:
			return "Aguarde o passo de Remover Construções para demolir esta torre antiga"
		return ""
	return "Este prédio já está no local ideal da base organizada!"


## Snap magnético para lotes únicos (2x2, 3x3 e Portão).
func ajustar_celula_construcao(tipo: String, chao_pos: Vector3, celula_atual: Vector2i) -> Vector2i:
	var alvo := Vector2i(-999, -999)
	match tipo:
		"fazenda": alvo = SLOT_FAZENDA
		"quartel": alvo = SLOT_QUARTEL
		"portao": alvo = SLOT_PORTAO
		"torre_flechas": alvo = SLOT_TORRE
		"deposito": alvo = SLOT_DEPOSITO
		"extrator": alvo = SLOT_EXTRATOR
		"ferraria": alvo = SLOT_FERRARIA
	if alvo.x < 0:
		return celula_atual
	var tam: Vector2i = Dados.ESTRUTURAS[tipo]["tam"]
	var centro := Vector2(alvo) + Vector2(tam) * 0.5
	var p := Vector2(chao_pos.x, chao_pos.z)
	if absf(p.x - centro.x) <= tam.x * 0.5 + 1.1 and absf(p.y - centro.y) <= tam.y * 0.5 + 1.1:
		return alvo
	return celula_atual


# --- Consultas dos lotes ------------------------------------------------------

func _obstaculo_vivo() -> bool:
	return _obstaculo != null and is_instance_valid(_obstaculo) and _obstaculo.vivo


func _estrutura_em(celula: Vector2i, tipos: Array) -> Estrutura:
	var o = partida.mapa.ocupante.get(celula)
	if o is Estrutura and is_instance_valid(o) and (o as Estrutura).vivo and (o as Estrutura).jogador == jogador:
		if tipos.is_empty() or (o as Estrutura).tipo in tipos:
			return o as Estrutura
	return null


func _tem_lote(celula: Vector2i, tipos: Array, precisa_pronta := false) -> bool:
	var e := _estrutura_em(celula, tipos)
	return e != null and (e.construida or not precisa_pronta)


func _muralhas_nos_lotes() -> int:
	var n := 0
	for c in SLOTS_MURALHA:
		if _tem_lote(c, ["palicada", "muralha", "muralha_reforcada"]):
			n += 1
	return n


func _muralhas_pedra_nos_lotes() -> int:
	var n := 0
	for c in SLOTS_MURALHA:
		if _tem_lote(c, ["muralha", "muralha_reforcada"]):
			n += 1
	return n


func _estacas_nos_lotes() -> int:
	var n := 0
	for c in SLOTS_ESTACAS:
		if _tem_lote(c, ["estacas"]):
			n += 1
	return n


func _canos_nos_lotes(so_prontos := true) -> int:
	var n := 0
	for c in SLOTS_CANOS:
		if _tem_lote(c, ["cano"], so_prontos):
			n += 1
	return n


func _extrator_lote() -> Estrutura:
	return _estrutura_em(SLOT_EXTRATOR, ["extrator"])


func _torre_lote() -> Estrutura:
	return _estrutura_em(SLOT_TORRE, ["torre_flechas"])


# --- Renderização 3D dos lotes demarcados no chão -----------------------------

func _atualizar_visual_lotes() -> void:
	var im := _malha_lotes.mesh as ImmediateMesh
	im.clear_surfaces()
	for l in _rotulos_lotes:
		l.visible = false
	if concluido or partida.terminou:
		return

	var caixas: Array = []   # [celula, tam, cor_base]
	var rotulos: Array = []  # [pos_mundo, texto, cor]

	var cor_ouro := Color("#ffd870")
	var cor_portao := Color("#5ad8ff")
	var cor_estaca := Color("#ff9a4a")
	var cor_perigo := Color("#ff6a5a")

	match passo:
		2:
			if not _tem_lote(SLOT_FAZENDA, ["fazenda"]):
				caixas.append([SLOT_FAZENDA, Vector2i(2, 2), cor_ouro])
				rotulos.append([_centro_lote(SLOT_FAZENDA, Vector2i(2, 2)), "Construa a Fazenda aqui (2×2)", cor_ouro])
		3:
			if not _tem_lote(SLOT_QUARTEL, ["quartel"]):
				caixas.append([SLOT_QUARTEL, Vector2i(3, 3), cor_ouro])
				rotulos.append([_centro_lote(SLOT_QUARTEL, Vector2i(3, 3)), "Construa o Quartel aqui (3×3)", cor_ouro])
		6:
			var faltam_muros := 0
			for c in SLOTS_MURALHA:
				if not _tem_lote(c, ["palicada", "muralha", "muralha_reforcada"]):
					caixas.append([c, Vector2i.ONE, cor_ouro])
					faltam_muros += 1
			if faltam_muros > 0:
				rotulos.append([Mapa.centro_celula(Vector2i(13, 67)) + Vector3(0, 0.5, 0), "Arraste Paliçadas (%d/6)" % (6 - faltam_muros), cor_ouro])
			if not _tem_lote(SLOT_PORTAO, ["portao"]):
				caixas.append([SLOT_PORTAO, Vector2i.ONE, cor_portao])
				rotulos.append([Mapa.centro_celula(SLOT_PORTAO), "Portão aqui", cor_portao])
		7:
			var t := _torre_lote()
			if t == null:
				caixas.append([SLOT_TORRE, Vector2i(2, 2), cor_ouro])
				rotulos.append([_centro_lote(SLOT_TORRE, Vector2i(2, 2)), "Torre de Flechas (2×2)", cor_ouro])
			elif t.construida and t.guarnicao.is_empty():
				rotulos.append([_centro_lote(SLOT_TORRE, Vector2i(2, 2)) + Vector3(0, 1.8, 0), "Clique direito com 1 Arqueiro", cor_portao])
			var faltam_est := 0
			for c in SLOTS_ESTACAS:
				if not _tem_lote(c, ["estacas"]):
					caixas.append([c, Vector2i.ONE, cor_estaca])
					faltam_est += 1
			if faltam_est > 0:
				rotulos.append([Mapa.centro_celula(Vector2i(15, 66)), "Estacas (%d/3)" % (3 - faltam_est), cor_estaca])
		8:
			if _obstaculo_vivo():
				caixas.append([SLOT_OBSTACULO, Vector2i.ONE, cor_perigo])
				rotulos.append([Mapa.centro_celula(SLOT_OBSTACULO) + Vector3(0, 1.3, 0), "Clique e remova (%s)" % _ctl("Delete", "Demolir"), cor_perigo])
			elif not _tem_lote(SLOT_DEPOSITO, ["deposito"]):
				caixas.append([SLOT_DEPOSITO, Vector2i(2, 2), cor_ouro])
				rotulos.append([_centro_lote(SLOT_DEPOSITO, Vector2i(2, 2)), "Depósito aqui (2×2)", cor_ouro])
			elif _tem_lote(SLOT_DEPOSITO, ["deposito"], true):
				if _extrator_lote() == null:
					caixas.append([SLOT_EXTRATOR, Vector2i(2, 2), cor_ouro])
					rotulos.append([_centro_lote(SLOT_EXTRATOR, Vector2i(2, 2)), "Extrator de Ouro (2×2)", cor_ouro])
				var faltam_canos := 0
				for c in SLOTS_CANOS:
					if not _tem_lote(c, ["cano"]):
						caixas.append([c, Vector2i.ONE, cor_portao])
						faltam_canos += 1
				if faltam_canos > 0:
					rotulos.append([Mapa.centro_celula(Vector2i(17, 81)) + Vector3(0, 0.3, 0), "Arraste Canos (%d/3)" % (3 - faltam_canos), cor_portao])
		9:
			if not _tem_lote(SLOT_FERRARIA, ["ferraria"]):
				caixas.append([SLOT_FERRARIA, Vector2i(2, 2), cor_ouro])
				rotulos.append([_centro_lote(SLOT_FERRARIA, Vector2i(2, 2)), "Ferraria protegida aqui (2×2)", cor_ouro])
			elif jogador.tem_predio("ferraria"):
				if _muralhas_pedra_nos_lotes() < 2:
					for c in [Vector2i(14, 67), Vector2i(16, 67)]:
						if _tem_lote(c, ["palicada"]):
							caixas.append([c, Vector2i.ONE, cor_portao])
					rotulos.append([Mapa.centro_celula(Vector2i(15, 67)) + Vector3(0, 0.8, 0), "Selecione Paliçadas e evolua (U)", cor_portao])
				var t2 := _torre_lote()
				if t2 != null and t2.ramo == "":
					caixas.append([SLOT_TORRE, Vector2i(2, 2), cor_ouro])
					rotulos.append([_centro_lote(SLOT_TORRE, Vector2i(2, 2)) + Vector3(0, 2.0, 0), "Melhore a Torre (U ou I)", cor_ouro])

	var pulso := 0.5 + 0.5 * sin(_t_pulso * 4.5)
	if not caixas.is_empty():
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for item: Array in caixas:
			_desenhar_lote_3d(im, item[0], item[1], item[2], pulso)
		im.surface_end()

	for i in mini(rotulos.size(), _rotulos_lotes.size()):
		var rl := _rotulos_lotes[i]
		var info_r: Array = rotulos[i]
		var p: Vector3 = info_r[0]
		rl.visible = true
		rl.global_position = p + Vector3(0, 1.55 + 0.14 * sin(_t_pulso * 3.2 + float(i)), 0)
		rl.text = info_r[1]
		rl.modulate = (info_r[2] as Color).lightened(0.25)


func _centro_lote(c: Vector2i, tam: Vector2i) -> Vector3:
	return Vector3(c.x + tam.x * 0.5, Mapa.altura_celula(c), c.y + tam.y * 0.5)


func _desenhar_lote_3d(im: ImmediateMesh, c: Vector2i, tam: Vector2i, cor: Color, pulso: float) -> void:
	var y := Mapa.altura_celula(c) + 0.05
	var m := 0.05
	var x0 := float(c.x) + m
	var z0 := float(c.y) + m
	var x1 := float(c.x + tam.x) - m
	var z1 := float(c.y + tam.y) - m
	var esp := 0.12

	var cor_fundo := Color(cor.r, cor.g, cor.b, 0.14 + 0.10 * pulso)
	_quad_chao(im, x0 + esp, z0 + esp, x1 - esp, z1 - esp, y, cor_fundo)

	var cor_borda := Color(cor.r, cor.g, cor.b, 0.72 + 0.26 * pulso)
	_quad_chao(im, x0, z0, x1, z0 + esp, y + 0.005, cor_borda)
	_quad_chao(im, x0, z1 - esp, x1, z1, y + 0.005, cor_borda)
	_quad_chao(im, x0, z0 + esp, x0 + esp, z1 - esp, y + 0.005, cor_borda)
	_quad_chao(im, x1 - esp, z0 + esp, x1, z1 - esp, y + 0.005, cor_borda)


func _quad_chao(im: ImmediateMesh, x0: float, z0: float, x1: float, z1: float, y: float, cor: Color) -> void:
	if x1 <= x0 or z1 <= z0:
		return
	var p0 := Vector3(x0, y, z0)
	var p1 := Vector3(x1, y, z0)
	var p2 := Vector3(x1, y, z1)
	var p3 := Vector3(x0, y, z1)
	for v in [p0, p1, p2, p0, p2, p3]:
		im.surface_set_color(cor)
		im.surface_add_vertex(v)


# --- Helpers de facção e controle ---------------------------------------------

func _tipo_coletor() -> String:
	return Dados.FACCOES[jogador.faccao]["unidades"][0]


func _tipo_basico() -> String:
	return Dados.FACCOES[jogador.faccao]["unidades"][1]


func _tipo_distancia() -> String:
	return Dados.FACCOES[jogador.faccao]["unidades"][2]


func _usa_controle() -> bool:
	return jogador != null and jogador.dispositivo >= 0


func _ctl(teclado: String, controle: String) -> String:
	return controle if _usa_controle() else teclado


# --- Ciclo principal ----------------------------------------------------------

func processar(dt: float) -> void:
	if concluido or partida.terminou:
		return
	tempo_passo += dt
	_t_pulso += dt
	if _marcador and _marcador.visible:
		var pulso := 1.0 + 0.1 * sin(_t_pulso * 4.5)
		_rotulo_marcador.position.y = 2.2 + 0.18 * sin(_t_pulso * 3.0)
		_marcador.scale = Vector3(pulso, 1.0, pulso)
	_atualizar_visual_lotes()

	if _espera_avanco > 0.0:
		_espera_avanco -= dt
		if _espera_avanco <= 0.0:
			_avancar()
		return

	_proteger_softlock(dt)
	_verificar_passo()


func _entrar_passo(idx: int) -> void:
	passo = idx
	tempo_passo = 0.0
	_onda_lancada = false
	_onda_atual.clear()
	_espera_avanco = -1.0
	if area:
		area.mensagens.clear()

	match passo:
		0:
			_foco_inicial = area.foco
			_zoom_inicial = area.zoom
			var cs := _centro_soldados_iniciais()
			_ponto_alvo = cs
			_definir_marcador(cs, "Clique esquerdo ou arraste caixa nos soldados", 3.2, Color("#6ad8ff"))
			jogador.avisar("Passo 1: aprenda a mover a câmera e selecionar soldados com o mouse.", Color("#ffd870"))
		1:
			_ponto_alvo = pos_frente
			_definir_marcador(pos_frente, "Clique com o BOTÃO DIREITO aqui", 3.8, Color("#ffd870"))
			jogador.avisar("Passo 2: com os soldados selecionados, clique com o botão direito na entrada norte.", Color("#ffd870"))
		2:
			_definir_marcador(Vector3.INF, "")
			_ponto_alvo = _centro_lote(SLOT_FAZENDA, Vector2i(2, 2))
			_focar_suave(_ponto_alvo)
			jogador.avisar("Passo 3: construa a Fazenda no lote à esquerda da Fortaleza e treine +1 Carroça.", Color("#ffd870"))
		3:
			_definir_marcador(Vector3.INF, "")
			_ponto_alvo = _centro_lote(SLOT_QUARTEL, Vector2i(3, 3))
			_focar_suave(_ponto_alvo)
			jogador.avisar("Passo 4: erga o Quartel no lote demarcado e treine Lanceiros e Arqueiros.", Color("#ffd870"))
		4:
			_selecionou_exercito = false
			_trocou_formacao = false
			_usou_atacar_mover = false
			_ponto_alvo = pos_frente
			_definir_marcador(pos_frente, "Aperte R e clique esquerdo aqui", 3.8, Color("#ff8a5a"))
			_focar_suave(pos_frente)
			jogador.avisar("Passo 5: selecione todo o exército pelo card 'Todas' embaixo (ou Q), teste Formação (K) e Atacar-Mover (R).", Color("#ffd870"))
		5:
			_ponto_alvo = pos_frente
			_definir_marcador(pos_frente, "Defenda a entrada da base!", 4.5, Color("#ff7a5a"))
			_focar_suave(pos_frente)
			_lancar_onda_1()
		6:
			_definir_marcador(Vector3.INF, "")
			_ponto_alvo = Mapa.centro_celula(SLOT_PORTAO)
			_focar_suave(_ponto_alvo)
			jogador.avisar("Passo 7: feche a garganta entre as matas com 6 Paliçadas e 1 Portão no centro!", Color("#ffd870"))
		7:
			_definir_marcador(Vector3.INF, "")
			_ponto_alvo = _centro_lote(SLOT_TORRE, Vector2i(2, 2))
			_focar_suave(_ponto_alvo)
			jogador.avisar("Passo 8: construa a Torre atrás da muralha, suba 1 Arqueiro nela e ponha Estacas no portão.", Color("#ffd870"))
		8:
			_definir_marcador(Vector3.INF, "")
			_ponto_alvo = Mapa.centro_celula(SLOT_OBSTACULO) if _obstaculo_vivo() else _centro_lote(SLOT_DEPOSITO, Vector2i(2, 2))
			_focar_suave(_ponto_alvo)
			jogador.avisar("Passo 9: remova a Torre de Vigia antiga na mina leste, faça o Depósito e ligue o Extrator com Canos!", Color("#ffd870"))
		9:
			_definir_marcador(Vector3.INF, "")
			_ponto_alvo = _centro_lote(SLOT_FERRARIA, Vector2i(2, 2))
			_focar_suave(_ponto_alvo)
			jogador.avisar("Passo 10: construa a Ferraria protegida atrás da Fortaleza e evolua suas defesas!", Color("#ffd870"))
		10:
			jogador.t_poder = 0.0
			_ponto_alvo = Mapa.centro_celula(SLOT_PORTAO)
			_definir_marcador(pos_frente, "Defenda a muralha!", 4.8, Color("#ff5a4a"))
			_focar_suave(_ponto_alvo)
			_lancar_onda_2()


func _verificar_passo() -> void:
	match passo:
		0:
			if area.foco.distance_to(_foco_inicial) > 2.5 or absf(area.zoom - _zoom_inicial) > 2.0:
				_camera_moveu = true
			var n_sel := area._unidades_sel().filter(func(u: Unidade) -> bool: return not u.eh_coletor()).size()
			if n_sel >= 1:
				_selecionou_um = true
			if n_sel >= 2:
				_selecionou_varios = true
			var cs := _centro_soldados_iniciais()
			_marcador.global_position = Vector3(cs.x, Mapa.altura_em(cs) + 0.05, cs.z)
		1:
			if not _tropas_moveram:
				for u: Unidade in jogador.unidades:
					if u.vivo and not u.eh_coletor() and u.global_position.distance_to(pos_frente) < 3.4:
						_tropas_moveram = true
						break
		4:
			var n_ex := area._unidades_sel().filter(func(u: Unidade) -> bool: return not u.eh_coletor()).size()
			if n_ex >= 4:
				_selecionou_exercito = true
			for u: Unidade in jogador.unidades:
				if u.vivo and not u.eh_coletor() and u.formacao > 0:
					_trocou_formacao = true
					break
		7:
			if _torre_lote() != null and _estacas_nos_lotes() < SLOTS_ESTACAS.size():
				_ponto_alvo = Mapa.centro_celula(SLOTS_ESTACAS[1])
			else:
				_ponto_alvo = _centro_lote(SLOT_TORRE, Vector2i(2, 2))
		8:
			if _obstaculo_vivo():
				_ponto_alvo = Mapa.centro_celula(SLOT_OBSTACULO)
			elif not _tem_lote(SLOT_DEPOSITO, ["deposito"], true):
				if _ponto_alvo.distance_to(_centro_lote(SLOT_DEPOSITO, Vector2i(2, 2))) > 2.0 and not _tem_lote(SLOT_DEPOSITO, ["deposito"]):
					_ponto_alvo = _centro_lote(SLOT_DEPOSITO, Vector2i(2, 2))
					_focar_suave(_ponto_alvo)
			else:
				var pos_ext := _centro_lote(SLOT_EXTRATOR, Vector2i(2, 2))
				if _ponto_alvo.distance_to(pos_ext) > 2.0:
					_ponto_alvo = pos_ext
					_focar_suave(_ponto_alvo)
		9:
			if jogador.tem_predio("ferraria") and _ponto_alvo.distance_to(_centro_lote(SLOT_FERRARIA, Vector2i(2, 2))) < 1.0:
				_ponto_alvo = Mapa.centro_celula(SLOT_PORTAO)
				_focar_suave(_ponto_alvo)
		5, 10:
			_onda_atual = _onda_atual.filter(func(u) -> bool: return is_instance_valid(u) and (u as Unidade).vivo)

	var itens := checklist()
	if itens.is_empty():
		return
	for it: Dictionary in itens:
		if not bool(it["ok"]):
			return
	if area.modo == "construir":
		area._cancelar_modo()
	Som.ui("ok")
	if passo < TOTAL_PASSOS - 1:
		jogador.avisar("Etapa concluída!", Color("#9fe8a8"))
	_espera_avanco = 1.3


func _avancar() -> void:
	if passo + 1 >= TOTAL_PASSOS:
		concluido = true
		_definir_marcador(Vector3.INF, "")
		_atualizar_visual_lotes()
		Perfil.tutorial_feito = true
		Perfil.salvar()
		partida.encerrar(0)
		return
	_entrar_passo(passo + 1)


func pular_passo() -> void:
	if concluido or partida.terminou:
		return
	if area.modo == "construir":
		area._cancelar_modo()
	_completar_lotes_do_passo(passo)
	for u in _onda_atual:
		if is_instance_valid(u) and (u as Unidade).vivo:
			(u as Unidade).morrer(null)
	_onda_atual.clear()
	Som.ui("mover")
	_avancar()


func _garantir_pronta(tipo: String, celula: Vector2i) -> Estrutura:
	var e := _estrutura_em(celula, [tipo])
	if e == null:
		return partida.criar_estrutura(tipo, jogador, celula, true)
	if not e.construida:
		e.progresso = 1.0
		e.hp = e.hp_max
		e._concluir(false)
		jogador.recalcular_pop_max()
	return e


func _completar_lotes_do_passo(idx: int) -> void:
	match idx:
		2:
			_garantir_pronta("fazenda", SLOT_FAZENDA)
		3:
			_garantir_pronta("quartel", SLOT_QUARTEL)
			while jogador.contar(_tipo_basico()) < 4:
				var u := partida.criar_unidade(_tipo_basico(), jogador, Mapa.centro_celula(Vector2i(15, 70)))
				jogador.pop += int(u.info["pop"])
			while jogador.contar(_tipo_distancia()) < 2:
				var u2 := partida.criar_unidade(_tipo_distancia(), jogador, Mapa.centro_celula(Vector2i(15, 71)))
				jogador.pop += int(u2.info["pop"])
		6:
			for c in SLOTS_MURALHA:
				if not _tem_lote(c, ["palicada", "muralha", "muralha_reforcada"]):
					partida.criar_estrutura("palicada", jogador, c, true)
			_garantir_pronta("portao", SLOT_PORTAO)
		7:
			var t := _garantir_pronta("torre_flechas", SLOT_TORRE)
			if t.guarnicao.is_empty():
				for u: Unidade in jogador.unidades:
					if u.vivo and u.pode_guarnecer() and u.guarnicao == null:
						u.mandar_entrar(t)
						break
			for c in SLOTS_ESTACAS:
				if not _tem_lote(c, ["estacas"]):
					partida.criar_estrutura("estacas", jogador, c, true)
		8:
			if _obstaculo_vivo():
				_obstaculo.demolida = true
				_obstaculo.morrer(null)
			_garantir_pronta("deposito", SLOT_DEPOSITO)
			_garantir_pronta("extrator", SLOT_EXTRATOR)
			for c in SLOTS_CANOS:
				_garantir_pronta("cano", c)
			partida.rede_suja = true
		9:
			_garantir_pronta("ferraria", SLOT_FERRARIA)
			for c in [Vector2i(14, 67), Vector2i(16, 67)]:
				var pal := _estrutura_em(c, ["palicada"])
				if pal != null:
					partida.remover_sem_destrocos(pal)
				if not _tem_lote(c, ["muralha", "muralha_reforcada"]):
					partida.criar_estrutura("muralha", jogador, c, true)
			var t2 := _garantir_pronta("torre_flechas", SLOT_TORRE)
			if t2.ramo == "":
				t2.aplicar_ramo(0)


func ir_ao_alvo() -> void:
	if area == null:
		return
	if _ponto_alvo != Vector3.INF:
		_focar_suave(_ponto_alvo)
	elif jogador.fortaleza():
		_focar_suave(jogador.fortaleza().global_position)
	Som.ui("mover")


func registrar_comando(c: Array) -> void:
	if c.is_empty():
		return
	var op := String(c[0])
	if op == "mover" and c.size() >= 4 and bool(c[3]):
		_usou_atacar_mover = true
	elif op == "formacao":
		_trocou_formacao = true


# --- Ataques simulados --------------------------------------------------------

func _lancar_onda_1() -> void:
	if _onda_lancada or inimigo == null:
		return
	_onda_lancada = true
	var alvo_pos := jogador.fortaleza().global_position if jogador.fortaleza() else pos_frente
	for i in 4:
		var off := Vector3((float(i) - 1.5) * 1.1, 0.0, float(i % 2) * 1.0)
		var c := partida.mapa.livre_mais_proxima(Mapa.celula_de(pos_spawn + off), 1, 6)
		var u := partida.criar_unidade("goblin_saqueador", inimigo, Mapa.centro_celula(c))
		u.mandar_atacar_mover(alvo_pos)
		_onda_atual.append(u)
	jogador.avisar("Ataque simulado vindo do norte! Aperte %s para ver o alerta." % _ctl("Espaço", "L3"), Color("#ff7a5a"), pos_spawn)
	Som.tocar("trompa", null, -5.0, 1.0, 0.02)


func _lancar_onda_2() -> void:
	if _onda_lancada or inimigo == null:
		return
	_onda_lancada = true
	var alvo_pos := jogador.fortaleza().global_position if jogador.fortaleza() else pos_frente
	var tipos := [
		"goblin_saqueador", "goblin_saqueador", "goblin_saqueador", "goblin_saqueador", "goblin_saqueador",
		"goblin_estilingue", "goblin_estilingue", "goblin_estilingue",
		"goblin_bombardeiro",
	]
	for i in tipos.size():
		var off := Vector3(float((i % 3) - 1) * 1.3, 0.0, -float(i / 3) * 1.5)
		var c := partida.mapa.livre_mais_proxima(Mapa.celula_de(pos_spawn + off), 1, 6)
		var u := partida.criar_unidade(tipos[i], inimigo, Mapa.centro_celula(c))
		u.mandar_atacar_mover(alvo_pos)
		_onda_atual.append(u)
	jogador.avisar("Ataque pesado vindo pelo norte! Foque o Bombardeiro e use o Poder (%s)!" % _ctl("T", "LT+▼"), Color("#ff5a4a"), pos_spawn)
	Som.tocar("trompa", null, -4.0, 0.95, 0.02)


# --- Proteção contra softlock -------------------------------------------------

func _proteger_softlock(dt: float) -> void:
	_t_softlock -= dt
	if _t_softlock > 0.0:
		return
	_t_softlock = 5.0
	var minimo_ouro := 0
	match passo:
		2: minimo_ouro = 180
		3: minimo_ouro = 280
		6: minimo_ouro = 100
		7: minimo_ouro = 165
		8: minimo_ouro = 310
		9: minimo_ouro = 270
	if minimo_ouro > 0 and jogador.ouro < minimo_ouro and tempo_passo > 14.0:
		var bonus := minimo_ouro - jogador.ouro + 60
		jogador.ouro += bonus
		jogador.avisar("Suprimento de treino: +%d de ouro." % bonus, Color("#ffd870"))


# --- Checklist e textos da HUD ------------------------------------------------

func checklist() -> Array:
	var col := _tipo_coletor()
	var bas := _tipo_basico()
	var dist := _tipo_distancia()
	match passo:
		0:
			return [
				{"txt": "Mova a câmera (%s) ou use a roda de zoom" % _ctl("WASD / setas / bordas", "analógico dir."), "ok": _camera_moveu},
				{"txt": "Selecione 1 soldado (%s em cima dele)" % _ctl("clique esquerdo", "botão A"), "ok": _selecionou_um},
				{"txt": "Selecione os 2 Lanceiros juntos (%s)" % _ctl("segure clique esq. e arraste caixa, ou clique duplo", "segure A e arraste"), "ok": _selecionou_varios},
			]
		1:
			return [
				{"txt": "Com os Lanceiros selecionados, %s no círculo dourado da entrada" % _ctl("clique com o BOTÃO DIREITO", "aperte X"), "ok": _tropas_moveram},
			]
		2:
			var coletores := jogador.contar(col) + partida.na_fila(jogador, col)
			return [
				{"txt": "Construa a %s no lote dourado à esquerda da Fortaleza" % Dados.nome("fazenda", jogador.faccao), "ok": _tem_lote(SLOT_FAZENDA, ["fazenda"])},
				{"txt": "Treine +1 %s (aba Exército) para acelerar a coleta" % Dados.nome(col, jogador.faccao), "ok": coletores > _coletores_iniciais},
			]
		3:
			var n_bas := jogador.contar(bas) + partida.na_fila(jogador, bas)
			var n_dist := jogador.contar(dist) + partida.na_fila(jogador, dist)
			return [
				{"txt": "Construa o %s no lote dourado à frente (aguarde concluir)" % Dados.nome("quartel", jogador.faccao), "ok": _tem_lote(SLOT_QUARTEL, ["quartel"], true)},
				{"txt": "Tenha 4 %ss (%d/4)" % [Dados.nome(bas, jogador.faccao), mini(n_bas, 4)], "ok": n_bas >= 4},
				{"txt": "Treine 2 %ss (%d/2)" % [Dados.nome(dist, jogador.faccao), mini(n_dist, 2)], "ok": n_dist >= 2},
			]
		4:
			return [
				{"txt": "Selecione todo o exército clicando no card 'Todas' embaixo (ou %s)" % _ctl("tecla Q", "RT"), "ok": _selecionou_exercito},
				{"txt": "Troque a formação do exército (%s)" % _ctl("tecla K ou botão Formação", "LT + Select"), "ok": _trocou_formacao},
				{"txt": "Dê ordem de Atacar-Mover no marcador (%s)" % _ctl("aperte R + clique esquerdo", "LT + X"), "ok": _usou_atacar_mover},
			]
		5:
			var restam := _onda_atual.size()
			return [
				{"txt": "Derrote o ataque Goblin simulado na entrada (%d restantes)" % restam, "ok": _onda_lancada and restam == 0},
			]
		6:
			var nm := _muralhas_nos_lotes()
			return [
				{"txt": "Arraste Paliçadas nos 6 lotes dourados da entrada (%d/6)" % nm, "ok": nm >= 6},
				{"txt": "Coloque 1 Portão no lote azul central", "ok": _tem_lote(SLOT_PORTAO, ["portao"])},
			]
		7:
			var t := _torre_lote()
			var ne := _estacas_nos_lotes()
			return [
				{"txt": "Construa a Torre de Flechas no lote atrás da muralha", "ok": t != null and t.construida},
				{"txt": "Guarneça 1 Arqueiro na Torre (%s na torre)" % _ctl("selecione o Arqueiro + botão direito", "X"), "ok": t != null and not t.guarnicao.is_empty()},
				{"txt": "Coloque Estacas nos 3 lotes em frente ao Portão (%d/3)" % ne, "ok": ne >= 3},
			]
		8:
			var ext := _extrator_lote()
			var nc := _canos_nos_lotes()
			return [
				{"txt": "Remova a Torre de Vigia antiga na mina leste (%s)" % _ctl("clique nela e aperte Delete ou Demolir", "botão Demolir"), "ok": not _obstaculo_vivo()},
				{"txt": "Construa o %s ao lado da Mina Infinita (aguarde concluir)" % Dados.nome("deposito", jogador.faccao), "ok": _tem_lote(SLOT_DEPOSITO, ["deposito"], true)},
				{"txt": "Construa o Extrator na mina leste e ligue com 3 Canos de Ouro (%d/3)" % nc, "ok": ext != null and ext.construida and ext.conectado and nc >= 3},
			]
		9:
			var np := _muralhas_pedra_nos_lotes()
			var t2 := _torre_lote()
			return [
				{"txt": "Construa a %s no lote protegido atrás da Fortaleza" % Dados.nome("ferraria", jogador.faccao), "ok": _tem_lote(SLOT_FERRARIA, ["ferraria"], true)},
				{"txt": "Evolua 2+ Paliçadas para Muralha (selecione e aperte %s) (%d/2)" % [_ctl("U", "LT+◀"), mini(np, 2)], "ok": np >= 2},
				{"txt": "Escolha 1 ramo de melhoria na Torre (%s ou %s)" % [_ctl("U", "LT+◀"), _ctl("I", "LT+▲")], "ok": t2 != null and t2.ramo != ""},
			]
		10:
			var restam2 := _onda_atual.size()
			return [
				{"txt": "Repila o ataque pesado com sua base fortificada (%d restantes)" % restam2, "ok": _onda_lancada and restam2 == 0},
			]
	return []


func estado_hud() -> Dictionary:
	var titulos := [
		"1. Câmera e Seleção com o Mouse",
		"2. Movendo Tropas (Botão Direito)",
		"3. Economia e População",
		"4. Quartel e Produção Militar",
		"5. Cards de Tropas e Atalhos",
		"6. Ataque Simulado: Defender",
		"7. Quando Fazer Muralhas",
		"8. Torre, Guarnição e Estacas",
		"9. Demolir e Extração de Ouro",
		"10. Evoluindo com Segurança",
		"11. Teste Final: Ataque Pesado",
	]
	var descricoes := [
		"• 1 unidade: clique esquerdo em cima dela.\n• Várias unidades: segure o botão esquerdo no chão e arraste uma caixa ao redor delas (clique duplo pega todas do mesmo tipo na tela).",
		"Com unidades selecionadas, o botão direito dá a ordem contextual: no chão move, num inimigo ataca, numa árvore corta para abrir caminho, e no minimapa marcha para longe.",
		"Prédios econômicos ficam protegidos nas laterais ou atrás da Fortaleza. O aviso no topo (ou tecla %s) seleciona coletores parados." % _ctl("E", "topo"),
		"O Quartel vai mais à frente: ele amplia seu raio de construção até a garganta norte e solta os soldados perto da entrada.",
		"Na barra TROPAS embaixo: clique num card para pegar só aquele tipo, ou clique em 'Todas' com o mouse (atalho %s) para selecionar o exército inteiro!" % _ctl("Q", "RT"),
		"Inimigos vindo pelo norte! Aperte %s para pular até um alerta, chame o exército (%s ou card 'Todas') e intercepte os invasores." % [_ctl("Espaço", "L3"), _ctl("Q", "RT")],
		"Com economia e Quartel prontos, é hora de fechar o gargalo natural entre as duas matas! Arraste Paliçadas nos lotes dourados e ponha 1 Portão no centro.",
		"Muros ganham tempo, mas quem abate os invasores é a Torre atrás da muralha (com Arqueiro guarnecido!) somada às Estacas na frente do Portão.",
		"Para remover construções erradas, selecione-as e use %s (devolve 20%% do ouro; 90%% se ainda em obra). Depois use Depósito + Extrator + Canos para puxar ouro automático!" % _ctl("Delete ou o botão Demolir", "o botão Demolir"),
		"A Ferraria é cara e não ataca: construa na retaguarda. Com ela pronta, evolua as Paliçadas para Muralha de pedra e escolha um ramo na Torre!",
		"Uma horda com Bombardeiro está descendo! Veja suas Estacas, Muralhas, Torre e Extrator funcionando juntos, e use o Poder (%s) para vencer." % _ctl("T", "LT+▼"),
	]
	var cuidados := [
		"Dica: segure Shift + clique para somar unidades à seleção · segure a roda do mouse para girar a câmera.",
		"Atalhos: F manda parar na hora · H volta a câmera para a sua Fortaleza.",
		"Cuidado: se a população encher, o treino trava — construa Fazendas antes do limite!",
		"Cuidado: nunca gaste ouro evoluindo tecnologia antes de ter Quartel e tropas prontas.",
		"Mais atalhos: Ctrl+1 salva um grupo (aperte 1 para chamar) · R + clique avança lutando pelo caminho!",
		"Cuidado: mantenha Lanceiros à frente segurando o golpe enquanto Arqueiros atiram livres atrás.",
		"Cuidado: não gaste ouro murando tudo cedo demais — feche gargalos e nunca esqueça o Portão!",
		"Dica: aperte G na torre para tirar tropas da guarnição quando precisar · nunca ponha torres na frente do muro.",
		"Dica: Canos de Ouro não gastam população, cruzam rios e sobem até montanhas para buscar minas distantes!",
		"Dica: arraste uma caixa sobre várias Paliçadas e aperte %s para evoluir todas de uma vez." % _ctl("U", "LT+◀"),
		"Cuidado: o Bombardeiro explode muros — foque seus ataques nele antes do impacto!",
	]
	return {
		"passo": passo + 1,
		"total": TOTAL_PASSOS,
		"titulo": titulos[clampi(passo, 0, TOTAL_PASSOS - 1)],
		"desc": descricoes[clampi(passo, 0, TOTAL_PASSOS - 1)],
		"cuidado": cuidados[clampi(passo, 0, TOTAL_PASSOS - 1)],
		"itens": checklist(),
		"tem_alvo": _ponto_alvo != Vector3.INF,
		"destaque": destaque_hud(),
	}


func destaque_hud() -> Dictionary:
	match passo:
		2:
			if not _tem_lote(SLOT_FAZENDA, ["fazenda"]):
				return {"aba": 0, "item": "fazenda"}
			return {"aba": 1, "item": _tipo_coletor()}
		3:
			if not _tem_lote(SLOT_QUARTEL, ["quartel"]):
				return {"aba": 0, "item": "quartel"}
			if jogador.contar(_tipo_basico()) + partida.na_fila(jogador, _tipo_basico()) < 4:
				return {"aba": 1, "item": _tipo_basico()}
			return {"aba": 1, "item": _tipo_distancia()}
		4:
			if not _selecionou_exercito:
				return {"card_todas": true}
			if not _trocou_formacao:
				return {"acao": 0}
			return {}
		5:
			return {"tropas": true}
		6:
			if _muralhas_nos_lotes() < 6:
				return {"aba": 2, "item": "palicada"}
			return {"aba": 2, "item": "portao"}
		7:
			if _torre_lote() == null:
				return {"aba": 3, "item": "torre_flechas"}
			if _estacas_nos_lotes() < 3:
				return {"aba": 2, "item": "estacas"}
			return {}
		8:
			if _obstaculo_vivo():
				if _obstaculo in area.selecao:
					return {"acao_demolir": true}
				return {}
			if not _tem_lote(SLOT_DEPOSITO, ["deposito"]):
				return {"aba": 0, "item": "deposito"}
			if _tem_lote(SLOT_DEPOSITO, ["deposito"], true):
				if _extrator_lote() == null:
					return {"aba": 0, "item": "extrator"}
				if _canos_nos_lotes(false) < 3:
					return {"aba": 0, "item": "cano"}
			return {}
		9:
			if not _tem_lote(SLOT_FERRARIA, ["ferraria"]):
				return {"aba": 0, "item": "ferraria"}
			return {"acao": 0}
		10:
			if jogador.t_poder <= 0.0:
				return {"poder": true}
			return {"tropas": true}
	return {}
