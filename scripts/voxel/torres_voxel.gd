class_name TorresVoxel
extends RefCounted
## Torres comuns com a cara de cada facção: corpo (arquitetura) e topo (arma)
## próprios, mais a cor do fogo, do raio e o tiro que cada facção usa.
##
## Corpo: 4 voxels por célula, canto em (0, 0, 0), cresce para +X/+Z.
## Topo: centrado em x/z = 0, base em y = 0, frente (+Z) mira no alvo.

const COMUNS := ["torre_flechas", "posto_guarda", "torre_balista", "torre_geada", "torre_chamas",
	"torre_canhao", "torre_raios", "torre_morteiro", "torre_reparo"]

const ALTO := {"torre_flechas": 12, "posto_guarda": 9, "torre_balista": 11, "torre_geada": 11,
	"torre_chamas": 10, "torre_canhao": 10, "torre_raios": 13, "torre_morteiro": 8, "torre_reparo": 10}

## Tiro que a torre de cada facção solta no lugar do padrão (só o visual).
const TIRO := {
	"goblins": {"flecha": "flecha_goblin", "virote": "arpao_corda", "bala": "barril", "gelo": "bola_neve", "bomba": "barril"},
	"magicos": {"flecha": "seta_arcana", "virote": "lanca_luz", "bala": "orbe_arcano", "gelo": "estilhaco_gelo", "bomba": "estrela_cadente"},
	"corrompidos": {"flecha": "espinho_osso", "virote": "lanca_osso", "bala": "cranio_fogo", "gelo": "gelo_negro", "bomba": "cranio_fogo"},
	"afogados": {"flecha": "arpao", "virote": "arpao_grande", "bala": "bala_coral", "gelo": "bolha_agua", "bomba": "bala_coral"},
	"forjados": {"flecha": "rebite", "virote": "virote_aco", "bala": "bala_vapor", "gelo": "capsula_cryo", "bomba": "bala_vapor"},
	"feras": {"flecha": "espinho", "virote": "presa", "bala": "pedra_musgo", "bomba": "pedra_musgo"},
	"specops": {"flecha": "tiro", "virote": "tiro_pesado", "bala": "obus", "gelo": "capsula_cryo", "bomba": "obus"},
}

## Cor do fogo (Torre de Chamas) e do raio (Torre de Raios) por facção.
const FOGO := {"humanos": Color("#ff8a2a"), "goblins": Color("#ffb02e"), "magicos": Color("#5ab0ff"),
	"corrompidos": Color("#c070ff"), "afogados": Color("#3fe0b0"), "forjados": Color("#ff6a1a"),
	"feras": Color("#ff5a2a"), "specops": Color("#ffa040")}
const RAIO := {"humanos": Color("#9fd8ff"), "goblins": Color("#b8ff5a"), "magicos": Color("#8fe3ff"),
	"corrompidos": Color("#c070ff"), "afogados": Color("#5affc8"), "forjados": Color("#ffd27a"),
	"feras": Color("#ffe060"), "specops": Color("#e0f0ff")}

# materiais que se repetem
const FERRO := Color("#3a3d42")
const FERRO_CLARO := Color("#6a6e74")
const BRONZE := Color("#b0803a")
const OURO := Color("#d8b04a")
const COBRE := Color("#b8703a")
const OSSO := Color("#e6dcc4")
const MARMORE := Color("#c6ccd6")
const CIANO := Color("#4ec0ea")
const ROXO := Color("#c070ff")
const CORAL := Color("#e8708a")
const CORAL_2 := Color("#f0a060")
const ALGA := Color("#3a6a4a")
const VERDE_AGUA := Color("#5affc8")
const PALHA := Color("#c8a050")
const COURO := Color("#a8804e")
const CASCA := Color("#5a3a22")
const BRASA := Color("#ff9a4a")
const CONCRETO := Color("#9a9a90")


static func tem(tipo: String) -> bool:
	return tipo in COMUNS


static func visual_tiro(faccao: String, projetil: String) -> String:
	var m: Dictionary = TIRO.get(faccao, {})
	return String(m.get(projetil, projetil))


# --- Primitivas ---------------------------------------------------------------------

## Coluna redonda (cx/cz contínuos: centro de uma pegada de 8 é 4.0; do topo é 0.0).
static func _cil(v: VoxelBuilder, cx: float, cz: float, r: float, y0: int, y1: int, cor: Color, brilho := 0.0, rug := 0.85) -> void:
	for x in range(floori(cx - r) - 1, ceili(cx + r) + 1):
		for z in range(floori(cz - r) - 1, ceili(cz + r) + 1):
			if Vector2(x + 0.5 - cx, z + 0.5 - cz).length() <= r:
				v.caixa(Vector3i(x, y0, z), Vector3i(x, y1, z), cor, brilho, rug)


## Anel horizontal (r0..r1). falha > 0 deixa buracos regulares.
static func _anel(v: VoxelBuilder, cx: float, cz: float, r0: float, r1: float, y: int, cor: Color, brilho := 0.0, falha := 0, rug := 0.85) -> void:
	for x in range(floori(cx - r1) - 1, ceili(cx + r1) + 1):
		for z in range(floori(cz - r1) - 1, ceili(cz + r1) + 1):
			var d := Vector2(x + 0.5 - cx, z + 0.5 - cz)
			if d.length() > r1 or d.length() < r0:
				continue
			if falha > 0 and int(floor((d.angle() + PI) / TAU * 24.0)) % falha == 0:
				continue
			v.por(Vector3i(x, y, z), cor, brilho, rug)


## Cano/tubo ao longo de +Z, quadrado (lado 2), com anéis.
static func _cano(v: VoxelBuilder, x: int, y: int, z0: int, z1: int, cor: Color, anel: Color, rug := 0.35) -> void:
	v.caixa(Vector3i(x, y, z0), Vector3i(x + 1, y + 1, z1), cor, 0.0, rug)
	v.caixa(Vector3i(x, y, z1), Vector3i(x + 1, y + 1, z1), anel, 0.0, 0.3)
	v.caixa(Vector3i(x - 1 if z1 - z0 > 4 else x, y, z1 - 1), Vector3i(x + 1, y + 1, z1 - 1), anel, 0.0, 0.3)
	v.esvaziar(Vector3i(x, y, z1), Vector3i(x, y, z1))


## Roda de lado (eixo X) de raio ~1.5.
static func _roda(v: VoxelBuilder, x: int, y: int, z: int, cor: Color) -> void:
	for dy in range(-1, 2):
		for dz in range(-1, 2):
			if absi(dy) + absi(dz) < 2 or (dy == 0 or dz == 0):
				v.por(Vector3i(x, y + dy, z + dz), cor if (dy + dz) % 2 == 0 else cor.darkened(0.25))


## Telhado em cone (para os topos, centrado).
static func _cone(v: VoxelBuilder, raio: float, y: int, altura: int, cor: Color, listras := true) -> void:
	for k in altura:
		var r := raio * (1.0 - float(k) / float(altura)) + 0.3
		for x in range(floori(-r) - 1, ceili(r) + 1):
			for z in range(floori(-r) - 1, ceili(r) + 1):
				if Vector2(x + 0.5, z + 0.5).length() <= r:
					var c := cor.darkened(0.08 * float(k % 2)) if listras else cor
					v.por(Vector3i(x, y + k, z), c)


static func _bandeirola(v: VoxelBuilder, x: int, y: int, z: int, cor: Color, haste: Color, alto := 4) -> void:
	v.caixa(Vector3i(x, y, z), Vector3i(x, y + alto, z), haste)
	v.caixa(Vector3i(x + 1, y + alto - 1, z), Vector3i(x + 2, y + alto, z), cor)
	v.por(Vector3i(x + 3, y + alto, z), cor.darkened(0.2))


static func _sacos(v: VoxelBuilder, x0: int, z0: int, x1: int, z1: int, y: int, camadas := 1) -> void:
	for k in camadas:
		for x in range(x0, x1 + 1):
			for z in range(z0, z1 + 1):
				if x == x0 or x == x1 or z == z0 or z == z1:
					v.por(Vector3i(x, y + k, z), GuerraVoxel.AREIA.darkened(0.1 * float((x + z + k) % 2)))


# --- Corpo ---------------------------------------------------------------------------

## Monta o corpo da torre comum `tipo` na arquitetura da facção. Devolve a
## altura (em voxels) onde o topo encaixa.
static func corpo(v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color, faccao: String, tipo: String) -> int:
	var alto: int = ALTO.get(tipo, 12)
	var h := 0
	match faccao:
		"goblins": h = _corpo_goblins(v, w, d, pal, cor, alto)
		"magicos": h = _corpo_magicos(v, w, d, pal, cor, alto + 1)
		"corrompidos": h = _corpo_corrompidos(v, w, d, pal, cor, alto)
		"afogados": h = _corpo_afogados(v, w, d, pal, cor, alto)
		"forjados": h = _corpo_forjados(v, w, d, pal, cor, alto)
		"feras": h = _corpo_feras(v, w, d, pal, cor, alto)
		"specops": h = _corpo_specops(v, w, d, pal, cor, alto)
		_: h = _corpo_humanos(v, w, d, pal, cor, alto)
	_domar_brilho(v)
	return h


## O glow do jogo é forte: peças grandes acesas estouram em branco. Baixa o
## brilho de tudo e limita o máximo (as pontinhas continuam acesas).
static func _domar_brilho(v: VoxelBuilder) -> void:
	for p: Vector3i in v.voxels:
		var dados: Array = v.voxels[p]
		if float(dados[1]) > 0.0:
			dados[1] = minf(float(dados[1]) * 0.55, 1.3)


## Torre de pedra com contrafortes, setteiras, mata-cães de madeira e estandarte.
static func _corpo_humanos(v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color, alto: int) -> int:
	v.caixa(Vector3i(0, 0, 0), Vector3i(w - 1, 0, d - 1), pal["base"])
	v.caixa(Vector3i(1, 1, 1), Vector3i(w - 2, alto - 3, d - 2), pal["parede"])
	v.caixa(Vector3i(1, 1, 1), Vector3i(w - 2, 2, d - 2), pal["pedra"])
	for c: Vector2i in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, d - 1), Vector2i(w - 1, d - 1)]:
		v.caixa(Vector3i(c.x, 1, c.y), Vector3i(c.x, alto / 2, c.y), pal["pedra"])
		v.por(Vector3i(c.x, alto / 2 + 1, c.y), pal["pedra"].lightened(0.1))
	# setteiras nos quatro lados
	for y in [4, 7]:
		if y + 1 >= alto - 3:
			continue
		for p: Vector3i in [Vector3i(w / 2 - 1, y, d - 2), Vector3i(w / 2, y, 1), Vector3i(1, y, d / 2 - 1), Vector3i(w - 2, y, d / 2)]:
			v.caixa(p, p + Vector3i(0, 1, 0), pal["janela"])
	# mata-cães: plataforma de madeira saliente com mãos-francesas
	v.caixa(Vector3i(0, alto - 2, 0), Vector3i(w - 1, alto - 2, d - 1), pal["madeira"])
	for i in w:
		if i % 2 == 0:
			for p: Vector3i in [Vector3i(i, alto - 3, 0), Vector3i(i, alto - 3, d - 1), Vector3i(0, alto - 3, i), Vector3i(w - 1, alto - 3, i)]:
				v.por(p, pal["madeira"].darkened(0.25))
	v.caixa(Vector3i(0, alto - 1, 0), Vector3i(w - 1, alto - 1, d - 1), pal["pedra"])
	v.esvaziar(Vector3i(1, alto - 1, 1), Vector3i(w - 2, alto - 1, d - 2))
	v.caixa(Vector3i(1, alto - 1, 1), Vector3i(w - 2, alto - 1, d - 2), pal["madeira"].lightened(0.08))
	for x in w:
		for z in d:
			if (x == 0 or x == w - 1 or z == 0 or z == d - 1) and (x + z) % 2 == 0:
				v.por(Vector3i(x, alto, z), pal["pedra"])
	# estandarte do dono pendurado na frente
	v.caixa(Vector3i(w / 2 - 1, alto - 7, d - 1), Vector3i(w / 2, alto - 3, d - 1), cor)
	v.por(Vector3i(w / 2 - 1, alto - 8, d - 1), cor.darkened(0.25))
	v.por(Vector3i(w / 2, alto - 6, d - 1), pal["detalhe"], 0.3)
	return alto


## Andaime torto de madeira, chapas de sucata pregadas, escada de corda e lampião.
static func _corpo_goblins(v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color, alto: int) -> int:
	var mad: Color = pal["madeira"]
	v.caixa(Vector3i(0, 0, 0), Vector3i(w - 1, 0, d - 1), pal["base"])
	var cantos: Array[Vector2i] = [Vector2i(1, 1), Vector2i(w - 2, 1), Vector2i(1, d - 2), Vector2i(w - 2, d - 2)]
	for i in cantos.size():
		var c := cantos[i]
		var torto := 1 if i % 2 == 0 else 0  # metade das pernas entorta para dentro
		v.caixa(Vector3i(c.x, 1, c.y), Vector3i(c.x, alto / 2, c.y), mad)
		var cx := c.x + (torto if c.x < w / 2 else -torto)
		v.caixa(Vector3i(cx, alto / 2, c.y), Vector3i(cx, alto - 2, c.y), mad.darkened(0.08))
	# travessas em X em dois lados
	v.linha(Vector3(1.5, 2, 1.5), Vector3(w - 1.5, alto - 3, 1.5), mad.darkened(0.2))
	v.linha(Vector3(w - 1.5, 2, d - 1.5), Vector3(1.5, alto - 3, d - 1.5), mad.darkened(0.2))
	v.linha(Vector3(1.5, alto * 0.5, 1.5), Vector3(1.5, alto - 3, d - 1.5), mad.darkened(0.15))
	# miolo: caixote de tábuas tortas
	v.caixa(Vector3i(2, 1, 2), Vector3i(w - 3, alto / 2 - 1, d - 3), pal["parede"])
	v.caixa(Vector3i(2, 3, 2), Vector3i(w - 3, 3, d - 3), mad.darkened(0.3))
	# chapas de sucata
	v.caixa(Vector3i(2, 2, d - 3), Vector3i(3, 4, d - 3), pal["detalhe"], 0.0, 0.4)
	v.caixa(Vector3i(w - 3, alto / 2 - 3, 2), Vector3i(w - 3, alto / 2 - 1, 3), Color("#8a5a3a"), 0.0, 0.5)
	# plataforma de tábuas (algumas faltando)
	for x in w:
		for z in d:
			if VoxelBuilder.aleatorio(Vector3i(x, alto, z), 5) < 0.1 and x > 0 and x < w - 1 and z > 0 and z < d - 1:
				continue
			v.por(Vector3i(x, alto - 1, z), mad.lightened(0.12 * float((x * 3 + z) % 3) - 0.05))
	# estacas afiadas nos cantos da plataforma
	for c: Vector2i in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, d - 1), Vector2i(w - 1, d - 1)]:
		v.caixa(Vector3i(c.x, alto, c.y), Vector3i(c.x, alto + 1, c.y), mad.lightened(0.15))
		v.por(Vector3i(c.x, alto + 2, c.y), Color("#c8b890"))
	# escada de corda na frente e lampião pendurado
	for y in range(1, alto - 1, 2):
		v.por(Vector3i(w / 2, y, d - 1), Color("#8a6a42"))
	v.por(Vector3i(w - 1, alto - 2, d / 2), FERRO)
	v.por(Vector3i(w - 1, alto - 3, d / 2), Color("#ffb02e"), 2.2)
	# trapo com a cor do dono e barril no pé
	v.caixa(Vector3i(0, alto - 4, 2), Vector3i(0, alto - 2, 3), cor)
	v.caixa(Vector3i(w - 1, 1, d - 2), Vector3i(w - 1, 2, d - 1), Color("#6b4a2a"))
	v.por(Vector3i(w - 1, 2, d - 2), FERRO)
	return alto


## Agulha de mármore com faixas de runas, anel de ouro flutuando e cristais.
static func _corpo_magicos(v: VoxelBuilder, w: int, d: int, pal: Dictionary, _cor: Color, alto: int) -> int:
	var c := w * 0.5
	v.caixa(Vector3i(0, 0, 0), Vector3i(w - 1, 0, d - 1), pal["base"])
	_cil(v, c, c, 3.9, 1, 1, pal["pedra"])
	_cil(v, c, c, 3.3, 2, 2, MARMORE)
	for y in range(3, alto - 1):
		var r := 2.7 - 0.5 * float(y) / float(alto)
		_cil(v, c, c, r, y, y, MARMORE if y % 4 != 1 else CIANO, 0.0 if y % 4 != 1 else 0.6, 0.3)
	# anel de ouro solto em volta (não encosta na coluna)
	_anel(v, c, c, 3.3, 4.1, int(alto * 0.55), OURO, 0.15, 4, 0.3)
	# coroa no alto com ameias pontudas e pontas que brilham
	_cil(v, c, c, 3.4, alto - 1, alto - 1, pal["pedra"].lightened(0.2))
	for k in 8:
		var a := TAU * k / 8.0
		var p := Vector3i(floori(c + cos(a) * 3.0), alto, floori(c + sin(a) * 3.0))
		v.por(p, MARMORE)
		v.por(p + Vector3i(0, 1, 0), CIANO, 1.0, 0.2)
	# cristais flutuando nos cantos
	for q: Vector2 in [Vector2(0.6, 0.6), Vector2(w - 0.6, 0.6), Vector2(0.6, d - 0.6), Vector2(w - 0.6, d - 0.6)]:
		v.cristal(Vector3(q.x, alto * 0.35, q.y), Vector3.UP, 2.0, 0.25, CIANO, 0.7)
	return alto


## Agulha irregular de obsidiana, costelas de osso, espetos e chifres na coroa.
static func _corpo_corrompidos(v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color, alto: int) -> int:
	var c := w * 0.5
	v.caixa(Vector3i(0, 0, 0), Vector3i(w - 1, 0, d - 1), pal["base"])
	for y in range(1, alto - 1):
		var r := 3.2 - 1.0 * float(y) / float(alto)
		for x in w:
			for z in d:
				var dd := Vector2(x + 0.5 - c, z + 0.5 - c).length()
				var h := VoxelBuilder.aleatorio(Vector3i(x, y / 2, z), 41)
				if dd <= r + (h - 0.5) * 1.1:
					v.por(Vector3i(x, y, z), pal["parede"] if h > 0.25 else pal["pedra"])
	# costelas: arcos de osso dos cantos até o meio da torre
	for q: Vector2 in [Vector2(0.5, 0.5), Vector2(w - 0.5, 0.5), Vector2(0.5, d - 0.5), Vector2(w - 0.5, d - 0.5)]:
		var dentro := Vector2(c, c) + (q - Vector2(c, c)) * 0.55
		v.linha(Vector3(q.x, 1, q.y), Vector3(q.x, alto * 0.35, q.y), OSSO)
		v.linha(Vector3(q.x, alto * 0.35, q.y), Vector3(dentro.x, alto * 0.62, dentro.y), OSSO.darkened(0.08))
	# espetos para fora
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		var y := 3 + (k * 3) % (alto - 5)
		var b := Vector3(c + cos(a) * 2.2, y, c + sin(a) * 2.2)
		v.linha(b, b + Vector3(cos(a) * 1.6, 0.8, sin(a) * 1.6), OSSO.darkened(0.15))
	# plataforma e chifres
	_cil(v, c, c, 3.6, alto - 1, alto - 1, pal["pedra"])
	for q: Vector2 in [Vector2(1, 1), Vector2(w - 1, 1), Vector2(1, d - 1), Vector2(w - 1, d - 1)]:
		var fora := (q - Vector2(c, c)).normalized()
		v.linha(Vector3(q.x, alto, q.y), Vector3(q.x + fora.x * 0.8, alto + 3, q.y + fora.y * 0.8), OSSO)
	# olho que brilha na frente e a marca do dono
	v.caixa(Vector3i(w / 2 - 1, alto - 4, d - 2), Vector3i(w / 2, alto - 4, d - 2), pal["brilho"], 2.4)
	v.por(Vector3i(w / 2 - 1, alto - 6, d - 2), cor)
	v.por(Vector3i(w / 2, alto - 6, d - 2), cor)
	return alto


## Farol em ruínas: listras gastas, cracas, escotilhas acesas, corais e algas.
static func _corpo_afogados(v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color, alto: int) -> int:
	var c := w * 0.5
	v.caixa(Vector3i(0, 0, 0), Vector3i(w - 1, 0, d - 1), pal["base"])
	_cil(v, c, c, 3.6, 1, 1, pal["pedra"])
	var creme := Color("#c8c4a8")
	for y in range(2, alto - 1):
		var r := 2.9 - 0.4 * float(y) / float(alto)
		_cil(v, c, c, r, y, y, pal["parede"] if (y / 2) % 2 == 0 else creme)
	# cracas e conchas espalhadas
	for p: Vector3i in v.voxels.keys():
		var h := VoxelBuilder.aleatorio(p, 53)
		if p.y > 1 and h > 0.9 and v.exposto(p):
			v.pintar(p, Color("#d8d4c0") if h > 0.95 else pal["detalhe"])
	# escotilhas acesas
	for y in [4, alto - 4]:
		for p: Vector3i in [Vector3i(floori(c) - 1, y, d - 2), Vector3i(floori(c), y, 1)]:
			v.pintar(p, VERDE_AGUA, 2.0)
			v.pintar(p + Vector3i(1, 0, 0), VERDE_AGUA, 2.0)
	# corais no pé
	for q: Vector3 in [Vector3(1, 1, 2), Vector3(w - 2, 1, d - 2), Vector3(2, 1, d - 1)]:
		var cc := CORAL if int(q.x) % 2 == 0 else CORAL_2
		v.linha(q, q + Vector3(0, 3, 0), cc)
		v.linha(q + Vector3(0, 2, 0), q + Vector3(1, 3.5, 0), cc)
		v.linha(q + Vector3(0, 1, 0), q + Vector3(-1, 2.5, 0.5), cc.lightened(0.1))
	# plataforma com corrimão quebrado e algas penduradas
	_cil(v, c, c, 3.7, alto - 1, alto - 1, pal["madeira"])
	_anel(v, c, c, 3.0, 3.7, alto, pal["madeira"].darkened(0.15), 0.0, 3)
	for k in 7:
		var a := TAU * k / 7.0
		var x := floori(c + cos(a) * 3.4)
		var z := floori(c + sin(a) * 3.4)
		var comp := 2 + k % 3
		v.caixa(Vector3i(x, alto - 1 - comp, z), Vector3i(x, alto - 2, z), ALGA.lightened(0.05 * float(k % 2)))
	v.caixa(Vector3i(floori(c) - 1, 2, d - 1), Vector3i(floori(c), 4, d - 1), cor)
	return alto


## Torre de ferro rebitado, cintas de latão, canos por fora, engrenagem e chaminé.
static func _corpo_forjados(v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color, alto: int) -> int:
	var placa := Color("#6a6460")
	v.caixa(Vector3i(0, 0, 0), Vector3i(w - 1, 0, d - 1), pal["base"])
	v.caixa(Vector3i(1, 1, 1), Vector3i(w - 2, alto - 2, d - 2), placa, 0.0, 0.45)
	for c: Vector2i in [Vector2i(1, 1), Vector2i(w - 2, 1), Vector2i(1, d - 2), Vector2i(w - 2, d - 2)]:
		v.esvaziar(Vector3i(c.x, 2, c.y), Vector3i(c.x, alto - 3, c.y))  # quinas chanfradas
	for y in range(2, alto - 1, 4):
		v.caixa(Vector3i(1, y, 1), Vector3i(w - 2, y, d - 2), BRONZE, 0.0, 0.3)
		for x in range(1, w - 1, 2):  # rebites
			v.pintar(Vector3i(x, y + 1, d - 2), Color("#9a948c"))
			v.pintar(Vector3i(x, y + 1, 1), Color("#9a948c"))
	# canos de cobre subindo por fora
	v.caixa(Vector3i(0, 1, 2), Vector3i(0, alto - 2, 2), COBRE, 0.0, 0.3)
	v.caixa(Vector3i(0, alto - 3, 2), Vector3i(0, alto - 3, 4), COBRE, 0.0, 0.3)
	v.caixa(Vector3i(w - 1, 1, d - 3), Vector3i(w - 1, alto - 4, d - 3), COBRE, 0.0, 0.3)
	# engrenagem de lado
	_engrenagem_x(v, w - 1, alto / 2, 3, 2.2, BRONZE)
	# fornalha acesa na frente
	v.caixa(Vector3i(w / 2 - 1, 2, d - 2), Vector3i(w / 2, 3, d - 2), BRASA, 1.8)
	v.caixa(Vector3i(w / 2 - 1, 4, d - 2), Vector3i(w / 2, 4, d - 2), FERRO)
	# chaminé no canto com brasa
	v.caixa(Vector3i(w - 2, alto - 1, d - 2), Vector3i(w - 1, alto + 2, d - 1), FERRO, 0.0, 0.4)
	v.caixa(Vector3i(w - 2, alto + 3, d - 2), Vector3i(w - 1, alto + 3, d - 1), BRONZE, 0.0, 0.3)
	v.por(Vector3i(w - 2, alto + 3, d - 2), BRASA, 2.0)
	# plataforma de chapa com corrimão
	v.caixa(Vector3i(0, alto - 1, 0), Vector3i(w - 1, alto - 1, d - 1), FERRO_CLARO, 0.0, 0.4)
	for x in range(0, w, 3):
		v.por(Vector3i(x, alto, 0), FERRO)
	v.caixa(Vector3i(1, alto - 3, d - 1), Vector3i(2, alto - 2, d - 1), cor)
	return alto


static func _engrenagem_x(v: VoxelBuilder, x: int, cy: int, cz: int, r: float, cor: Color) -> void:
	for y in range(cy - 3, cy + 4):
		for z in range(cz - 3, cz + 4):
			var p := Vector2(y + 0.5 - (cy + 0.5), z + 0.5 - (cz + 0.5))
			var dente := int(floor((p.angle() + PI) / TAU * 8.0)) % 2 == 0
			var rr := r + (0.8 if dente else 0.0)
			if p.length() <= rr and p.length() >= 0.8:
				v.por(Vector3i(x, y, z), cor, 0.0, 0.3)
	v.por(Vector3i(x, cy, cz), FERRO)


## Tronco vivo com raízes, rosto entalhado, couro esticado, presas e saia de palha.
static func _corpo_feras(v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color, alto: int) -> int:
	var c := w * 0.5
	v.caixa(Vector3i(0, 0, 0), Vector3i(w - 1, 0, d - 1), pal["base"])
	for x in w:
		for z in d:
			var p := Vector2(x + 0.5 - c, z + 0.5 - c)
			var dd := p.length()
			var sulco := int(floor((p.angle() + PI) / TAU * 10.0)) % 2 == 0
			if dd <= 2.7:
				v.caixa(Vector3i(x, 1, z), Vector3i(x, alto - 2, z), CASCA.darkened(0.12 if sulco else 0.0))
			elif dd <= 3.9 and (x + z) % 3 == 0:
				v.caixa(Vector3i(x, 1, z), Vector3i(x, 1 + (x * z) % 2, z), CASCA.darkened(0.2))  # raízes
	# rosto entalhado
	var f := d - 2
	v.pintar(Vector3i(floori(c) - 2, alto - 5, f), Color("#ff7a4a"), 2.2)
	v.pintar(Vector3i(floori(c) + 1, alto - 5, f), Color("#ff7a4a"), 2.2)
	for x in range(floori(c) - 1, floori(c) + 1):
		v.pintar(Vector3i(x, alto - 7, f), Color("#1e140c"))
	# couro esticado nos lados entre varas
	for lado: int in [0, w - 1]:
		v.caixa(Vector3i(lado, 3, 1), Vector3i(lado, 3, d - 2), pal["madeira"])
		v.caixa(Vector3i(lado, 6, 1), Vector3i(lado, 6, d - 2), pal["madeira"])
		v.caixa(Vector3i(lado, 4, 2), Vector3i(lado, 5, d - 3), COURO.darkened(0.08 * float(lado % 2)))
		v.por(Vector3i(lado, 4, d / 2), cor)
	# presas cruzadas na frente
	v.linha(Vector3(1, 3, d - 0.5), Vector3(c, 5.5, d + 0.5), OSSO)
	v.linha(Vector3(w - 1, 3, d - 0.5), Vector3(c, 5.5, d + 0.5), OSSO)
	# plataforma com saia de palha caindo
	_cil(v, c, c, 3.6, alto - 1, alto - 1, pal["madeira"])
	_anel(v, c, c, 3.0, 4.2, alto - 2, PALHA.darkened(0.1))
	_anel(v, c, c, 3.6, 4.6, alto - 3, PALHA.darkened(0.2), 0.0, 5)
	# penas penduradas
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var x := floori(c + cos(a) * 4.0)
		var z := floori(c + sin(a) * 4.0)
		v.por(Vector3i(x, alto - 4, z), Color("#c83a2a") if k % 2 == 0 else Color("#f0ece0"))
	return alto


## Casamata de concreto embaixo e torre de treliça de aço em cima, com
## plataforma de grade, sacos de areia, holofote e antena.
static func _corpo_specops(v: VoxelBuilder, w: int, d: int, _pal: Dictionary, cor: Color, alto: int) -> int:
	v.caixa(Vector3i(0, 0, 0), Vector3i(w - 1, 0, d - 1), CONCRETO.darkened(0.25))
	v.caixa(Vector3i(0, 1, 0), Vector3i(w - 1, 3, d - 1), CONCRETO)
	for x in range(1, w - 1):  # seteira contínua
		v.pintar(Vector3i(x, 2, 0), Color("#1a1e1e"))
		v.pintar(Vector3i(x, 2, d - 1), Color("#1a1e1e"))
	v.caixa(Vector3i(0, 3, 0), Vector3i(w - 1, 3, d - 1), CONCRETO.lightened(0.08))
	var pernas: Array[Vector2i] = [Vector2i(1, 1), Vector2i(w - 2, 1), Vector2i(1, d - 2), Vector2i(w - 2, d - 2)]
	for p in pernas:
		v.caixa(Vector3i(p.x, 4, p.y), Vector3i(p.x, alto - 2, p.y), GuerraVoxel.ACO_ESC, 0.0, 0.4)
	# treliça em X nos quatro lados
	for y0 in range(4, alto - 3, 4):
		var y1 := mini(y0 + 4, alto - 2)
		v.linha(Vector3(1.5, y0, 1.5), Vector3(w - 1.5, y1, 1.5), GuerraVoxel.ACO)
		v.linha(Vector3(w - 1.5, y0, d - 1.5), Vector3(1.5, y1, d - 1.5), GuerraVoxel.ACO)
		v.linha(Vector3(1.5, y0, d - 1.5), Vector3(1.5, y1, 1.5), GuerraVoxel.ACO)
		v.linha(Vector3(w - 1.5, y0, 1.5), Vector3(w - 1.5, y1, d - 1.5), GuerraVoxel.ACO)
	# rede de camuflagem em retalhos
	for y in range(5, alto - 2):
		for x in range(1, w - 1):
			var h := VoxelBuilder.aleatorio(Vector3i(x, y, 0), 61)
			if h > 0.72:
				v.por(Vector3i(x, y, 1), GuerraVoxel.OLIVA if h > 0.86 else GuerraVoxel.OLIVA_ESC)
	# escada na frente
	for y in range(4, alto - 1):
		v.por(Vector3i(w / 2, y, d - 1), GuerraVoxel.ACO_ESC if y % 2 == 0 else GuerraVoxel.ACO)
	# plataforma, sacos de areia, holofote e antena
	v.caixa(Vector3i(0, alto - 1, 0), Vector3i(w - 1, alto - 1, d - 1), GuerraVoxel.ACO, 0.0, 0.45)
	_sacos(v, 0, 0, w - 1, d - 1, alto)
	v.esvaziar(Vector3i(w / 2 - 1, alto, d - 1), Vector3i(w / 2, alto, d - 1))
	v.caixa(Vector3i(w - 1, alto + 1, d - 1), Vector3i(w - 1, alto + 1, d - 1), Color("#fff0c0"), 2.4)
	v.caixa(Vector3i(0, alto + 1, 0), Vector3i(0, alto + 5, 0), GuerraVoxel.ACO_ESC)
	v.por(Vector3i(0, alto + 6, 0), Color("#ff3a2a"), 2.5)
	v.caixa(Vector3i(w - 1, 1, 2), Vector3i(w - 1, 2, 3), cor)
	return alto


# --- Topo (arma) ------------------------------------------------------------------

static func topo(tipo: String, pal: Dictionary, cor: Color, faccao: String) -> VoxelBuilder:
	var t := VoxelBuilder.new(EstruturasVoxel.T)
	t.variacao = 0.06
	match faccao:
		"goblins": _topo_goblins(t, tipo, pal, cor)
		"magicos": _topo_magicos(t, tipo, pal, cor)
		"corrompidos": _topo_corrompidos(t, tipo, pal, cor)
		"afogados": _topo_afogados(t, tipo, pal, cor)
		"forjados": _topo_forjados(t, tipo, pal, cor)
		"feras": _topo_feras(t, tipo, pal, cor)
		"specops": _topo_specops(t, tipo, pal, cor)
		_: _topo_humanos(t, tipo, pal, cor)
	_domar_brilho(t)
	return t


static func _topo_humanos(t: VoxelBuilder, tipo: String, pal: Dictionary, cor: Color) -> void:
	var mad: Color = pal["madeira"]
	match tipo:
		"torre_flechas", "posto_guarda":
			t.caixa(Vector3i(-3, 0, -3), Vector3i(2, 0, 2), mad.lightened(0.1))
			for c: Vector2i in [Vector2i(-3, -3), Vector2i(2, -3), Vector2i(-3, 2), Vector2i(2, 2)]:
				t.caixa(Vector3i(c.x, 1, c.y), Vector3i(c.x, 4, c.y), mad)
			t.caixa(Vector3i(-3, 2, -3), Vector3i(2, 2, -3), mad.darkened(0.2))  # guarda-corpo
			_cone(t, 4.2, 5, 5, cor)
			t.caixa(Vector3i(-1, 10, -1), Vector3i(0, 10, 0), OURO, 0.3, 0.3)
			_bandeirola(t, 0, 11, 0, cor, mad, 3 if tipo == "torre_flechas" else 5)
		"torre_balista":
			t.caixa(Vector3i(-2, 0, -3), Vector3i(1, 1, 2), mad)
			_roda(t, -3, 1, -1, mad.darkened(0.1))
			_roda(t, 2, 1, -1, mad.darkened(0.1))
			t.caixa(Vector3i(-1, 2, -4), Vector3i(0, 2, 5), mad.lightened(0.05))
			t.linha(Vector3(-0.5, 3, 3.5), Vector3(-5, 3, 1.5), mad.darkened(0.25))
			t.linha(Vector3(0.5, 3, 3.5), Vector3(5, 3, 1.5), mad.darkened(0.25))
			t.linha(Vector3(-5, 3, 1.5), Vector3(0, 3, -1.5), Color("#e8e0d0"))
			t.linha(Vector3(5, 3, 1.5), Vector3(0, 3, -1.5), Color("#e8e0d0"))
			t.caixa(Vector3i(-1, 3, -2), Vector3i(0, 3, 6), Color("#a0a4aa"), 0.0, 0.3)
			t.caixa(Vector3i(-2, 2, 4), Vector3i(1, 2, 4), BRONZE, 0.0, 0.3)
		"torre_geada":
			for c: Vector2i in [Vector2i(-3, -3), Vector2i(2, -3), Vector2i(-3, 2), Vector2i(2, 2)]:
				t.caixa(Vector3i(c.x, 0, c.y), Vector3i(c.x, 6, c.y), FERRO, 0.0, 0.4)
			_anel(t, 0, 0, 3.0, 3.8, 1, FERRO, 0.0, 0, 0.4)
			_anel(t, 0, 0, 3.0, 3.8, 6, FERRO, 0.0, 0, 0.4)
			t.cristal(Vector3(0, 1, 0), Vector3.UP, 7.0, 1.7, Color("#7ccbec"), 1.0)
			t.cristal(Vector3(1.2, 1.5, 0.4), Vector3(0.6, 1, 0.2), 3.5, 0.7, CIANO, 1.6)
			t.por(Vector3i(0, 8, 0), Color("#ffffff"), 2.5)
		"torre_chamas":
			_cil(t, 0, 0, 2.6, 0, 1, FERRO, 0.0, 0.4)
			_cil(t, 0, 0, 2.0, 2, 2, Color("#ff7a1a"), 2.6, 0.3)
			t.esfera(Vector3(0, 3.5, 0), 1.4, Color("#ffb03a"), 3.0, 0.2)
			# cabeça de dragão de bronze cuspindo para a frente
			t.caixa(Vector3i(-1, 1, 2), Vector3i(0, 3, 5), BRONZE, 0.0, 0.3)
			t.caixa(Vector3i(-1, 3, 3), Vector3i(0, 3, 4), BRONZE.darkened(0.2), 0.0, 0.3)
			t.por(Vector3i(-1, 3, 5), Color("#ff3a1a"), 2.0)
			t.por(Vector3i(0, 3, 5), Color("#ff3a1a"), 2.0)
			t.caixa(Vector3i(-1, 1, 6), Vector3i(0, 2, 6), Color("#ffd23f"), 3.0)
		"torre_canhao":
			t.caixa(Vector3i(-2, 0, -3), Vector3i(1, 1, 2), mad)
			_roda(t, -3, 1, 1, mad.darkened(0.15))
			_roda(t, 2, 1, 1, mad.darkened(0.15))
			_roda(t, -3, 1, -2, mad.darkened(0.15))
			_roda(t, 2, 1, -2, mad.darkened(0.15))
			t.caixa(Vector3i(-1, 2, -3), Vector3i(0, 3, 4), BRONZE, 0.0, 0.25)
			t.caixa(Vector3i(-2, 2, 4), Vector3i(1, 4, 5), BRONZE.lightened(0.1), 0.0, 0.25)
			t.esvaziar(Vector3i(-1, 3, 5), Vector3i(0, 3, 5))
			t.caixa(Vector3i(-2, 1, -3), Vector3i(1, 4, -3), BRONZE.darkened(0.1), 0.0, 0.25)
			t.caixa(Vector3i(-1, 3, -2), Vector3i(0, 3, 1), BRONZE.darkened(0.15), 0.0, 0.25)
		"torre_raios":
			t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 5, 0), Color("#7a6a4a"), 0.0, 0.3)
			for y in [1, 3, 5]:
				_anel(t, 0, 0, 1.2, 2.4 - y * 0.15, y, COBRE, 0.0, 0, 0.3)
			t.esfera(Vector3(0, 8, 0), 1.8, Color("#9fd8ff"), 3.0, 0.15)
		"torre_morteiro":
			t.caixa(Vector3i(-3, 0, -3), Vector3i(2, 1, 2), mad)
			for k in 6:
				t.caixa(Vector3i(-2, 2 + k, -2 + k / 2), Vector3i(1, 2 + k, 1 + k / 2), BRONZE.darkened(0.15), 0.0, 0.3)
			t.caixa(Vector3i(-1, 7, 1), Vector3i(0, 7, 2), Color("#1a1a1e"))
			t.caixa(Vector3i(-3, 2, -3), Vector3i(-2, 3, -2), Color("#2a2a2e"))
		"torre_reparo":
			t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 4, 0), mad)
			t.caixa(Vector3i(-1, 5, -1), Vector3i(0, 5, 4), mad.darkened(0.1))
			t.caixa(Vector3i(-2, 3, 4), Vector3i(1, 4, 5), Color("#8a929c"), 0.0, 0.3)
			t.esfera(Vector3(0, 7.5, 0), 1.1, Color("#6aff9a"), 2.5, 0.2)
			_bandeirola(t, -3, 0, -3, cor, mad, 5)


static func _topo_goblins(t: VoxelBuilder, tipo: String, pal: Dictionary, cor: Color) -> void:
	var mad: Color = pal["madeira"]
	var lata: Color = pal["detalhe"]
	var ferrugem := Color("#8a5a3a")
	match tipo:
		"torre_flechas", "posto_guarda":
			t.caixa(Vector3i(-3, 0, -3), Vector3i(2, 0, 2), mad.lightened(0.1))
			t.caixa(Vector3i(-3, 1, -3), Vector3i(-3, 5, -3), mad)
			t.caixa(Vector3i(2, 1, -3), Vector3i(2, 6, -3), mad)
			t.caixa(Vector3i(-3, 1, 2), Vector3i(-3, 3, 2), mad)
			t.caixa(Vector3i(2, 1, 2), Vector3i(2, 4, 2), mad)
			# telhado de chapa enferrujada, torto e remendado
			for x in range(-4, 4):
				for z in range(-4, 4):
					var y := 4 + (3 - z) / 3 + (1 if x == 2 else 0)
					t.por(Vector3i(x, y, z), lata if (x + z) % 3 != 0 else ferrugem, 0.0, 0.5)
			t.esfera(Vector3(-1, 8, -1), 0.9, OSSO)  # caveira de enfeite
			t.por(Vector3i(-1, 8, 0), Color("#1a1210"))
			_bandeirola(t, 2, 7, -3, cor, mad, 3 if tipo == "torre_flechas" else 5)
			t.caixa(Vector3i(-3, 1, 2), Vector3i(-2, 2, 3), Color("#6b4a2a"))  # caixote
		"torre_balista":
			t.caixa(Vector3i(-2, 0, -2), Vector3i(1, 1, 1), mad)
			t.caixa(Vector3i(-1, 2, -4), Vector3i(0, 2, 4), mad.darkened(0.1))
			t.linha(Vector3(-0.5, 3, 3.5), Vector3(-4, 4, 2), mad.lightened(0.1))  # braço torto
			t.linha(Vector3(0.5, 3, 3.5), Vector3(5, 2, 1), lata)  # braço de sucata
			t.linha(Vector3(-4, 4, 2), Vector3(0, 3, -2), Color("#a08060"))
			t.linha(Vector3(5, 2, 1), Vector3(0, 3, -2), Color("#a08060"))
			t.caixa(Vector3i(-1, 3, -1), Vector3i(0, 3, 6), FERRO, 0.0, 0.4)  # arpão
			t.caixa(Vector3i(-2, 3, 6), Vector3i(1, 3, 6), FERRO, 0.0, 0.4)
			_cil(t, 3, -2, 1.4, 0, 1, Color("#a08060"))  # rolo de corda
		"torre_geada":
			_cil(t, 0, 0, 2.4, 0, 3, Color("#6b4a2a"))  # barril
			_anel(t, 0, 0, 1.8, 2.5, 1, FERRO)
			_anel(t, 0, 0, 1.8, 2.5, 3, FERRO)
			t.esfera(Vector3(0, 5, 0), 2.0, Color("#cfeefa"), 0.8, 0.2)
			t.esfera(Vector3(0.8, 6.2, 0.5), 1.0, Color("#ffffff"), 0.6, 0.2)
			# ventilador atrás soprando o frio
			t.caixa(Vector3i(-1, 2, -4), Vector3i(0, 3, -3), FERRO)
			t.caixa(Vector3i(-3, 2, -5), Vector3i(2, 3, -5), lata, 0.0, 0.5)
			t.caixa(Vector3i(-1, 0, -5), Vector3i(0, 5, -5), lata.darkened(0.15), 0.0, 0.5)
		"torre_chamas":
			_cil(t, 0, -1, 2.2, 0, 4, Color("#9a3a2a"), 0.0, 0.5)  # tambor de combustível
			_anel(t, 0, -1, 1.6, 2.3, 2, lata)
			t.caixa(Vector3i(-1, 2, 1), Vector3i(0, 3, 5), FERRO, 0.0, 0.4)  # cano torto
			t.caixa(Vector3i(-1, 3, 5), Vector3i(0, 4, 6), FERRO, 0.0, 0.4)
			t.por(Vector3i(-1, 4, 7), Color("#ffd23f"), 3.0)
			t.por(Vector3i(0, 4, 7), Color("#ff8a2a"), 3.0)
			t.por(Vector3i(0, 5, -1), Color("#ffb02e"), 2.0)  # vazamento aceso
		"torre_canhao":
			t.caixa(Vector3i(-3, 0, -3), Vector3i(2, 1, 2), Color("#6b4a2a"))  # caixotes
			t.caixa(Vector3i(-2, 2, -2), Vector3i(1, 2, 1), mad.darkened(0.1))
			for z in range(-3, 5):  # cano de barril com cintas
				t.caixa(Vector3i(-1, 3, z), Vector3i(0, 4, z), FERRO if z % 3 == 0 else Color("#6b4a2a"), 0.0, 0.5)
			t.caixa(Vector3i(-2, 2, 5), Vector3i(1, 5, 5), FERRO, 0.0, 0.4)
			t.esvaziar(Vector3i(-1, 3, 5), Vector3i(0, 4, 5))
			t.por(Vector3i(-1, 5, -3), Color("#ffb02e"), 2.5)  # pavio
		"torre_raios":
			t.linha(Vector3(0, 0, 0), Vector3(0.5, 5, 0), lata)
			t.linha(Vector3(0.5, 5, 0), Vector3(-0.5, 8, 0.5), lata)
			for y in [2, 4, 6]:  # latas espetadas
				t.caixa(Vector3i(-1, y, -1), Vector3i(1, y, 0), ferrugem if y % 4 == 2 else lata, 0.0, 0.5)
			t.linha(Vector3(-3, 0, -2), Vector3(0, 5, 0), Color("#2a2a2a"))  # fios
			t.linha(Vector3(3, 0, 2), Vector3(0, 6, 0), Color("#2a2a2a"))
			t.esfera(Vector3(0, 9.5, 0.5), 1.4, Color("#b8ff5a"), 3.0, 0.2)
		"torre_morteiro":
			t.caixa(Vector3i(-3, 0, -3), Vector3i(2, 0, 2), mad)
			for k in 5:  # barril inclinado aberto
				_anel(t, 0, -1 + k * 0.5, 1.0, 2.2, 1 + k, Color("#6b4a2a") if k != 2 else FERRO)
			t.caixa(Vector3i(2, 1, -3), Vector3i(3, 2, -2), Color("#a89060"))  # sacos
		"torre_reparo":
			t.caixa(Vector3i(-2, 0, -2), Vector3i(1, 1, 1), mad)
			t.linha(Vector3(0, 2, 0), Vector3(0, 6, 3), lata)
			t.caixa(Vector3i(-1, 6, 3), Vector3i(1, 7, 4), FERRO, 0.0, 0.4)  # chave inglesa
			t.esfera(Vector3(-2, 3, -2), 1.0, Color("#8aff6a"), 2.2, 0.2)
			_bandeirola(t, 2, 0, -2, cor, mad, 5)


static func _topo_magicos(t: VoxelBuilder, tipo: String, _pal: Dictionary, cor: Color) -> void:
	match tipo:
		"torre_flechas", "posto_guarda":
			_cil(t, 0, 0, 3.6, 0, 0, MARMORE)
			for c: Vector2i in [Vector2i(-3, -3), Vector2i(2, -3), Vector2i(-3, 2), Vector2i(2, 2)]:
				t.caixa(Vector3i(c.x, 1, c.y), Vector3i(c.x, 4, c.y), MARMORE, 0.0, 0.3)
				t.por(Vector3i(c.x, 5, c.y), OURO, 0.4, 0.3)
			_cone(t, 4.0, 5, 8, cor)
			_anel(t, 0, 0, 2.6, 3.4, 7, OURO, 0.2, 0, 0.3)
			t.cristal(Vector3(0, 13.5, 0), Vector3.UP, 3.0, 0.8, CIANO, 2.2)
			if tipo == "posto_guarda":
				_bandeirola(t, -3, 5, -3, cor, OURO, 6)
		"torre_balista":
			_cil(t, 0, 0, 2.2, 0, 0, MARMORE)
			_anel(t, 0, 0, 0.0, 1.0, 1, OURO)
			# arco de ouro flutuando e a lança de luz
			for k in 11:
				var a := PI * (0.15 + 0.7 * float(k) / 10.0)
				t.por(Vector3i(floori(cos(a) * 5.0), 4, floori(2.5 - sin(a) * 2.5) + 2), OURO, 0.3, 0.3)
			t.caixa(Vector3i(-1, 4, -2), Vector3i(0, 4, 6), Color("#fff4c8"), 2.6, 0.2)
			t.por(Vector3i(-1, 4, 7), CIANO, 3.0)
			t.cristal(Vector3(0, 1, -2), Vector3.UP, 3.0, 0.6, CIANO, 1.6)
		"torre_geada":
			_cil(t, 0, 0, 2.4, 0, 0, MARMORE)
			for k in 6:  # floco de neve de cristais
				var a := TAU * k / 6.0
				t.cristal(Vector3(0, 5, 0), Vector3(cos(a), 0.35, sin(a)), 4.0, 0.7, Color("#8ad8f4"), 1.0)
			t.cristal(Vector3(0, 3, 0), Vector3.UP, 5.5, 1.2, CIANO, 1.8)
			_anel(t, 0, 0, 3.4, 4.0, 2, OURO, 0.2, 3, 0.3)
		"torre_chamas":
			_cil(t, 0, 0, 2.4, 0, 0, MARMORE)
			# giroscópio de ouro com a chama azul no meio
			for k in 16:
				var a := TAU * k / 16.0
				t.por(Vector3i(floori(cos(a) * 3.2), floori(4.5 + sin(a) * 3.2), 0), OURO, 0.3, 0.3)
				t.por(Vector3i(0, floori(4.5 + sin(a) * 2.6), floori(cos(a) * 2.6)), OURO.darkened(0.1), 0.3, 0.3)
			t.esfera(Vector3(0, 4.5, 0), 1.5, Color("#5ab0ff"), 3.2, 0.1)
			t.por(Vector3i(0, 4, 0), Color("#e0f4ff"), 3.5)
		"torre_canhao":
			_cil(t, 0, 0, 2.4, 0, 1, MARMORE)
			t.caixa(Vector3i(-1, 2, -3), Vector3i(0, 3, 4), MARMORE, 0.0, 0.3)
			for z in [-1, 1, 3]:
				t.caixa(Vector3i(-2, 1, z), Vector3i(1, 4, z), CIANO, 1.4, 0.2)
			t.caixa(Vector3i(-2, 1, 5), Vector3i(1, 4, 5), OURO, 0.3, 0.3)
			t.esvaziar(Vector3i(-1, 2, 5), Vector3i(0, 3, 5))
			t.cristal(Vector3(0, 3, -3), Vector3(0, 0.6, -1), 3.5, 1.0, CIANO, 1.8)
		"torre_raios":
			_cil(t, 0, 0, 1.6, 0, 2, MARMORE)
			for k in 18:
				var a := TAU * k / 18.0
				t.por(Vector3i(floori(cos(a) * 3.4), floori(7 + sin(a) * 3.4), 0), OURO, 0.3, 0.3)
				t.por(Vector3i(floori(cos(a) * 3.0), 7, floori(sin(a) * 3.0)), OURO.darkened(0.1), 0.3, 0.3)
			t.esfera(Vector3(0, 7.5, 0), 1.7, CIANO, 3.0, 0.1)
		"torre_morteiro":
			_cil(t, 0, 0, 3.0, 0, 1, MARMORE)
			for k in 5:
				_anel(t, 0, k * 0.4, 1.2, 2.2, 2 + k, MARMORE if k % 2 == 0 else CIANO, 0.0 if k % 2 == 0 else 1.4)
			t.esfera(Vector3(0, 6, 1.6), 0.9, Color("#ffe08a"), 3.0)
		"torre_reparo":
			_cil(t, 0, 0, 2.0, 0, 0, MARMORE)
			_anel(t, 0, 0, 2.4, 3.0, 4, OURO, 0.2, 0, 0.3)
			t.cristal(Vector3(0, 2, 0), Vector3.UP, 6.0, 1.1, Color("#8affc0"), 2.0)
			_bandeirola(t, -3, 0, -3, cor, OURO, 5)


static func _topo_corrompidos(t: VoxelBuilder, tipo: String, pal: Dictionary, cor: Color) -> void:
	var brilho: Color = pal["brilho"]
	var pedra: Color = pal["pedra"]
	match tipo:
		"torre_flechas", "posto_guarda":
			_cil(t, 0, 0, 3.4, 0, 0, pedra)
			# gaiola de costelas fechando em cima
			for k in 8:
				var a := TAU * k / 8.0
				var b := Vector3(cos(a) * 3.3, 1, sin(a) * 3.3)
				t.linha(b, Vector3(cos(a) * 3.0, 5, sin(a) * 3.0), OSSO)
				t.linha(Vector3(cos(a) * 3.0, 5, sin(a) * 3.0), Vector3(cos(a) * 1.0, 8, sin(a) * 1.0), OSSO.darkened(0.08))
			_cranio(t, Vector3(0, 9.5, 0), 1.6, brilho)
			if tipo == "posto_guarda":
				_bandeirola(t, -3, 1, -3, cor, OSSO, 6)
			else:
				t.por(Vector3i(0, 3, 0), cor, 0.4)
		"torre_balista":
			t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 1, 0), pedra)
			for z in range(-4, 6):  # espinha dorsal
				t.caixa(Vector3i(-1, 2, z), Vector3i(0, 2 + (1 if z % 2 == 0 else 0), z), OSSO.darkened(0.06 * float(z % 2)))
			t.linha(Vector3(-0.5, 3, 3.5), Vector3(-5, 4, 0.5), OSSO)  # costelas como braços
			t.linha(Vector3(0.5, 3, 3.5), Vector3(5, 4, 0.5), OSSO)
			t.linha(Vector3(-5, 4, 0.5), Vector3(0, 3, -2.5), brilho.darkened(0.2), 0.8)
			t.linha(Vector3(5, 4, 0.5), Vector3(0, 3, -2.5), brilho.darkened(0.2), 0.8)
			_cranio(t, Vector3(0, 2.5, 6.5), 1.2, brilho)
		"torre_geada":
			_cil(t, 0, 0, 2.6, 0, 0, pedra)
			var gelo_negro := Color("#5a3a7a")
			t.cristal(Vector3(0, 1, 0), Vector3.UP, 7.0, 1.6, gelo_negro, 0.8)
			t.cristal(Vector3(1.5, 1, 0.5), Vector3(0.5, 1, 0.3), 4.0, 0.9, Color("#8a5aba"), 1.4)
			t.cristal(Vector3(-1.5, 1, -0.8), Vector3(-0.6, 1, -0.2), 3.5, 0.8, Color("#8a5aba"), 1.4)
			t.por(Vector3i(0, 8, 0), brilho, 3.0)
		"torre_chamas":
			_cil(t, 0, 0, 2.6, 0, 0, pedra)
			_cranio(t, Vector3(0, 3.2, 0.5), 2.6, brilho)
			t.esfera(Vector3(0, 2.4, 3.2), 0.9, Color("#e0a0ff"), 3.2)  # boca em chamas
		"torre_canhao":
			_cil(t, 0, 0, 2.4, 0, 1, pedra)
			for z in range(-3, 5):  # cano de vértebras
				_anel_z(t, 0, 3, z, 1.0 if z % 2 == 0 else 1.6, OSSO.darkened(0.08 * float(z % 2)))
			_cranio(t, Vector3(0, 3.5, 5.6), 1.6, brilho)
		"torre_raios":
			t.cristal(Vector3(0, 0, 0), Vector3.UP, 7.0, 1.4, pedra.lightened(0.1), 0.0)
			for k in 3:
				var a := TAU * k / 3.0
				t.linha(Vector3(cos(a) * 2.6, 0, sin(a) * 2.6), Vector3(cos(a) * 1.2, 6, sin(a) * 1.2), OSSO)
			t.esfera(Vector3(0, 9, 0), 1.7, brilho, 3.0, 0.1)
		"torre_morteiro":
			_cil(t, 0, 0, 3.0, 0, 0, pedra)
			for k in 6:  # taça de costelas
				var a := TAU * k / 6.0
				t.linha(Vector3(cos(a) * 1.2, 1, sin(a) * 1.2 + 0.5), Vector3(cos(a) * 2.6, 6, sin(a) * 2.6 + 1.5), OSSO)
			t.esfera(Vector3(0, 3, 1), 1.1, brilho, 2.4)
		"torre_reparo":
			_cil(t, 0, 0, 2.2, 0, 0, pedra)
			t.caixa(Vector3i(-1, 1, -1), Vector3i(0, 5, 0), pal["madeira"])
			for k in 4:
				var a := TAU * k / 4.0
				t.linha(Vector3(0, 4, 0), Vector3(cos(a) * 3.0, 6.5, sin(a) * 3.0), Color("#6a3a5a"))
			t.esfera(Vector3(0, 7.5, 0), 1.1, Color("#d88aff"), 2.5)
			_bandeirola(t, 2, 0, -3, cor, OSSO, 5)


## Caveira olhando para +Z, com olhos acesos.
static func _cranio(t: VoxelBuilder, c: Vector3, r: float, olho: Color) -> void:
	t.esfera(c, r, OSSO)
	t.caixa(Vector3i(floori(c.x - r * 0.6), floori(c.y - r * 1.1), floori(c.z)), Vector3i(floori(c.x + r * 0.5), floori(c.y - r * 0.6), floori(c.z + r * 0.8)), OSSO.darkened(0.08))
	var zf := floori(c.z + r * 0.85)
	t.por(Vector3i(floori(c.x - r * 0.45), floori(c.y), zf), olho, 2.8)
	t.por(Vector3i(floori(c.x + r * 0.35), floori(c.y), zf), olho, 2.8)
	t.por(Vector3i(floori(c.x), floori(c.y - r * 0.45), zf), Color("#1a1018"))


## Anel em volta do eixo Z (para canos).
static func _anel_z(t: VoxelBuilder, cx: float, cy: float, z: int, r: float, cor: Color, brilho := 0.0) -> void:
	for x in range(floori(cx - r) - 1, ceili(cx + r) + 1):
		for y in range(floori(cy - r) - 1, ceili(cy + r) + 1):
			if Vector2(x + 0.5 - cx, y + 0.5 - cy).length() <= r:
				t.por(Vector3i(x, y, z), cor, brilho, 0.4)


static func _topo_afogados(t: VoxelBuilder, tipo: String, pal: Dictionary, cor: Color) -> void:
	var mad: Color = pal["madeira"]
	match tipo:
		"torre_flechas", "posto_guarda":
			_cil(t, 0, 0, 3.4, 0, 0, mad)
			for c: Vector2i in [Vector2i(-3, -3), Vector2i(2, -3), Vector2i(-3, 2), Vector2i(2, 2)]:
				t.caixa(Vector3i(c.x, 1, c.y), Vector3i(c.x, 4, c.y), CORAL if (c.x + c.y) % 2 == 0 else CORAL_2)
			# concha de vieira por cima (gomos claros e escuros)
			for x in range(-5, 5):
				for z in range(-5, 5):
					var p := Vector2(x + 0.5, z + 0.5)
					var dd := p.length()
					if dd > 4.6:
						continue
					var y := 5 + int((4.6 - dd) * 0.9)
					var gomo := int(floor((p.angle() + PI) / TAU * 12.0)) % 2 == 0
					t.por(Vector3i(x, y, z), Color("#e8d8c0") if gomo else Color("#d8a890"))
			t.esfera(Vector3(0, 10, 0), 0.9, Color("#f4ece0"), 0.4, 0.15)  # pérola
			_bandeirola(t, 2, 5, -3, cor, mad, 3 if tipo == "torre_flechas" else 6)
		"torre_balista":
			t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 1, 0), BRONZE, 0.0, 0.3)
			t.caixa(Vector3i(-2, 2, -3), Vector3i(1, 3, 2), BRONZE.darkened(0.1), 0.0, 0.35)
			t.caixa(Vector3i(-1, 3, 2), Vector3i(0, 3, 6), BRONZE.darkened(0.25), 0.0, 0.3)  # cano do arpão
			t.caixa(Vector3i(-2, 3, 6), Vector3i(1, 3, 6), Color("#8a929c"), 0.0, 0.3)
			t.por(Vector3i(-2, 4, -2), CORAL)  # coral crescendo
			t.por(Vector3i(1, 4, 0), CORAL_2)
			t.por(Vector3i(1, 4, -1), Color("#d8d4c0"))
			_cil(t, -3, -2, 1.3, 1, 2, Color("#a08060"))
		"torre_geada":
			for k in 5:  # berço de coral
				var a := TAU * k / 5.0
				t.linha(Vector3(cos(a) * 1.5, 0, sin(a) * 1.5), Vector3(cos(a) * 2.8, 4, sin(a) * 2.8), CORAL if k % 2 == 0 else CORAL_2)
			t.esfera(Vector3(0, 5, 0), 2.2, Color("#5adfd8"), 1.6, 0.1)
			t.esfera(Vector3(0.6, 5.6, 0.6), 0.8, Color("#e0fffa"), 2.4)
		"torre_chamas":
			_cil(t, 0, 0, 2.2, 0, 0, BRONZE)
			for c: Vector2i in [Vector2i(-2, -2), Vector2i(1, -2), Vector2i(-2, 1), Vector2i(1, 1)]:
				t.caixa(Vector3i(c.x, 1, c.y), Vector3i(c.x, 5, c.y), BRONZE.darkened(0.15), 0.0, 0.3)
			t.esfera(Vector3(0, 3.2, 0), 1.3, VERDE_AGUA, 3.0, 0.1)  # fogo-fátuo
			_cone(t, 2.6, 6, 2, BRONZE, false)
			t.caixa(Vector3i(-1, 1, 2), Vector3i(0, 2, 5), BRONZE, 0.0, 0.3)
			t.por(Vector3i(0, 2, 6), VERDE_AGUA, 3.0)
		"torre_canhao":
			t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 1, 0), BRONZE, 0.0, 0.3)
			t.caixa(Vector3i(-2, 2, -3), Vector3i(1, 2, 1), BRONZE.darkened(0.1), 0.0, 0.3)
			for z in range(-3, 5):
				_anel_z(t, 0, 4, z, 1.3 if z != 4 else 1.8, Color("#22262a"))
			t.esvaziar(Vector3i(-1, 3, 4), Vector3i(0, 4, 4))
			t.por(Vector3i(1, 5, -1), Color("#d8d4c0"))  # cracas
			t.por(Vector3i(-2, 4, 1), Color("#d8d4c0"))
			t.por(Vector3i(0, 5, 2), CORAL)
		"torre_raios":
			# concha em espiral com a esfera de tempestade
			for k in 14:
				var a := float(k) * 0.55
				var r := 2.6 - float(k) * 0.15
				t.esfera(Vector3(cos(a) * 1.2, float(k) * 0.45, sin(a) * 1.2), r * 0.6, Color("#e8d0b0") if k % 2 == 0 else Color("#d8a890"))
			t.esfera(Vector3(0, 8.5, 0), 1.6, VERDE_AGUA, 3.0, 0.1)
		"torre_morteiro":
			# marisco gigante entreaberto
			for x in range(-3, 3):
				for z in range(-3, 3):
					if Vector2(x + 0.5, z + 0.5).length() <= 3.0:
						t.por(Vector3i(x, 0, z), Color("#8a7a9a"))
						t.por(Vector3i(x, 4 + (z + 3) / 3, z - 1), Color("#a08ab0"))
			t.esfera(Vector3(0, 2, 0), 1.2, Color("#f4ece0"), 0.6, 0.15)
		"torre_reparo":
			t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 5, 0), Color("#4a4d52"), 0.0, 0.3)  # âncora
			t.caixa(Vector3i(-3, 1, -1), Vector3i(2, 1, 0), Color("#4a4d52"), 0.0, 0.3)
			t.caixa(Vector3i(-3, 2, -1), Vector3i(-3, 2, 0), Color("#4a4d52"))
			t.caixa(Vector3i(2, 2, -1), Vector3i(2, 2, 0), Color("#4a4d52"))
			t.esfera(Vector3(0, 7, 0), 1.1, VERDE_AGUA, 2.5)
			_bandeirola(t, 2, 0, 2, cor, mad, 5)


static func _topo_forjados(t: VoxelBuilder, tipo: String, _pal: Dictionary, cor: Color) -> void:
	var placa := Color("#5a5a60")
	match tipo:
		"torre_flechas", "posto_guarda":
			# cúpula blindada com fenda e tambor de rebites
			_cil(t, 0, 0, 3.4, 0, 3, placa, 0.0, 0.4)
			_cil(t, 0, 0, 2.6, 4, 4, placa.lightened(0.05), 0.0, 0.4)
			_cil(t, 0, 0, 1.6, 5, 5, placa.lightened(0.1), 0.0, 0.4)
			_anel(t, 0, 0, 2.6, 3.5, 1, BRONZE, 0.0, 0, 0.3)
			t.caixa(Vector3i(-2, 2, 3), Vector3i(1, 2, 3), Color("#140e0c"))
			_cano(t, -1, 2, 3, 6, FERRO, BRONZE)
			t.caixa(Vector3i(1, 4, -3), Vector3i(2, 7, -2), FERRO, 0.0, 0.4)  # chaminé
			t.por(Vector3i(1, 8, -3), BRASA, 2.0)
			if tipo == "posto_guarda":
				_bandeirola(t, -3, 4, -2, cor, FERRO, 5)
			else:
				t.por(Vector3i(-2, 4, 0), cor)
		"torre_balista":
			t.caixa(Vector3i(-2, 0, -2), Vector3i(1, 1, 1), placa, 0.0, 0.4)
			_engrenagem_x(t, 2, 2, 0, 1.6, BRONZE)
			t.caixa(Vector3i(-1, 2, -4), Vector3i(0, 2, 5), FERRO_CLARO, 0.0, 0.3)
			t.caixa(Vector3i(-5, 3, 3), Vector3i(4, 3, 3), FERRO_CLARO, 0.0, 0.3)  # arco de aço
			t.caixa(Vector3i(-5, 3, 2), Vector3i(-5, 3, 2), FERRO_CLARO)
			t.caixa(Vector3i(4, 3, 2), Vector3i(4, 3, 2), FERRO_CLARO)
			t.caixa(Vector3i(-2, 3, -3), Vector3i(1, 5, -1), BRONZE, 0.0, 0.3)  # carregador
			t.caixa(Vector3i(-1, 3, 0), Vector3i(0, 3, 6), Color("#c8ccd0"), 0.0, 0.25)
		"torre_geada":
			_cil(t, 0, -1, 2.2, 0, 5, FERRO_CLARO, 0.0, 0.35)  # tanque criogênico
			for y in [1, 3]:
				t.caixa(Vector3i(-1, y, 1), Vector3i(0, y, 1), CIANO, 2.0, 0.2)
			_anel(t, 0, -1, 1.6, 2.3, 5, BRONZE, 0.0, 0, 0.3)
			_cano(t, -1, 2, 1, 5, FERRO, BRONZE)
			t.por(Vector3i(-1, 2, 6), CIANO, 3.0)
			t.caixa(Vector3i(2, 1, -2), Vector3i(2, 4, -2), COBRE, 0.0, 0.3)
		"torre_chamas":
			t.caixa(Vector3i(-3, 0, -3), Vector3i(2, 3, 1), placa, 0.0, 0.4)  # fornalha
			t.caixa(Vector3i(-2, 1, 1), Vector3i(1, 2, 1), BRASA, 2.2)
			for x in range(-2, 2, 2):
				t.pintar(Vector3i(x, 1, 1), FERRO)
			_cano(t, -1, 2, 2, 5, FERRO, BRONZE)
			t.caixa(Vector3i(1, 4, -3), Vector3i(2, 7, -2), FERRO, 0.0, 0.4)
			t.por(Vector3i(1, 8, -2), BRASA, 2.2)
		"torre_canhao":
			t.caixa(Vector3i(-3, 0, -3), Vector3i(2, 1, 2), placa, 0.0, 0.4)
			t.caixa(Vector3i(-3, 2, 2), Vector3i(2, 5, 2), placa.lightened(0.08), 0.0, 0.4)  # escudo
			t.esvaziar(Vector3i(-1, 3, 2), Vector3i(0, 4, 2))
			for z in range(-3, 7):
				_anel_z(t, 0, 4, z, 1.3 if z % 3 != 0 else 1.7, FERRO if z % 3 != 0 else BRONZE)
			t.esvaziar(Vector3i(-1, 3, 6), Vector3i(0, 4, 6))
			t.caixa(Vector3i(-3, 2, -2), Vector3i(-3, 3, 1), COBRE, 0.0, 0.3)  # cilindro de recuo
			t.caixa(Vector3i(2, 2, -2), Vector3i(2, 3, 1), COBRE, 0.0, 0.3)
		"torre_raios":
			_cil(t, 0, 0, 1.2, 0, 5, COBRE, 0.0, 0.3)  # bobina de Tesla
			for y in range(0, 6):
				_anel(t, 0, 0, 1.2, 2.0, y, BRONZE if y % 2 == 0 else COBRE.darkened(0.2), 0.0, 0, 0.3)
			_anel(t, 0, 0, 1.4, 3.4, 7, FERRO_CLARO, 0.0, 0, 0.3)
			_anel(t, 0, 0, 1.4, 3.0, 8, FERRO_CLARO, 0.0, 0, 0.3)
			t.esfera(Vector3(0, 8.5, 0), 1.3, Color("#ffd27a"), 3.0, 0.1)
		"torre_morteiro":
			t.caixa(Vector3i(-3, 0, -3), Vector3i(2, 1, 2), placa, 0.0, 0.3)
			for k in 7:
				t.caixa(Vector3i(-2, 2 + k, -2 + k / 2), Vector3i(1, 2 + k, 1 + k / 2), FERRO, 0.0, 0.35)
			t.caixa(Vector3i(-2, 5, 0), Vector3i(1, 5, 1), BRONZE, 0.0, 0.3)
			t.caixa(Vector3i(-1, 9, 2), Vector3i(0, 9, 3), Color("#1a1a1e"))
			t.por(Vector3i(2, 2, -3), BRASA, 1.5)
		"torre_reparo":
			t.caixa(Vector3i(-2, 0, -2), Vector3i(1, 1, 1), placa, 0.0, 0.4)
			_engrenagem_x(t, 2, 2, -1, 1.4, BRONZE)
			t.linha(Vector3(0, 2, 0), Vector3(0, 6, 1), FERRO_CLARO)
			t.linha(Vector3(0, 6, 1), Vector3(0, 4, 4), FERRO_CLARO)
			t.caixa(Vector3i(-1, 3, 4), Vector3i(1, 4, 5), FERRO, 0.0, 0.4)
			t.esfera(Vector3(-2, 4, -2), 0.9, Color("#6aff9a"), 2.5)
			_bandeirola(t, -3, 0, 1, cor, FERRO, 5)


static func _topo_feras(t: VoxelBuilder, tipo: String, pal: Dictionary, cor: Color) -> void:
	var mad: Color = pal["madeira"]
	match tipo:
		"torre_flechas", "posto_guarda":
			_cil(t, 0, 0, 3.4, 0, 0, mad)
			for c: Vector2i in [Vector2i(-3, -3), Vector2i(2, -3), Vector2i(-3, 2), Vector2i(2, 2)]:
				t.caixa(Vector3i(c.x, 1, c.y), Vector3i(c.x, 4, c.y), mad.darkened(0.1))
			_cone(t, 4.6, 5, 6, PALHA)  # cabana de palha
			for c: Vector2i in [Vector2i(-4, -4), Vector2i(3, -4), Vector2i(-4, 3), Vector2i(3, 3)]:
				var fora := Vector3(c.x, 0, c.y).normalized()
				t.linha(Vector3(c.x, 5, c.y), Vector3(c.x, 5, c.y) + fora * 1.8 + Vector3(0, 1.5, 0), OSSO)
			t.caixa(Vector3i(0, 11, 0), Vector3i(0, 12, 0), Color("#c83a2a"))  # penas no topo
			t.por(Vector3i(0, 13, 0), Color("#f0ece0"))
			if tipo == "posto_guarda":
				_bandeirola(t, -3, 5, 0, cor, mad, 6)
			else:
				t.por(Vector3i(0, 6, 3), cor)
		"torre_balista":
			t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 1, 0), mad)
			# estilingue de forquilha com tira de couro
			t.linha(Vector3(0, 2, 0), Vector3(-3, 7, 1), mad.darkened(0.1))
			t.linha(Vector3(0, 2, 0), Vector3(3, 7, 1), mad.darkened(0.1))
			t.linha(Vector3(-3, 7, 1), Vector3(0, 6, -2), COURO)
			t.linha(Vector3(3, 7, 1), Vector3(0, 6, -2), COURO)
			t.caixa(Vector3i(-1, 6, -3), Vector3i(0, 6, 4), OSSO)  # presa carregada
			t.por(Vector3i(0, 8, 1), Color("#c83a2a"))
		"torre_geada":
			_cil(t, 0, 0, 2.4, 0, 0, mad)
			for k in 3:  # presas de mamute congeladas
				var a := TAU * k / 3.0
				t.linha(Vector3(cos(a) * 1.5, 1, sin(a) * 1.5), Vector3(cos(a) * 3.4, 6, sin(a) * 3.4), OSSO)
			t.cristal(Vector3(0, 1, 0), Vector3.UP, 6.0, 1.5, Color("#cfeefa"), 1.3)
		"torre_chamas":
			t.caixa(Vector3i(-1, 0, -2), Vector3i(0, 2, -1), mad)
			# crânio de dragão com fogo na boca
			t.elipsoide(Vector3(0, 4, 0.5), Vector3(2.0, 1.6, 3.0), OSSO)
			t.caixa(Vector3i(-2, 2, 1), Vector3i(1, 2, 4), OSSO.darkened(0.1))
			t.linha(Vector3(-1.5, 5, -1.5), Vector3(-2.5, 7, -3.5), OSSO.darkened(0.15))  # chifres
			t.linha(Vector3(1.5, 5, -1.5), Vector3(2.5, 7, -3.5), OSSO.darkened(0.15))
			t.por(Vector3i(-2, 4, 2), Color("#ff5a2a"), 2.6)
			t.por(Vector3i(1, 4, 2), Color("#ff5a2a"), 2.6)
			t.esfera(Vector3(0, 3, 4), 1.0, Color("#ffb03a"), 3.0)
		"torre_canhao":
			t.caixa(Vector3i(-3, 0, -3), Vector3i(2, 1, 2), mad)
			t.linha(Vector3(0, 2, -2), Vector3(0, 7, 3), mad.lightened(0.1))  # braço de catapulta
			t.linha(Vector3(-1, 2, -2), Vector3(-1, 7, 3), mad.lightened(0.1))
			t.esfera(Vector3(-0.5, 8.0, 3.5), 1.4, Color("#7a7268"))  # pedregulho
			t.por(Vector3i(-1, 9, 3), Color("#5a8a3a"))
			t.caixa(Vector3i(-3, 2, -1), Vector3i(-3, 4, -1), mad.darkened(0.15))
			t.caixa(Vector3i(2, 2, -1), Vector3i(2, 4, -1), mad.darkened(0.15))
		"torre_raios":
			t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 5, 0), mad)  # totem de tempestade
			t.por(Vector3i(-1, 4, 0), Color("#ffe060"), 2.0)
			t.por(Vector3i(0, 4, 0), Color("#ffe060"), 2.0)
			for s: int in [-1, 1]:  # galhada
				t.linha(Vector3(s * 0.5, 5, 0), Vector3(s * 3.5, 9, 0), Color("#d8c8a0"))
				t.linha(Vector3(s * 2.0, 7, 0), Vector3(s * 2.0, 9.5, 0.5), Color("#d8c8a0"))
			t.esfera(Vector3(0, 8, 0), 1.3, Color("#ffe060"), 3.0, 0.1)
		"torre_morteiro":
			t.caixa(Vector3i(-3, 0, -3), Vector3i(2, 0, 2), mad)
			_anel(t, 0, 0.5, 1.2, 2.6, 1, COURO)  # cesto de couro
			_anel(t, 0, 1.0, 1.6, 2.8, 2, COURO.darkened(0.1))
			t.esfera(Vector3(0, 2.5, 1), 1.2, Color("#7a7268"))
		"torre_reparo":
			_cone(t, 3.0, 0, 5, PALHA)  # cabana do xamã
			t.esfera(Vector3(0, 6.5, 0), 1.0, Color("#8aff6a"), 2.5)
			t.caixa(Vector3i(-1, 0, 2), Vector3i(0, 1, 2), Color("#1e140c"))
			_bandeirola(t, 2, 0, -2, cor, mad, 6)


static func _topo_specops(t: VoxelBuilder, tipo: String, _pal: Dictionary, cor: Color) -> void:
	var oliva := GuerraVoxel.OLIVA
	var oliva_esc := GuerraVoxel.OLIVA_ESC
	var aco := GuerraVoxel.ACO_ESC
	match tipo:
		"torre_flechas":
			# metralhadora no pino atrás de escudo
			t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 1, 0), aco)
			t.caixa(Vector3i(-3, 1, 2), Vector3i(2, 4, 2), oliva, 0.0, 0.5)
			t.esvaziar(Vector3i(-1, 2, 2), Vector3i(0, 2, 2))
			t.caixa(Vector3i(-1, 2, -2), Vector3i(0, 3, 1), oliva_esc, 0.0, 0.4)
			t.caixa(Vector3i(-1, 2, 2), Vector3i(-1, 2, 6), aco, 0.0, 0.3)
			t.caixa(Vector3i(-2, 2, -2), Vector3i(-2, 3, -1), Color("#d8b040"))  # cinta de balas
			t.por(Vector3i(1, 4, 2), cor)
		"posto_guarda":
			_sacos(t, -4, -4, 3, 3, 0, 2)
			for c: Vector2i in [Vector2i(-4, -4), Vector2i(3, -4), Vector2i(-4, 3), Vector2i(3, 3)]:
				t.caixa(Vector3i(c.x, 2, c.y), Vector3i(c.x, 4, c.y), aco)
			t.caixa(Vector3i(-4, 5, -4), Vector3i(3, 5, 3), oliva_esc, 0.0, 0.5)  # chapa de teto
			_bandeirola(t, 3, 5, 3, cor, aco, 4)
		"torre_balista":
			# canhão anticarro: cano longo, freio de boca e escudo
			t.caixa(Vector3i(-2, 0, -2), Vector3i(1, 1, 1), oliva_esc, 0.0, 0.4)
			t.caixa(Vector3i(-3, 1, 2), Vector3i(2, 4, 2), oliva, 0.0, 0.5)
			t.caixa(Vector3i(-1, 2, -3), Vector3i(0, 3, 1), oliva_esc, 0.0, 0.4)
			t.caixa(Vector3i(-1, 3, 2), Vector3i(-1, 3, 8), aco, 0.0, 0.3)
			t.caixa(Vector3i(-2, 3, 8), Vector3i(0, 3, 8), aco, 0.0, 0.3)
			t.caixa(Vector3i(-3, 0, -4), Vector3i(-3, 0, -2), oliva_esc)  # conteiras
			t.caixa(Vector3i(2, 0, -4), Vector3i(2, 0, -2), oliva_esc)
		"torre_geada":
			for x: int in [-3, 2]:  # tanques de nitrogênio
				_cil(t, x + 0.5, -2, 1.1, 0, 4, Color("#d8dce0"), 0.0, 0.3)
				t.por(Vector3i(x, 5, -2), Color("#3a7ab8"))
			t.caixa(Vector3i(-1, 1, -1), Vector3i(0, 2, 5), oliva, 0.0, 0.4)
			t.caixa(Vector3i(-2, 1, 5), Vector3i(1, 3, 5), aco, 0.0, 0.3)
			t.por(Vector3i(-1, 2, 6), CIANO, 3.0)
			t.por(Vector3i(0, 2, 6), CIANO, 3.0)
		"torre_chamas":
			for x: int in [-3, 2]:  # tanques de combustível
				_cil(t, x + 0.5, -2, 1.1, 0, 4, oliva, 0.0, 0.45)
				t.caixa(Vector3i(x, 2, -2), Vector3i(x, 2, -2), Color("#c8a040"))
			t.caixa(Vector3i(-1, 1, -1), Vector3i(0, 2, 5), aco, 0.0, 0.3)
			t.caixa(Vector3i(-1, 0, 4), Vector3i(0, 0, 4), aco)
			t.por(Vector3i(-1, 2, 6), Color("#ffb040"), 3.0)
		"torre_canhao":
			# obuseiro com escudo e conteiras abertas
			t.caixa(Vector3i(-2, 0, -2), Vector3i(1, 1, 1), oliva_esc, 0.0, 0.4)
			t.caixa(Vector3i(-3, 1, 1), Vector3i(2, 4, 1), oliva, 0.0, 0.5)
			t.esvaziar(Vector3i(-1, 2, 1), Vector3i(0, 3, 1))
			t.caixa(Vector3i(-1, 2, -2), Vector3i(0, 3, 7), oliva_esc, 0.0, 0.4)
			t.caixa(Vector3i(-2, 2, 7), Vector3i(1, 3, 7), aco, 0.0, 0.3)
			t.esvaziar(Vector3i(-1, 2, 7), Vector3i(0, 3, 7))
			t.linha(Vector3(-1, 0.5, -1), Vector3(-4, 0.5, -5), oliva_esc)
			t.linha(Vector3(1, 0.5, -1), Vector3(4, 0.5, -5), oliva_esc)
			_roda(t, -3, 1, -1, GuerraVoxel.BORRACHA)
			_roda(t, 2, 1, -1, GuerraVoxel.BORRACHA)
		"torre_raios":
			# radar giratório + bobina de pulso
			t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 4, 0), aco)
			for x in range(-4, 4):
				for y in range(5, 9):
					var curva := int(absf(x + 0.5) * 0.4)
					t.por(Vector3i(x, y, -1 + curva), Color("#c8ccc4"), 0.0, 0.4)
			t.caixa(Vector3i(-1, 6, 0), Vector3i(0, 6, 2), aco)
			t.esfera(Vector3(0, 6.5, 2.5), 0.9, Color("#e0f0ff"), 3.0)
			t.por(Vector3i(0, 9, -1), Color("#ff3a2a"), 2.5)
		"torre_morteiro":
			_sacos(t, -3, -3, 2, 2, 0, 1)
			t.caixa(Vector3i(-2, 0, -2), Vector3i(1, 0, 1), aco)  # placa-base
			for k in 6:
				t.caixa(Vector3i(-1, 1 + k, -1 + k / 2), Vector3i(0, 1 + k, k / 2), oliva_esc, 0.0, 0.4)
			t.linha(Vector3(-2, 1, 2), Vector3(-0.5, 4, 1), aco)  # bípede
			t.linha(Vector3(1.5, 1, 2), Vector3(0.5, 4, 1), aco)
			t.caixa(Vector3i(2, 1, -2), Vector3i(3, 2, -1), oliva)  # caixa de granadas
		"torre_reparo":
			t.caixa(Vector3i(-2, 0, -2), Vector3i(1, 2, 1), oliva, 0.0, 0.5)
			t.caixa(Vector3i(-1, 3, -1), Vector3i(0, 6, 0), aco)
			t.caixa(Vector3i(-1, 6, 0), Vector3i(0, 6, 4), aco)
			t.caixa(Vector3i(-1, 4, 4), Vector3i(0, 5, 4), aco)  # gancho
			t.caixa(Vector3i(-2, 1, 2), Vector3i(1, 1, 2), Color("#f0f0f0"))
			t.caixa(Vector3i(-1, 0, 2), Vector3i(0, 2, 2), Color("#f0f0f0"))
			t.caixa(Vector3i(-1, 1, 2), Vector3i(0, 1, 2), Color("#c83a2a"))
			t.por(Vector3i(1, 3, -2), Color("#6aff9a"), 2.5)
			t.por(Vector3i(-2, 3, -2), cor)
