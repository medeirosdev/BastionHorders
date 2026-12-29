class_name Estilo
extends RefCounted
## Tema visual comum das telas (menu, pausa, fim de partida): painéis escuros
## translúcidos com borda dourada e botões que realçam no foco.

const OURO := Color("#e9c27a")
const OURO_ESCURO := Color("#8a6a34")
const TINTA := Color("#d8dde6")
const TINTA_FRACA := Color("#8a94a6")

static var _tema: Theme


static func caixa(fundo: Color, borda: Color, largura_borda := 1, raio := 6, sombra := 0) -> StyleBoxFlat:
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


static func tema() -> Theme:
	if _tema:
		return _tema
	var t := Theme.new()
	t.default_font = load("res://assets/fonts/Inter-Regular.otf")
	t.default_font_size = 18
	t.set_stylebox("normal", "Button", caixa(Color(0.09, 0.11, 0.15, 0.92), Color(0.26, 0.3, 0.38)))
	t.set_stylebox("hover", "Button", caixa(Color(0.14, 0.16, 0.21, 0.95), OURO.darkened(0.2)))
	t.set_stylebox("pressed", "Button", caixa(Color(0.2, 0.17, 0.11, 0.95), OURO))
	var foco := caixa(Color(0, 0, 0, 0), OURO, 2, 6, 6)
	foco.shadow_color = Color(OURO, 0.35)
	foco.draw_center = false
	t.set_stylebox("focus", "Button", foco)
	t.set_color("font_color", "Button", TINTA)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", OURO)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_font("font", "Button", load("res://assets/fonts/Inter-SemiBold.otf"))
	t.set_color("font_color", "Label", TINTA)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.6))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 2)
	t.set_stylebox("panel", "PanelContainer", caixa(Color(0.05, 0.065, 0.09, 0.9), Color(OURO_ESCURO, 0.85), 1, 10, 18))
	_tema = t
	return t
