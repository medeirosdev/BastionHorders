class_name TelaFim
extends RefCounted
## Sobreposições de tela inteira: pausa (com os controles) e fim de partida
## (com placar), no mesmo estilo do menu.

const CONTROLES_TECLADO := [
	["Clique esquerdo", "selecionar · caixa · construir (vários seguidos; arraste muralhas)"],
	["Clique direito · Esc", "mover · atacar · coletar · guarnecer · sair do modo construir"],
	["WASD / setas / bordas · botão do meio", "mover a câmera"],
	["Ctrl/Alt + botão do meio · Ctrl + WASD", "girar e inclinar a câmera"],
	["Roda · Home", "zoom · câmera padrão"],
	["R · F · G · Del", "atacar-mover · parar · esvaziar · demolir"],
	["Q · E · Espaço", "exército · coletores parados · base"],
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
	var raiz := _fundo(partida)
	var v := _caixa(raiz)
	var nomes: Array[String] = []
	var cor := Color.WHITE
	for j in partida.jogadores:
		if j.time == time_vencedor:
			nomes.append(j.nome)
			cor = j.cor
	_titulo(v, "Vitória: " + " e ".join(nomes), cor.lightened(0.3))
	var t := int(partida.tempo)
	var sub := Label.new()
	sub.text = "Partida de %d min %02d s" % [t / 60, t % 60]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", load("res://assets/fonts/EBGaramond12-Italic.ttf"))
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color("#b8bcc8"))
	v.add_child(sub)
	var grade := GridContainer.new()
	grade.columns = 5
	grade.add_theme_constant_override("h_separation", 30)
	grade.add_theme_constant_override("v_separation", 6)
	for cab in ["JOGADOR", "FACÇÃO", "OURO COLETADO", "ABATES", "PERDAS"]:
		var l := Label.new()
		l.text = cab
		l.add_theme_font_override("font", load("res://assets/fonts/Inter-SemiBold.otf"))
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Estilo.OURO)
		grade.add_child(l)
	for j in partida.jogadores:
		var venceu := j.time == time_vencedor
		for txt in [("★ " if venceu else "") + j.nome + (" (IA)" if not j.humano else ""), Dados.FACCOES[j.faccao]["nome"], str(j.ouro_coletado), str(j.abates), str(j.mortes)]:
			var l := Label.new()
			l.text = txt
			l.add_theme_font_override("font", load("res://assets/fonts/Inter-SemiBold.otf"))
			l.add_theme_color_override("font_color", j.cor.lightened(0.35))
			grade.add_child(l)
	v.add_child(grade)
	var b := botao("Jogar de novo", partida.reiniciar)
	v.add_child(b)
	v.add_child(botao("Voltar ao menu", partida.voltar_ao_menu))
	b.call_deferred("grab_focus")
	return raiz
