class_name Perfil
extends RefCounted
## Personalização do jogador: nome, cor e estandarte (fundo + emblema), salvos
## em user://perfil.cfg. O estandarte é desenhado em pixel art e aparece na
## HUD, na Fortaleza, no menu e na tela final.

const CORES: Array[Color] = [Color("#3f7cff"), Color("#e8483c"), Color("#4fcf5a"), Color("#f2c230"),
	Color("#a65cff"), Color("#ff8a2a"), Color("#2ad4d4"), Color("#e8e8e8"), Color("#ff5aa8"), Color("#7a7a82")]
const NOMES_CORES := ["Azul", "Vermelho", "Verde", "Amarelo", "Roxo", "Laranja", "Ciano", "Branco", "Rosa", "Cinza"]
const FUNDOS := ["Liso", "Faixa", "Listras", "Cruz", "Quartéis", "Chevron"]
const NOMES_EMBLEMAS := ["Estrela", "Coroa", "Torre", "Espadas", "Caveira", "Lua", "Escudo", "Chama"]
## Emblemas 12x12 ('#' = pintado).
const EMBLEMAS := [
	[".....##.....", ".....##.....", "....####....", "############", ".##########.", "..########..",
		"...######...", "...######...", "..###..###..", "..##....##..", ".##......##.", ".#........#."],
	["............", "#....##....#", "##..####..##", "###.####.###", "############", "############",
		"############", "#.##.##.##.#", "############", "############", "............", "............"],
	[".##.####.##.", ".##########.", ".##########.", "..########..", "..###..###..", "..###..###..",
		"..########..", "..########..", "..###..###..", "..##....##..", "..##....##..", ".##########."],
	["##........##", "###......###", ".###....###.", "..###..###..", "...######...", "....####....",
		"....####....", "...######...", "..###..###..", ".###....###.", "##........##", "#..........#"],
	["...######...", "..########..", ".##########.", ".##..##..##.", ".##..##..##.", ".##########.",
		"..###..###..", "...######...", "...#.##.#...", "...######...", "....#..#....", "............"],
	["....#####...", "..####......", ".####.......", ".###........", "####........", "####........",
		"####........", "####........", ".###........", ".####.......", "..####......", "....#####..."],
	["############", "#....##....#", "#....##....#", "#....##....#", "############", "#....##....#",
		".#...##...#.", ".#...##...#.", "..#..##..#..", "...#.##.#...", "....####....", ".....##....."],
	[".....#......", ".....##.....", "....###.....", "....####....", "...#####.#..", "..########..",
		"..#########.", ".####.#####.", ".###...####.", ".###...####.", "..###.####..", "...######..."],
]
const LARG := 24
const ALT := 32

static var nome := ""
static var cor_i := 0
static var fundo_i := 0
static var emblema_i := 0
static var tutorial_feito := false
static var _carregado := false
static var _cache: Dictionary = {}


static func carregar() -> void:
	if _carregado:
		return
	_carregado = true
	var cfg := ConfigFile.new()
	if cfg.load("user://perfil.cfg") == OK:
		nome = str(cfg.get_value("perfil", "nome", ""))
		cor_i = clampi(int(cfg.get_value("perfil", "cor", 0)), 0, CORES.size() - 1)
		fundo_i = clampi(int(cfg.get_value("perfil", "fundo", 0)), 0, FUNDOS.size() - 1)
		emblema_i = clampi(int(cfg.get_value("perfil", "emblema", 0)), 0, EMBLEMAS.size() - 1)
		tutorial_feito = bool(cfg.get_value("perfil", "tutorial_feito", false))


static func salvar() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("perfil", "nome", nome)
	cfg.set_value("perfil", "cor", cor_i)
	cfg.set_value("perfil", "fundo", fundo_i)
	cfg.set_value("perfil", "emblema", emblema_i)
	cfg.set_value("perfil", "tutorial_feito", tutorial_feito)
	cfg.save("user://perfil.cfg")


static func cor() -> Color:
	carregar()
	return CORES[cor_i]


## O que vai no slot do jogador para a partida (e pela rede).
static func dados() -> Dictionary:
	carregar()
	return {"cor": CORES[cor_i].to_html(false), "fundo": fundo_i, "emblema": emblema_i, "nome": nome}


## Estandarte em pixel art (24x32, com rabo de andorinha embaixo).
static func estandarte(c: Color, fundo: int, emblema: int) -> ImageTexture:
	var chave := "%s|%d|%d" % [c.to_html(false), fundo, emblema]
	if _cache.has(chave):
		return _cache[chave]
	var img := Image.create(LARG, ALT, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var escuro := c.darkened(0.35)
	var claro := c.lightened(0.25)
	var lum := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	var tinta := Color("#2a2018") if lum > 0.72 else Color("#f6e2a6")
	for y in ALT:
		for x in LARG:
			# rabo de andorinha: um V recortado no pé
			if y >= ALT - 7 and absi(x * 2 + 1 - LARG) < (y - (ALT - 7)) * 3:
				continue
			var k := c
			match fundo:
				1: k = escuro if y >= 11 and y <= 18 else c
				2: k = claro if (x / 3) % 2 == 0 else c
				3: k = claro if absi(x * 2 + 1 - LARG) <= 4 or (y >= 12 and y <= 16) else c
				4: k = escuro if (x < LARG / 2) != (y < 14) else c
				5: k = escuro if absi(absi(x * 2 + 1 - LARG) / 2 - (y - 14)) <= 1 and y >= 14 else c
			if x == 0 or x == LARG - 1 or y == 0:
				k = escuro.darkened(0.3)
			img.set_pixel(x, y, k)
	var em: Array = EMBLEMAS[clampi(emblema, 0, EMBLEMAS.size() - 1)]
	for y in 12:
		var linha: String = em[y]
		for x in 12:
			if linha[x] == "#":
				img.set_pixel(6 + x, 7 + y, tinta)
				# sombrinha embaixo à direita
				var sx := 7 + x
				var sy := 8 + y
				if sx < LARG - 1 and sy < ALT and (y == 11 or em[y + 1][x] != "#") and img.get_pixel(sx, sy) != tinta:
					img.set_pixel(sx, sy, img.get_pixel(sx, sy).darkened(0.35))
	var tex := ImageTexture.create_from_image(img)
	_cache[chave] = tex
	return tex


static func meu_estandarte() -> ImageTexture:
	carregar()
	return estandarte(CORES[cor_i], fundo_i, emblema_i)
