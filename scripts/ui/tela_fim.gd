class_name TelaFim
extends RefCounted
## Sobreposições de tela inteira: pausa (com os controles) e fim de partida
## (com placar), no mesmo estilo do menu.

const CONTROLES_TECLADO := [
	["Clique esquerdo", "selecionar · caixa · construir (vários seguidos; arraste muralhas)"],
	["Clique direito · Esc", "mover · atacar · coletar · guarnecer · embarcar · derrubar árvore · sair do modo construir"],
	["WASD / setas / bordas · Shift + botão do meio", "mover a câmera"],
	["PgUp/PgDn · Ctrl + roda · botões do minimapa", "girar a câmera (45°) · Home: norte"],
	["Botão do meio (roda) arrastando · Ctrl + WASD", "girar e inclinar livremente"],
	["Roda · Home", "zoom com ângulo · câmera padrão"],
	["R · F · G · Del", "atacar-mover · parar · esvaziar/desembarcar · demolir"],
	["Q · E · Espaço · H", "exército · coletores parados · último alerta · base"],
	["Tab, F1–F4 · Z X C V B N M", "abas · itens da aba"],
	["Ctrl+1–9 · 1–9 · F3", "salvar / chamar grupos · FPS"],
]
const CONTROLES_CONTROLE := [
	["Analógico esq. · A", "cursor · selecionar (segure: caixa/linha)"],
	["X (LT+X)", "ordem (atacar-mover)"],
	["Analógico dir. · LT + analógico dir.", "câmera · girar e inclinar"],
	["Y · Direcional · LB/RB", "comprar · escolher item · abas"],
	["RT · B · Select", "exército · cancelar · esvaziar/parar"],
	["L3 · R3", "base · zoom"],
]


static func _fundo(_partida: Partida) -> Control:
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.process_mode = Node.PROCESS_MODE_ALWAYS
	raiz.theme = Estilo.tema()
	var fundo := ColorRect.new()
	fundo.color = Color(0.02, 0.03, 0.05, 0.68)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(fundo)
	raiz.modulate.a = 0.0
	raiz.create_tween().tween_property(raiz, "modulate:a", 1.0, 0.18)
	return raiz


static func _caixa(raiz: Control) -> VBoxContainer:
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(centro)
	var painel := PanelContainer.new()
	var sb := Estilo.caixa(Color(0.05, 0.065, 0.09, 0.94), Color(Estilo.OURO_ESCURO, 0.9), 1, 12, 24)
	sb.set_content_margin_all(34)
	painel.add_theme_stylebox_override("panel", sb)
	centro.add_child(painel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	painel.add_child(v)
	return v


static func _titulo(v: VBoxContainer, texto: String, cor: Color) -> void:
	var l := Label.new()
	l.text = texto
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", load("res://assets/fonts/EBGaramond12-Bold.ttf"))
	l.add_theme_font_size_override("font_size", 58)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color("#1a1208"))
	l.add_theme_constant_override("outline_size", 8)
	v.add_child(l)
	var filete := ColorRect.new()
	filete.color = Color(Estilo.OURO, 0.6)
	filete.custom_minimum_size = Vector2(0, 1)
	v.add_child(filete)


static func botao(texto: String, acao: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(340, 50)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(acao)
	b.focus_mode = Control.FOCUS_ALL
	return b


static func _tabela_controles(titulo: String, linhas: Array) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var t := Label.new()
	t.text = titulo
	t.add_theme_font_override("font", load("res://assets/fonts/Inter-SemiBold.otf"))
	t.add_theme_font_size_override("font_size", 13)
	t.add_theme_color_override("font_color", Estilo.OURO)
	v.add_child(t)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 3)
	for l in linhas:
		var a := Label.new()
		a.text = l[0]
		a.add_theme_font_override("font", load("res://assets/fonts/Inter-SemiBold.otf"))
		a.add_theme_font_size_override("font_size", 13)
		a.add_theme_color_override("font_color", Color("#e8e0cc"))
		g.add_child(a)
		var b := Label.new()
		b.text = l[1]
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_color_override("font_color", Estilo.TINTA_FRACA)
		g.add_child(b)
	v.add_child(g)
	return v


static func criar_pausa(partida: Partida) -> Control:
	var raiz := _fundo(partida)
	var v := _caixa(raiz)
	_titulo(v, "Pausa", Color("#efe4cc"))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 36)
	v.add_child(h)
	var botoes := VBoxContainer.new()
	botoes.add_theme_constant_override("separation", 10)
	h.add_child(botoes)
	var b1 := botao("Continuar", partida.alternar_pausa)
	botoes.add_child(b1)
	botoes.add_child(botao("Reiniciar partida", partida.reiniciar))
	botoes.add_child(botao("Voltar ao menu", partida.voltar_ao_menu))
	var ctl := VBoxContainer.new()
	ctl.add_theme_constant_override("separation", 14)
	ctl.add_child(_tabela_controles("TECLADO E MOUSE", CONTROLES_TECLADO))
	ctl.add_child(_tabela_controles("CONTROLE", CONTROLES_CONTROLE))
	h.add_child(ctl)
	b1.call_deferred("grab_focus")
	return raiz


static func criar(partida: Partida, time_vencedor: int) -> Control:
	if partida.tutorial != null:
		return _criar_tutorial(partida, time_vencedor == 0)
	var raiz := _fundo(partida)
	var v := _caixa(raiz)
	var cor := Color.WHITE
	if partida.sobrevivencia:
		var sv := partida.sobrevivencia
		var nome_modo: String = Regras.PVE.get(sv.variante, {}).get("nome", "Sobrevivência")
		var rec := "  ·  novo recorde!" if sv.recorde else "  ·  " + Conquistas.texto_recorde(sv.variante).to_lower()
		var linha := ""
		if sv.venceu:
			_titulo(v, "A horda foi vencida!", Color("#ffd870"))
			if sv.variante == "chefes":
				linha = "%s: os oito chefes caíram em %s" % [nome_modo, _tempo(partida.tempo)]
			else:
				linha = "%s: %d ondas vencidas em %s" % [nome_modo, sv.vencidas, _tempo(partida.tempo)]
			rec = "  ·  %d abates" % sv.abates
		else:
			_titulo(v, "A horda venceu", Color("#ff8a8a"))
			match sv.variante:
				"infinito":
					var t := int(sv.tempo_aguentado())
					linha = "%s: vocês aguentaram %d:%02d  ·  %d abates  ·  %d marés" % [nome_modo, t / 60, t % 60, sv.abates, sv.onda]
					if not sv.mutadores.is_empty():
						linha += "  ·  " + sv.nomes_mutadores()
				"chefes":
					linha = "%s: %d de 8 chefes derrotados em %s" % [nome_modo, sv.chefes_mortos, _tempo(partida.tempo)]
				_:
					linha = "%s: vocês resistiram a %d onda%s em %s" % [nome_modo, sv.vencidas, "s" if sv.vencidas != 1 else "", _tempo(partida.tempo)]
		var sub0 := _sub(v, linha + rec)
		sub0.add_theme_color_override("font_color", Color("#ffd870") if sv.recorde or sv.venceu else Color("#b8bcc8"))
	else:
		var nomes: Array[String] = []
		for j in partida.jogadores:
			if j.time == time_vencedor:
				nomes.append(j.nome)
				cor = j.cor
		_titulo(v, "Vitória: " + " e ".join(nomes), cor.lightened(0.3))
		var modo_txt := ""
		if partida.regras and partida.regras.regra != "conquista":
			modo_txt = "  ·  " + Regras.nome(partida.regras.regra)
			if partida.regras.motivo != "":
				modo_txt += ": " + partida.regras.motivo
		_sub(v, "Partida de %s  ·  %s%s" % [_tempo(partida.tempo), Mapa.TIPOS.get(partida.mapa.tipo, {}).get("nome", ""), modo_txt])

	# placar com estandarte
	var grade := GridContainer.new()
	grade.columns = 7
	grade.add_theme_constant_override("h_separation", 22)
	grade.add_theme_constant_override("v_separation", 6)
	for cab in ["", "JOGADOR", "FACÇÃO", "OURO COLETADO", "ABATES", "PERDAS", "UNIDADE MAIS LETAL"]:
		grade.add_child(_rotulo(cab, 13, Estilo.OURO))
	for j in partida.jogadores:
		var venceu := j.time == time_vencedor and partida.sobrevivencia == null
		var tr := TextureRect.new()
		tr.texture = j.estandarte
		tr.custom_minimum_size = Vector2(21, 28)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		grade.add_child(tr)
		var letal := partida.estatisticas.unidade_letal(j)
		var txt_letal := "—" if letal[0] == "" else "%s (%d)" % [Dados.nome(letal[0], j.faccao), letal[1]]
		for txt in [("★ " if venceu else "") + j.nome + (" (IA)" if not j.humano else ""), Dados.FACCOES[j.faccao]["nome"],
				str(j.ouro_coletado), str(j.abates), str(j.mortes), txt_letal]:
			grade.add_child(_rotulo(txt, 15, j.cor.lightened(0.35)))
	v.add_child(grade)

	# herói da partida
	var mvp := partida.estatisticas.heroi_da_partida()
	if not mvp.is_empty():
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.add_child(_rotulo("HERÓI DA PARTIDA", 13, Estilo.OURO))
		var nome_mvp := Dados.nome(mvp["tipo"], mvp["faccao"])
		var extra := ("nível %d · " % mvp["nivel"]) if mvp["heroi"] else ""
		h.add_child(_rotulo("%s de %s — %s%d abates" % [nome_mvp, mvp["nome_j"], extra, mvp["abates"]], 15, (mvp["cor"] as Color).lightened(0.35)))
		v.add_child(h)

	# gráficos
	var gs := HBoxContainer.new()
	gs.add_theme_constant_override("separation", 14)
	for par in [[1, "EXÉRCITO (população em soldados)"], [2, "OURO COLETADO"]]:
		var g := Grafico.new()
		g.partida = partida
		g.serie = par[0]
		g.titulo = par[1]
		gs.add_child(g)
	v.add_child(gs)

	# conquistas novas
	var novas: Array = partida.estatisticas.novas
	if not novas.is_empty():
		v.add_child(_rotulo("★ CONQUISTAS DESBLOQUEADAS", 13, Color("#ffd870")))
		var fl := HFlowContainer.new()
		fl.add_theme_constant_override("h_separation", 10)
		fl.add_theme_constant_override("v_separation", 6)
		for id: String in novas:
			fl.add_child(_selo(Conquistas.nome(id), Conquistas.desc(id)))
		v.add_child(fl)

	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 12)
	bot.alignment = BoxContainer.ALIGNMENT_CENTER
	var b := botao("Jogar de novo", partida.reiniciar)
	bot.add_child(b)
	bot.add_child(botao("Voltar ao menu", partida.voltar_ao_menu))
	v.add_child(bot)
	b.call_deferred("grab_focus")
	return raiz


static func _criar_tutorial(partida: Partida, venceu: bool) -> Control:
	var raiz := _fundo(partida)
	var v := _caixa(raiz)
	if venceu:
		_titulo(v, "Tutorial Concluído!", Color("#ffd870"))
		_sub(v, "Você concluiu o treinamento em %s e está pronto para a batalha." % _tempo(partida.tempo))
		var resumo := VBoxContainer.new()
		resumo.add_theme_constant_override("separation", 6)
		var pontos := [
			["Controle de Tropas e Atalhos", "Clique esq. seleciona 1, arrastar seleciona vários, card 'Todas' (Q) pega o exército, R ataca-movendo, K muda formação e Ctrl+1 cria grupos."],
			["Economia, Canos e Demolição", "Use Depósito + Extrator + Canos de Ouro para renda automática, e Delete / Demolir para remover construções mal posicionadas."],
			["Muralhas, Torres e Guarnição", "Feche gargalos naturais com Muralha + Portão, erga Torres atrás do muro com Arqueiros guarnecidos e use Estacas na entrada."],
			["Evolução e Defesa", "Proteja a Ferraria na retaguarda, evolua defesas no lugar (U/I), reaja aos alertas (Espaço) e foque unidades de cerco."],
		]
		for pt in pontos:
			resumo.add_child(_selo(pt[0], pt[1], true))
		v.add_child(resumo)
		var bot := HBoxContainer.new()
		bot.add_theme_constant_override("separation", 12)
		bot.alignment = BoxContainer.ALIGNMENT_CENTER
		var bj := botao("Jogar 1 contra 1", func() -> void:
			Partida.config = {
				"modo": "1v1", "regra": "conquista", "semente": randi() % 100000,
				"mapa": "vale", "tamanho": "normal", "qualidade": partida.qualidade,
				"slots": [
					{"tipo": "humano", "dispositivo": -1, "faccao": "humanos", "perfil": Perfil.dados()},
					{"tipo": "ia", "dispositivo": -2, "faccao": "goblins", "dificuldade": 0},
				],
			}
			partida.reiniciar())
		bot.add_child(bj)
		bot.add_child(botao("Voltar ao menu", partida.voltar_ao_menu))
		v.add_child(bot)
		bj.call_deferred("grab_focus")
	else:
		_titulo(v, "Sua Fortaleza caiu", Color("#ff8a8a"))
		_sub(v, "Mantenha tropas na entrada, torres atrás da muralha e foque os bombardeiros.")
		var bot2 := HBoxContainer.new()
		bot2.add_theme_constant_override("separation", 12)
		bot2.alignment = BoxContainer.ALIGNMENT_CENTER
		var br := botao("Tentar novamente", partida.reiniciar)
		bot2.add_child(br)
		bot2.add_child(botao("Voltar ao menu", partida.voltar_ao_menu))
		v.add_child(bot2)
		br.call_deferred("grab_focus")
	return raiz


static func _tempo(t: float) -> String:
	var n := int(t)
	return "%d min %02d s" % [n / 60, n % 60]


static func _sub(v: VBoxContainer, texto: String) -> Label:
	var sub := Label.new()
	sub.text = texto
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", load("res://assets/fonts/EBGaramond12-Italic.ttf"))
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color("#b8bcc8"))
	v.add_child(sub)
	return sub


static func _rotulo(txt: String, tam: int, cor: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", load("res://assets/fonts/Inter-SemiBold.otf"))
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	return l


## Selo de conquista (nome + descrição), usado no fim e no menu.
static func _selo(nome: String, desc: String, feita := true) -> Control:
	var p := PanelContainer.new()
	var sb := Estilo.caixa(Color(0.16, 0.12, 0.04, 0.9) if feita else Color(0.06, 0.07, 0.09, 0.9),
		Color("#ffd870") if feita else Color(1, 1, 1, 0.12), 1, 6, 0)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	var vv := VBoxContainer.new()
	vv.add_theme_constant_override("separation", 1)
	p.add_child(vv)
	vv.add_child(_rotulo(("★ " if feita else "") + nome, 14, Color("#ffe6a0") if feita else Color("#8a8f9a")))
	var d := _rotulo(desc, 12, Color("#c8ccd6") if feita else Color("#6a707c"))
	vv.add_child(d)
	return p
