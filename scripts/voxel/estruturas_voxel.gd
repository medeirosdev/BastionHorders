class_name EstruturasVoxel
extends RefCounted
## Prédios, torres e barreiras em voxel. Cada facção tem paleta e enfeites
## próprios; o telhado/estandarte leva a cor do jogador.
##
## Escala: 4 voxels por célula (voxel de 0,25 m). A malha nasce com o canto
## em (0, 0, 0) e cresce para +X/+Z (tam.x * 4 por tam.y * 4 voxels).

const T := 0.25
const VC := 4  # voxels por célula

const PALETAS := {
	"humanos": {"parede": Color("#c8c0ae"), "pedra": Color("#8a847a"), "base": Color("#6e685e"),
		"madeira": Color("#6b4a32"), "detalhe": Color("#d4a94a"), "brilho": Color("#ffd27a"), "janela": Color("#2a2420")},
	"goblins": {"parede": Color("#7a5a3a"), "pedra": Color("#5e5a52"), "base": Color("#4a3a2a"),
		"madeira": Color("#5a3e26"), "detalhe": Color("#6a6e72"), "brilho": Color("#ffb02e"), "janela": Color("#1e1610")},
	"magicos": {"parede": Color("#e6ecf4"), "pedra": Color("#a8b4c6"), "base": Color("#7f8ba0"),
		"madeira": Color("#5a6a8a"), "detalhe": Color("#8fe3ff"), "brilho": Color("#8fe3ff"), "janela": Color("#1e2a40")},
	"corrompidos": {"parede": Color("#4a4052"), "pedra": Color("#2e2834"), "base": Color("#221e28"),
		"madeira": Color("#3a2a2e"), "detalhe": Color("#e6dcc4"), "brilho": Color("#c070ff"), "janela": Color("#120c18")},
	"afogados": {"parede": Color("#5e7068"), "pedra": Color("#44544e"), "base": Color("#2e3a36"),
		"madeira": Color("#4a3e30"), "detalhe": Color("#9a8a5a"), "brilho": Color("#5affc8"), "janela": Color("#0e1a18")},
	"forjados": {"parede": Color("#8a7a6a"), "pedra": Color("#5a524c"), "base": Color("#3e3834"),
		"madeira": Color("#5a3e2a"), "detalhe": Color("#c08a3a"), "brilho": Color("#ff9a4a"), "janela": Color("#1a1210")},
	"feras": {"parede": Color("#a0805a"), "pedra": Color("#6a5a48"), "base": Color("#4a3c2c"),
		"madeira": Color("#5a3a22"), "detalhe": Color("#e6dcc4"), "brilho": Color("#ff7a4a"), "janela": Color("#1e140c")},
	"specops": {"parede": Color("#a8a89a"), "pedra": Color("#7a7a70"), "base": Color("#55554c"),
		"madeira": Color("#5a4a36"), "detalhe": Color("#7a8650"), "brilho": Color("#ffd27a"), "janela": Color("#1a1e1e")},
}


## Devolve {"base": VoxelBuilder, "topo": VoxelBuilder ou null, "altura_topo": metros}.
## O topo (torres) é centrado em x/z = 0 e gira para mirar.
static func estrutura(tipo: String, faccao: String, cor: Color) -> Dictionary:
	var pal: Dictionary = PALETAS.get(faccao, PALETAS["humanos"])
	var tam: Vector2i = Dados.ESTRUTURAS[tipo]["tam"]
	var v := VoxelBuilder.new(T)
	v.variacao = 0.05
	var w := tam.x * VC
	var d := tam.y * VC
	var topo: VoxelBuilder = null
	var altura_topo := 0.0
	var telhado := cor if faccao != "corrompidos" else cor.darkened(0.35)
	if faccao == "specops" and GuerraVoxel.tem_predio(tipo):
		GuerraVoxel.predio(tipo, v, w, d, pal, telhado)
	else: match tipo:
		"fortaleza": _fortaleza(v, w, d, pal, telhado, faccao)
		"fazenda": _fazenda(v, w, d, pal, telhado, faccao)
		"quartel": _quartel(v, w, d, pal, telhado, faccao)
		"deposito": _deposito(v, w, d, pal, telhado, faccao)
		"ferraria": _ferraria(v, w, d, pal, telhado, faccao)
		"oficina": _oficina(v, w, d, pal, telhado, faccao)
		"santuario": _santuario(v, w, d, pal, telhado, faccao)
		"casa": _casa(v, w, d, pal, telhado, faccao)
		"doca": _doca(v, w, d, pal, telhado)
		"mercado": _mercado(v, w, d, pal, telhado)
		"extrator":
			var h := _extrator(v, w, d, pal, telhado)
			topo = _extrator_roda(pal)
			altura_topo = h * T
		"bomba_elixir":
			var h := _bomba_elixir(v, w, d, pal, telhado)
			topo = _bomba_elixir_pistao()
			altura_topo = h * T
		_:
			if TorresVoxel.tem(tipo):
				var h := TorresVoxel.corpo(v, w, d, pal, telhado, faccao, tipo)
				topo = TorresVoxel.topo(tipo, pal, telhado, faccao)
				altura_topo = h * T
			elif Dados.ESTRUTURAS[tipo]["categoria"] == "torre":
				var h := _torre_base(v, w, d, pal, telhado, faccao, tipo)
				topo = _torre_topo(tipo, pal, telhado, faccao)
				altura_topo = h * T
	_enfeite_faccao(v, faccao, pal, tipo)
	Acabamento.estrutura(v, pal)
	if topo:
		Acabamento.estrutura(topo, pal)
	return {"base": v, "topo": topo, "altura_topo": altura_topo}


# --- Primitivas de arquitetura ------------------------------------------------

static func _laje(v: VoxelBuilder, x0: int, z0: int, x1: int, z1: int, y0: int, y1: int, cor: Color) -> void:
	v.caixa(Vector3i(x0, y0, z0), Vector3i(x1, y1, z1), cor)


## Paredes ocas (só o contorno) de x0..x1, z0..z1, altura y0..y1.
static func _paredes(v: VoxelBuilder, x0: int, z0: int, x1: int, z1: int, y0: int, y1: int, cor: Color) -> void:
	v.caixa(Vector3i(x0, y0, z0), Vector3i(x1, y1, z0), cor)
	v.caixa(Vector3i(x0, y0, z1), Vector3i(x1, y1, z1), cor)
	v.caixa(Vector3i(x0, y0, z0), Vector3i(x0, y1, z1), cor)
	v.caixa(Vector3i(x1, y0, z0), Vector3i(x1, y1, z1), cor)


static func _ameias(v: VoxelBuilder, x0: int, z0: int, x1: int, z1: int, y: int, cor: Color) -> void:
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			var borda := x == x0 or x == x1 or z == z0 or z == z1
			if borda and (x + z) % 2 == 0:
				v.por(Vector3i(x, y, z), cor)


## Telhado de duas águas ao longo de X (cumeeira no meio de z).
static func _telhado(v: VoxelBuilder, x0: int, z0: int, x1: int, z1: int, y: int, cor: Color) -> void:
	var camada := 0
	while z0 + camada <= z1 - camada:
		# telhas desencontradas (fiada sim, fiada não), beiral mais escuro e
		# um ou outro pedaço de musgo
		for x in range(x0 - 1, x1 + 2):
			var c := cor.darkened(0.07 * float(camada % 2) + 0.05 * float((x + camada) % 2))
			if camada == 0:
				c = cor.darkened(0.2)
			for z in [z0 + camada - 1, z1 - camada + 1]:
				var cz := c
				var h := VoxelBuilder.aleatorio(Vector3i(x, y + camada, z), 17)
				if h > 0.965 and camada > 0:
					cz = c.lerp(Color("#6a7a4a"), 0.22)
				elif h < 0.05:
					cz = c.lightened(0.12)
				v.por(Vector3i(x, y + camada, z), cz)
		camada += 1
	v.caixa(Vector3i(x0 - 1, y + camada, (z0 + z1) / 2), Vector3i(x1 + 1, y + camada, (z0 + z1 + 1) / 2), cor.lightened(0.1))
	# oitões (as pontas triangulares) cheias
	for k in camada:
		v.caixa(Vector3i(x0, y + k, z0 + k), Vector3i(x0, y + k, z1 - k), cor.darkened(0.25))
		v.caixa(Vector3i(x1, y + k, z0 + k), Vector3i(x1, y + k, z1 - k), cor.darkened(0.25))


## Telhado em pirâmide/cone centrado.
static func _cone(v: VoxelBuilder, cx: float, cz: float, raio: float, y: int, altura: int, cor: Color) -> void:
	for k in altura:
		var r := raio * (1.0 - float(k) / float(altura)) + 0.3
		for x in range(floori(cx - r), ceili(cx + r)):
			for z in range(floori(cz - r), ceili(cz + r)):
				if Vector2(x + 0.5 - cx, z + 0.5 - cz).length() <= r:
					v.por(Vector3i(x, y + k, z), cor.darkened(0.06 * float(k % 2)))


static func _bandeira(v: VoxelBuilder, x: int, y: int, z: int, cor: Color, mastro: Color) -> void:
	v.caixa(Vector3i(x, y, z), Vector3i(x, y + 5, z), mastro)
	v.caixa(Vector3i(x + 1, y + 3, z), Vector3i(x + 3, y + 5, z), cor)
	v.por(Vector3i(x + 3, y + 3, z), cor.darkened(0.2))


static func _porta(v: VoxelBuilder, x: int, z: int, larg: int, alt: int, pal: Dictionary) -> void:
	var madeira: Color = pal["madeira"]
	# tábuas em pé, uma clara outra escura, com travessa no meio
	for i in larg:
		var tabua := madeira.darkened(0.26 + 0.1 * float(i % 2))
		v.caixa(Vector3i(x + i, 1, z), Vector3i(x + i, alt, z), tabua)
	if alt >= 3:
		v.caixa(Vector3i(x, (alt + 1) / 2, z), Vector3i(x + larg - 1, (alt + 1) / 2, z), madeira.darkened(0.45))
	v.caixa(Vector3i(x - 1, alt + 1, z), Vector3i(x + larg, alt + 1, z), pal["pedra"])
	# moldura de pedra dos lados (onde houver parede)
	for y in range(1, alt + 1):
		for xx in [x - 1, x + larg]:
			if v.tem(Vector3i(xx, y, z)):
				v.pintar(Vector3i(xx, y, z), (pal["pedra"] as Color).lightened(0.08 if y % 2 == 0 else 0.0))
	# lado de fora: maçaneta de metal e degrau de pedra
	var fora := 1 if not v.tem(Vector3i(x, 1, z + 1)) else (-1 if not v.tem(Vector3i(x, 1, z - 1)) else 0)
	if fora != 0:
		v.por(Vector3i(x + larg - 1, maxi(1, alt / 2), z + fora), pal["detalhe"], 0.0, 0.35)
		for i in larg:
			var degrau := Vector3i(x + i, 0, z + fora)
			v.por(degrau, (pal["pedra"] as Color).lightened(0.12))


static func _janela(v: VoxelBuilder, p: Vector3i, pal: Dictionary, acesa := true) -> void:
	if acesa:
		v.por(p, pal["brilho"], 1.2)
	else:
		v.por(p, pal["janela"])
	# para que lado a janela abre (o vizinho vazio é a rua)
	var fora := Vector3i.ZERO
	for d: Vector3i in [Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(1, 0, 0), Vector3i(-1, 0, 0)]:
		if not v.tem(p + d):
			fora = d
			break
	if fora == Vector3i.ZERO:
		return
	var lado := Vector3i(fora.z, 0, fora.x)  # perpendicular, no plano da parede
	var madeira: Color = pal["madeira"]
	# peitoril saliente, verga de madeira e venezianas dos dois lados
	if not v.tem(p + Vector3i.DOWN + fora):
		v.por(p + Vector3i.DOWN + fora, (pal["pedra"] as Color).lightened(0.18))
	if v.tem(p + Vector3i.UP):
		v.pintar(p + Vector3i.UP, madeira.darkened(0.15))
	for s in [lado, -lado]:
		if v.tem(p + s):
			v.pintar(p + s, madeira.lightened(0.05))


# --- Prédios -------------------------------------------------------------------

static func _fortaleza(v: VoxelBuilder, w: int, d: int, pal: Dictionary, telhado: Color, faccao: String) -> void:
	_laje(v, 0, 0, w - 1, d - 1, 0, 0, pal["base"])
	# muralha externa baixa
	_paredes(v, 1, 1, w - 2, d - 2, 1, 5, pal["pedra"])
	_ameias(v, 1, 1, w - 2, d - 2, 6, pal["pedra"])
	# torreão central
	_laje(v, 4, 4, w - 5, d - 5, 1, 11, pal["parede"])
	_ameias(v, 4, 4, w - 5, d - 5, 12, pal["parede"])
	if faccao == "magicos":
		_cone(v, w * 0.5, d * 0.5, 3.4, 12, 9, telhado)
	elif faccao == "goblins":
		_telhado(v, 5, 5, w - 6, d - 6, 12, telhado)
	else:
		_cone(v, w * 0.5, d * 0.5, 3.0, 12, 6, telhado)
	# torres dos cantos
	for c in [Vector2i(0, 0), Vector2i(w - 4, 0), Vector2i(0, d - 4), Vector2i(w - 4, d - 4)]:
		_laje(v, c.x, c.y, c.x + 3, c.y + 3, 1, 9, pal["parede"])
		_ameias(v, c.x, c.y, c.x + 3, c.y + 3, 10, pal["parede"])
		if faccao != "goblins":
			_cone(v, c.x + 2.0, c.y + 2.0, 2.3, 10, 4 if faccao != "magicos" else 6, telhado)
		_janela(v, Vector3i(c.x + 1, 6, c.y + 3) if c.y > 0 else Vector3i(c.x + 1, 6, c.y), pal)
	# portão principal (frente = +Z)
	_porta(v, w / 2 - 2, d - 2, 4, 4, pal)
	for x in [5, 7, w - 8, w - 6]:
		_janela(v, Vector3i(x, 8, d - 5), pal)
	_bandeira(v, w / 2, 13 if faccao == "goblins" else 18, d / 2, telhado.lightened(0.15), pal["madeira"])


static func _fazenda(v: VoxelBuilder, w: int, d: int, pal: Dictionary, telhado: Color, faccao: String) -> void:
	_laje(v, 0, 0, w - 1, d - 1, 0, 0, Color("#5a4630") if faccao != "magicos" else Color("#4a5a6a"))
	# canteiros
	var planta: Color = {"humanos": Color("#d8c04a"), "goblins": Color("#8a6a4a"),
		"magicos": Color("#8fe3ff"), "corrompidos": Color("#7a4a8a"), "afogados": Color("#3fe0b0")}.get(faccao, Color("#d8c04a"))
	for x in range(0, w, 2):
		v.caixa(Vector3i(x, 1, 0), Vector3i(x, 1, 2), planta, 0.6 if faccao in ["magicos", "corrompidos", "afogados"] else 0.0)
	# casinha
	_laje(v, 1, 3, w - 2, d - 1, 1, 4, pal["parede"])
	_telhado(v, 1, 3, w - 2, d - 1, 5, telhado)
	_porta(v, w / 2 - 1, d - 1, 2, 2, pal)
	if faccao == "goblins":
		_paredes(v, 0, 0, w - 1, 2, 1, 2, pal["madeira"])  # cerca do chiqueiro
		v.esvaziar(Vector3i(1, 1, 0), Vector3i(w - 2, 2, 0))


static func _quartel(v: VoxelBuilder, w: int, d: int, pal: Dictionary, telhado: Color, faccao: String) -> void:
	_laje(v, 0, 0, w - 1, d - 1, 0, 0, pal["base"])
	_laje(v, 1, 2, w - 2, d - 2, 1, 6, pal["parede"])
	v.caixa(Vector3i(1, 1, 2), Vector3i(w - 2, 1, d - 2), pal["pedra"])
	_telhado(v, 1, 2, w - 2, d - 2, 7, telhado)
	_porta(v, w / 2 - 1, d - 2, 3, 4, pal)
	for x in [2, w - 3]:
		_janela(v, Vector3i(x, 4, d - 2), pal)
	# armas encostadas
	for x in range(2, w - 2, 2):
		v.caixa(Vector3i(x, 1, 0), Vector3i(x, 5, 0), pal["madeira"])
		v.por(Vector3i(x, 6, 0), Color("#a0a4aa"), 0.0, 0.3)
	_bandeira(v, w - 2, 1, d - 1, telhado.lightened(0.1), pal["madeira"])


static func _deposito(v: VoxelBuilder, w: int, d: int, pal: Dictionary, telhado: Color, _faccao: String) -> void:
	_laje(v, 0, 0, w - 1, d - 1, 0, 0, pal["base"])
	for c in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, d - 1), Vector2i(w - 1, d - 1)]:
		v.caixa(Vector3i(c.x, 1, c.y), Vector3i(c.x, 4, c.y), pal["madeira"])
	_telhado(v, 0, 0, w - 1, d - 1, 5, telhado)
	# caixotes e ouro
	v.caixa(Vector3i(1, 1, 1), Vector3i(3, 2, 3), pal["madeira"].lightened(0.15))
	v.caixa(Vector3i(4, 1, 2), Vector3i(6, 1, 5), Color("#d4a94a"), 0.5, 0.3)
	v.caixa(Vector3i(5, 2, 3), Vector3i(5, 2, 4), Color("#ffd75a"), 0.8, 0.25)


## Mercado: barracas listradas, balcões de mercadoria e um poço no meio.
static func _mercado(v: VoxelBuilder, w: int, d: int, pal: Dictionary, telhado: Color) -> void:
	_laje(v, 0, 0, w - 1, d - 1, 0, 0, pal["base"])
	for x in w:
		for z in d:
			if (x + z) % 3 == 0:
				v.por(Vector3i(x, 0, z), pal["pedra"])
	var cores := [telhado, Color("#efe6d2"), Color("#d8a040"), telhado.darkened(0.25)]
	var bancas := [Vector2i(1, 1), Vector2i(w - 5, 1), Vector2i(1, d - 5)]
	for i in bancas.size():
		var b: Vector2i = bancas[i]
		for c in [Vector2i(0, 0), Vector2i(3, 0), Vector2i(0, 3), Vector2i(3, 3)]:
			v.caixa(Vector3i(b.x + c.x, 1, b.y + c.y), Vector3i(b.x + c.x, 5, b.y + c.y), pal["madeira"])
		for x in range(-1, 5):  # toldo listrado
			v.caixa(Vector3i(b.x + x, 6, b.y - 1), Vector3i(b.x + x, 6, b.y + 4), cores[(x + i) % 2 * (1 + i % 2)])
		v.caixa(Vector3i(b.x, 2, b.y + 1), Vector3i(b.x + 3, 2, b.y + 2), pal["madeira"].lightened(0.2))  # balcão
		var merc := [Color("#c84a3a"), Color("#e8c84a"), Color("#6aa84a"), Color("#d4a94a")]
		for k in 4:
			v.por(Vector3i(b.x + k % 4, 3, b.y + 1 + k % 2), merc[(k + i) % 4], 0.3 if k == 3 else 0.0)
	# poço / chafariz
	var cx := w - 3
	var cz := d - 3
	v.caixa(Vector3i(cx - 1, 1, cz - 1), Vector3i(cx + 1, 2, cz + 1), pal["pedra"])
	v.por(Vector3i(cx, 2, cz), Color("#4aa0d8"), 0.5)
	v.caixa(Vector3i(cx, 3, cz), Vector3i(cx, 5, cz), pal["madeira"])
	_bandeira(v, cx, 6, cz, telhado, pal["madeira"])
	# sacos de moedas
	v.caixa(Vector3i(w - 2, 1, 1), Vector3i(w - 2, 2, 2), Color("#d4a94a"), 0.6, 0.3)


## Doca: píer de tábuas sobre estacas, galpão, guindaste com corda e bandeira.
static func _doca(v: VoxelBuilder, w: int, d: int, pal: Dictionary, telhado: Color) -> void:
	var mad: Color = pal["madeira"]
	var tabua := mad.lightened(0.15)
	for x in w:
		for z in d:
			v.por(Vector3i(x, 1, z), tabua if x % 2 == 0 else mad.lightened(0.05))
	for c in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, d - 1), Vector2i(w - 1, d - 1), Vector2i(w / 2, d - 1), Vector2i(w - 1, d / 2)]:
		v.caixa(Vector3i(c.x, 0, c.y), Vector3i(c.x, 2, c.y), mad.darkened(0.3))
	# galpão
	_laje(v, 0, 0, 3, 3, 2, 4, pal["parede"])
	v.caixa(Vector3i(1, 2, 3), Vector3i(2, 3, 3), mad.darkened(0.35))
	_telhado(v, 0, 0, 3, 3, 5, telhado)
	# guindaste
	v.caixa(Vector3i(6, 2, 1), Vector3i(6, 8, 1), mad.darkened(0.15))
	v.caixa(Vector3i(3, 8, 1), Vector3i(7, 8, 1), mad)
	v.caixa(Vector3i(4, 5, 1), Vector3i(4, 7, 1), Color("#c8b48a"))
	v.caixa(Vector3i(4, 4, 1), Vector3i(4, 4, 1), Color("#5e5a52"))
	# barris e corda
	v.caixa(Vector3i(5, 2, 5), Vector3i(6, 3, 6), Color("#8a6a3a"))
	v.por(Vector3i(5, 4, 5), Color("#6a4a2a"))
	v.caixa(Vector3i(1, 2, 6), Vector3i(2, 2, 7), Color("#c8b48a"))
	_bandeira(v, w - 1, 2, d - 1, telhado, mad.darkened(0.2))


static func _ferraria(v: VoxelBuilder, w: int, d: int, pal: Dictionary, telhado: Color, _faccao: String) -> void:
	_laje(v, 0, 0, w - 1, d - 1, 0, 0, pal["base"])
	_laje(v, 0, 2, w - 1, d - 1, 1, 4, pal["parede"])
	_telhado(v, 0, 2, w - 1, d - 1, 5, telhado)
	v.caixa(Vector3i(w - 2, 1, 3), Vector3i(w - 1, 11, 4), pal["pedra"])  # chaminé
	v.por(Vector3i(w - 2, 11, 3), Color("#ff7a2a"), 2.0)
	v.caixa(Vector3i(1, 1, 0), Vector3i(2, 2, 1), Color("#3a3d42"))  # bigorna
	v.caixa(Vector3i(0, 3, 0), Vector3i(3, 3, 1), Color("#3a3d42"))
	v.caixa(Vector3i(4, 1, 0), Vector3i(5, 1, 1), Color("#ff6a1a"), 2.5)  # brasas da forja


static func _oficina(v: VoxelBuilder, w: int, d: int, pal: Dictionary, telhado: Color, _faccao: String) -> void:
	_laje(v, 0, 0, w - 1, d - 1, 0, 0, pal["base"])
	v.caixa(Vector3i(0, 1, 0), Vector3i(0, 7, d - 1), pal["parede"])
	v.caixa(Vector3i(w - 1, 1, 0), Vector3i(w - 1, 7, d - 1), pal["parede"])
	v.caixa(Vector3i(0, 1, 0), Vector3i(w - 1, 7, 0), pal["parede"])
	_telhado(v, 0, 0, w - 1, d - 1, 8, telhado)
	# frente aberta com uma roda gigante e tábuas
	v.caixa(Vector3i(2, 1, 4), Vector3i(3, 5, 4), Color("#3a2a20"))
	v.caixa(Vector3i(1, 2, 4), Vector3i(4, 4, 4), Color("#3a2a20"))
	v.caixa(Vector3i(6, 1, 3), Vector3i(10, 1, 8), pal["madeira"].lightened(0.1))
	v.caixa(Vector3i(7, 2, 5), Vector3i(9, 5, 5), pal["madeira"])


static func _santuario(v: VoxelBuilder, w: int, d: int, pal: Dictionary, telhado: Color, faccao: String) -> void:
	_laje(v, 0, 0, w - 1, d - 1, 0, 0, pal["base"])
	_laje(v, 1, 1, w - 2, d - 2, 1, 2, pal["pedra"])
	_laje(v, 2, 2, w - 3, d - 3, 3, 13, pal["parede"])
	for y in [6, 10]:
		_janela(v, Vector3i(3, y, d - 3), pal)
	match faccao:
		"magicos":
			v.cristal(Vector3(4, 14, 4), Vector3.UP, 7.0, 1.6, pal["brilho"], 1.5)
		"corrompidos":
			v.esfera(Vector3(4, 16, 4), 2.2, pal["pedra"])
			v.esfera(Vector3(4, 16, 5.2), 1.2, pal["brilho"], 2.5, 0.2)  # olho
		"afogados":
			# sino de navio afundado pendurado num mastro torto
			v.caixa(Vector3i(4, 14, 4), Vector3i(4, 21, 4), pal["madeira"])
			v.caixa(Vector3i(2, 21, 4), Vector3i(6, 21, 4), pal["madeira"])
			v.caixa(Vector3i(3, 17, 3), Vector3i(5, 20, 5), Color("#7a8a5a"), 0.0, 0.35)
			v.por(Vector3i(4, 16, 4), pal["brilho"], 2.5)
		"forjados":
			# bigorna gigante com runa acesa
			v.caixa(Vector3i(2, 14, 3), Vector3i(6, 15, 5), Color("#3a3d42"), 0.0, 0.4)
			v.caixa(Vector3i(3, 16, 2), Vector3i(5, 17, 6), Color("#4a4d52"), 0.0, 0.45)
			v.caixa(Vector3i(4, 16, 7), Vector3i(4, 16, 7), Color("#4a4d52"), 0.0, 0.45)
			v.caixa(Vector3i(3, 17, 4), Vector3i(5, 17, 4), pal["brilho"], 2.5)
		"feras":
			# círculo de pedras em pé com uma caveira de chifres
			for k in 6:
				var ang := TAU * k / 6.0
				var px := 4 + roundi(cos(ang) * 3.0)
				var pz := 4 + roundi(sin(ang) * 3.0)
				v.caixa(Vector3i(px, 14, pz), Vector3i(px, 16 + k % 2 * 2, pz), pal["pedra"])
			v.caixa(Vector3i(3, 14, 3), Vector3i(5, 16, 5), pal["detalhe"])
			v.caixa(Vector3i(2, 17, 4), Vector3i(6, 17, 4), pal["detalhe"])
			v.por(Vector3i(2, 18, 4), pal["detalhe"])
			v.por(Vector3i(6, 18, 4), pal["detalhe"])
			v.por(Vector3i(4, 15, 6), pal["brilho"], 2.0)
		_:
			_cone(v, 4.0, 4.0, 2.6, 14, 6, telhado)
			v.caixa(Vector3i(3, 20, 3), Vector3i(4, 22, 4), pal["detalhe"], 0.8)


## Casinha de morador com chaminé, mesinha de café e banco na frente.
static func _casa(v: VoxelBuilder, w: int, d: int, pal: Dictionary, telhado: Color, faccao: String) -> void:
	_laje(v, 0, 0, w - 1, d - 1, 0, 0, pal["base"].lightened(0.1))
	_laje(v, 1, 1, w - 2, d - 3, 1, 4, pal["parede"])
	_telhado(v, 1, 1, w - 2, d - 3, 5, telhado.lightened(0.05))
	_porta(v, w / 2, d - 3, 2, 3, pal)
	_janela(v, Vector3i(2, 3, d - 3), pal)
	_janela(v, Vector3i(w - 3, 3, 1), pal)
	v.caixa(Vector3i(w - 3, 5, 2), Vector3i(w - 2, 9, 3), pal["pedra"])  # chaminé
	v.por(Vector3i(w - 3, 10, 2), Color("#8a8a8a"), 0.0, 0.9)
	# varanda: mesinha com caneca e banco
	v.caixa(Vector3i(0, 1, d - 2), Vector3i(1, 1, d - 1), pal["madeira"].lightened(0.15))
	v.por(Vector3i(0, 2, d - 2), Color("#e8e0d0"))
	v.caixa(Vector3i(3, 1, d - 1), Vector3i(4, 1, d - 1), pal["madeira"])
	# flores na janela
	var flor := Color("#e86a8a") if faccao != "corrompidos" else Color("#b06aff")
	v.por(Vector3i(2, 2, d - 2), flor, 0.3)
	v.por(Vector3i(3, 2, d - 2), Color("#e8d040"), 0.3)


## Extrator: casa de máquinas com tanque de ouro. Devolve a altura do topo.
static func _extrator(v: VoxelBuilder, w: int, d: int, pal: Dictionary, telhado: Color) -> int:
	var ferro := Color("#4a4e56")
	_laje(v, 0, 0, w - 1, d - 1, 0, 0, pal["base"])
	_laje(v, 1, 1, w - 2, d - 2, 1, 5, pal["pedra"])
	v.caixa(Vector3i(1, 3, 1), Vector3i(w - 2, 3, d - 2), ferro, 0.0, 0.35)
	_laje(v, 2, 2, w - 3, d - 3, 6, 6, telhado)
	# tanque de ouro e cano de saída nos quatro lados
	v.caixa(Vector3i(2, 1, d - 1), Vector3i(3, 3, d - 1), Color("#d4a94a"), 0.6, 0.3)
	for p in [Vector3i(w / 2, 1, 0), Vector3i(w / 2, 1, d - 1), Vector3i(0, 1, d / 2), Vector3i(w - 1, 1, d / 2)]:
		v.por(p, ferro)
	v.caixa(Vector3i(3, 7, 3), Vector3i(4, 8, 4), ferro)
	return 9


static func _extrator_roda(pal: Dictionary) -> VoxelBuilder:
	var t := VoxelBuilder.new(T)
	var ferro := Color("#5a5e66")
	t.caixa(Vector3i(-3, 0, 0), Vector3i(2, 0, 0), ferro, 0.0, 0.35)
	t.caixa(Vector3i(0, 0, -3), Vector3i(0, 0, 2), ferro, 0.0, 0.35)
	t.caixa(Vector3i(-1, 1, -1), Vector3i(0, 1, 0), Color("#ffd23f"), 1.2, 0.25)
	t.por(Vector3i(-3, 1, 0), pal["detalhe"])
	t.por(Vector3i(2, 1, 0), pal["detalhe"])
	return t


## Bomba de elixir: tanque redondo de elixir rosa brilhante com cintas de
## ferro, sobre uma base de pedra com canos enfiados no chão.
static func _bomba_elixir(v: VoxelBuilder, w: int, d: int, pal: Dictionary, telhado: Color) -> int:
	var ferro := Color("#3e424a")
	var cobre := Color("#b06a3a")
	var elixir := Color("#ff4fd2")
	_laje(v, 0, 0, w - 1, d - 1, 0, 0, pal["base"])
	_laje(v, 1, 1, w - 2, d - 2, 1, 1, pal["pedra"])
	var cx := (w - 1) * 0.5
	var cz := (d - 1) * 0.5
	for y in range(2, 9):
		for x in w:
			for z in d:
				var r := Vector2(x - cx, z - cz).length()
				if r > 2.9:
					continue
				var borda := r > 1.9
				if y == 2 or y == 8:
					v.por(Vector3i(x, y, z), ferro if borda else ferro.lightened(0.1), 0.0, 0.35)
				elif borda:
					# cintas e colunas de ferro; o resto é vidro cheio de elixir
					var coluna := (x == 1 or x == w - 2) and absf(z - cz) < 0.6 or (z == 1 or z == d - 2) and absf(x - cx) < 0.6
					if y == 5 or coluna:
						v.por(Vector3i(x, y, z), ferro, 0.0, 0.35)
					else:
						var bolha := VoxelBuilder.aleatorio(Vector3i(x, y, z), 41) > 0.82
						v.por(Vector3i(x, y, z), elixir.lightened(0.35) if bolha else elixir.lerp(Color("#b02a9a"), float(y % 2) * 0.25), 1.3, 0.1)
	# tampa em domo e rebites de cobre
	_laje(v, 2, 2, w - 3, d - 3, 9, 9, ferro.lightened(0.05))
	v.caixa(Vector3i(3, 10, 3), Vector3i(w - 4, 10, d - 4), cobre, 0.0, 0.3)
	# canos que descem para o chão nos cantos e faixa da cor do dono
	for c in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, d - 1), Vector2i(w - 1, d - 1)]:
		v.caixa(Vector3i(c.x, 1, c.y), Vector3i(c.x, 4, c.y), cobre, 0.0, 0.3)
		v.por(Vector3i(c.x, 5, c.y), cobre.darkened(0.3))
	v.caixa(Vector3i(0, 1, d / 2), Vector3i(0, 1, d / 2), telhado)
	v.caixa(Vector3i(w - 1, 1, d / 2 - 1), Vector3i(w - 1, 1, d / 2 - 1), telhado)
	# placa de perigo
	v.por(Vector3i(w / 2, 3, 0), Color("#f2c230"), 0.2)
	v.por(Vector3i(w / 2 - 1, 3, 0), Color("#1e1e22"))
	return 11


static func _bomba_elixir_pistao() -> VoxelBuilder:
	var t := VoxelBuilder.new(T)
	var ferro := Color("#5a5e66")
	t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 2, 0), ferro, 0.0, 0.35)
	t.caixa(Vector3i(-2, 3, -2), Vector3i(1, 3, 1), Color("#3e424a"), 0.0, 0.35)
	t.caixa(Vector3i(-1, 4, -1), Vector3i(0, 4, 0), Color("#ff4fd2"), 1.6, 0.1)
	return t


# --- Torres --------------------------------------------------------------------

## Corpo da torre (fixo). Devolve a altura (em voxels) onde fica o topo.
static func _torre_base(v: VoxelBuilder, w: int, d: int, pal: Dictionary, _telhado: Color, faccao: String, tipo: String) -> int:
	var alto := 12
	match tipo:
		"posto_guarda": alto = 9
		"obelisco": alto = 4
		"totem_devorador": alto = 5
		"poco_lodo": alto = 3
		"torre_chamas", "torre_canhao", "torre_bombas": alto = 10
		"torre_vigia": alto = 16
		"estandarte_guerra": alto = 2
		"torre_morteiro", "torre_vapor": alto = 8
		"torre_espinhos": alto = 6
		"ninho_metralhadora": alto = 3
	_laje(v, 0, 0, w - 1, d - 1, 0, 0, pal["base"])
	if tipo == "obelisco":
		_laje(v, 1, 1, w - 2, d - 2, 1, alto - 1, pal["pedra"])
		return alto
	if tipo == "torre_vigia":
		# torre fina de madeira com escada e plataforma
		for c in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, d - 1), Vector2i(w - 1, d - 1)]:
			v.caixa(Vector3i(c.x, 1, c.y), Vector3i(c.x, alto - 1, c.y), pal["madeira"])
		for y in range(3, alto, 4):
			v.caixa(Vector3i(0, y, 0), Vector3i(w - 1, y, 0), pal["madeira"].darkened(0.2))
			v.caixa(Vector3i(0, y, d - 1), Vector3i(w - 1, y, d - 1), pal["madeira"].darkened(0.2))
		return alto
	if tipo == "estandarte_guerra":
		_laje(v, 0, 0, w - 1, d - 1, 1, 1, pal["pedra"])
		return alto
	if tipo == "torre_espinhos":
		# tronco grosso de árvore com raízes
		for x in w:
			for z in d:
				var dc := Vector2(x - (w - 1) * 0.5, z - (d - 1) * 0.5).length()
				if dc <= w * 0.42:
					v.caixa(Vector3i(x, 1, z), Vector3i(x, alto - 1, z), Color("#5a3a22").darkened(0.1 * float((x + z) % 2)))
				elif dc <= w * 0.55 and (x + z) % 3 == 0:
					v.por(Vector3i(x, 1, z), Color("#4a2e1a"))
		return alto
	if tipo == "poco_lodo":
		# poço redondo de pedra com lodo brilhante dentro
		for x in w:
			for z in d:
				var dc := Vector2(x - (w - 1) * 0.5, z - (d - 1) * 0.5).length()
				if dc <= w * 0.5:
					v.caixa(Vector3i(x, 1, z), Vector3i(x, alto - 1, z), pal["pedra"] if dc > w * 0.5 - 1.6 else Color("#2a6a52"),
						0.0 if dc > w * 0.5 - 1.6 else 0.8)
		return alto
	if tipo == "totem_devorador":
		_laje(v, 1, 1, w - 2, d - 2, 1, 2, pal["pedra"])
		v.caixa(Vector3i(3, 3, 3), Vector3i(4, alto - 1, 4), pal["madeira"])
		return alto
	var mat: Color = pal["madeira"] if faccao == "goblins" else pal["parede"]
	_laje(v, 1, 1, w - 2, d - 2, 1, alto - 2, mat)
	v.caixa(Vector3i(1, 1, 1), Vector3i(w - 2, 2, d - 2), pal["pedra"])
	# plataforma mais larga com ameias
	_laje(v, 0, 0, w - 1, d - 1, alto - 1, alto - 1, pal["pedra"])
	_ameias(v, 0, 0, w - 1, d - 1, alto, pal["pedra"])
	_janela(v, Vector3i(3, alto - 4, d - 2), pal)
	_janela(v, Vector3i(4, alto - 6, 1), pal, false)
	if faccao == "goblins":
		# remendos de sucata
		v.caixa(Vector3i(1, 4, d - 2), Vector3i(2, 6, d - 2), pal["detalhe"])
		v.caixa(Vector3i(w - 2, 7, 2), Vector3i(w - 2, 9, 3), pal["detalhe"])
	return alto


## Topo giratório de cada tipo de torre (centrado em x/z = 0, base em y = 0).
static func _torre_topo(tipo: String, pal: Dictionary, telhado: Color, faccao: String) -> VoxelBuilder:
	var t := VoxelBuilder.new(T)
	t.variacao = 0.06
	match tipo:
		"torre_vigia":
			t.caixa(Vector3i(-3, 0, -3), Vector3i(2, 0, 2), pal["madeira"].lightened(0.1))
			for c in [Vector2i(-3, -3), Vector2i(2, -3), Vector2i(-3, 2), Vector2i(2, 2)]:
				t.caixa(Vector3i(c.x, 1, c.y), Vector3i(c.x, 3, c.y), pal["madeira"])
			_cone(t, 0.0, 0.0, 3.6, 4, 3, telhado)
			t.por(Vector3i(0, 2, 2), Color("#ffd870"), 2.0)  # lampião
		"estandarte_guerra":
			t.caixa(Vector3i(0, 0, 0), Vector3i(0, 16, 0), pal["madeira"])
			t.caixa(Vector3i(-3, 15, 0), Vector3i(3, 15, 0), pal["madeira"])
			t.caixa(Vector3i(-3, 8, 0), Vector3i(3, 14, 0), telhado)
			for x in [-3, -1, 1, 3]:
				t.por(Vector3i(x, 7, 0), telhado.darkened(0.25))
			t.caixa(Vector3i(-1, 10, 1), Vector3i(1, 12, 1), pal["detalhe"], 0.6)
			t.por(Vector3i(0, 17, 0), pal["detalhe"], 0.5, 0.3)
		"ninho_metralhadora":
			# bunker baixo de sacos de areia com a metralhadora no tripé
			for x in range(-4, 4):
				for z in range(-4, 4):
					if x == -4 or x == 3 or z == -4 or z == 3:
						for k in 2:
							t.por(Vector3i(x, k, z), GuerraVoxel.AREIA.darkened(0.08 * float((x + z + k) % 2)))
			t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 1, 0), GuerraVoxel.ACO_ESC)
			t.caixa(Vector3i(-1, 2, -2), Vector3i(0, 2, 5), GuerraVoxel.ACO_ESC, 0.0, 0.3)
			t.caixa(Vector3i(-3, 2, 2), Vector3i(2, 3, 2), GuerraVoxel.OLIVA_ESC)
			t.esvaziar(Vector3i(-1, 2, 2), Vector3i(0, 2, 2))
			t.por(Vector3i(1, 2, -1), Color("#d8b040"))  # cinta de balas
			t.por(Vector3i(-3, 2, -3), telhado)
		"torre_morteiro":
			t.caixa(Vector3i(-3, 0, -3), Vector3i(2, 1, 2), Color("#4a4d52"), 0.0, 0.3)
			for k in 7:  # tubo grosso inclinado
				t.caixa(Vector3i(-2, 2 + k, -2 + k / 2), Vector3i(1, 2 + k, 1 + k / 2), Color("#3a3d42"), 0.0, 0.35)
			t.caixa(Vector3i(-1, 9, 2), Vector3i(0, 9, 3), Color("#1a1a1e"))
			t.por(Vector3i(2, 2, -3), Color("#ff9a4a"), 1.5)
		"torre_vapor":
			t.caixa(Vector3i(-3, 0, -3), Vector3i(2, 3, 2), Color("#6a5a4a"))  # caldeira
			t.caixa(Vector3i(-3, 1, -3), Vector3i(2, 1, 2), Color("#c08a3a"), 0.2, 0.4)
			for x in [-3, 1]:  # dois canos
				t.caixa(Vector3i(x, 2, 0), Vector3i(x + 1, 3, 6), Color("#3a3d42"), 0.0, 0.4)
				t.caixa(Vector3i(x, 2, 7), Vector3i(x + 1, 3, 7), Color("#c08a3a"), 0.0, 0.4)
			t.caixa(Vector3i(-1, 4, -2), Vector3i(0, 8, -1), Color("#4a4d52"), 0.0, 0.3)  # chaminé
			t.por(Vector3i(-1, 9, -2), Color("#ff9a4a"), 2.0)
		"torre_espinhos":
			for k in 10:  # copa espinhosa
				var ang := TAU * k / 10.0
				var b := Vector3(cos(ang) * 2.5, 2.0 + float(k % 3), sin(ang) * 2.5)
				t.linha(Vector3(0, 0, 0), b, Color("#4a6a2a"))
				t.linha(b, b * 1.6 + Vector3(0, 1, 0), Color("#e6dcc4"))
			t.esfera(Vector3(0, 3.0, 0), 2.6, Color("#3e5a24"))
			t.esfera(Vector3(0, 4.5, 0), 1.0, Color("#ff7a4a"), 1.5)
		"torre_flechas", "posto_guarda", "torre_sino":
			for c in [Vector2i(-3, -3), Vector2i(2, -3), Vector2i(-3, 2), Vector2i(2, 2)]:
				t.caixa(Vector3i(c.x, 1, c.y), Vector3i(c.x, 4, c.y), pal["madeira"])
			if faccao == "magicos":
				_cone(t, 0.0, 0.0, 4.2, 5, 6, telhado)
			else:
				_cone(t, 0.0, 0.0, 4.0, 5, 4, telhado)
			if tipo == "torre_sino":
				t.caixa(Vector3i(-1, 2, -1), Vector3i(0, 4, 0), Color("#c89a3a"), 0.2, 0.3)
				t.caixa(Vector3i(-2, 2, -2), Vector3i(1, 2, 1), Color("#c89a3a"), 0.2, 0.3)
			if tipo == "posto_guarda":
				t.caixa(Vector3i(-4, 9, -1), Vector3i(-4, 13, -1), pal["madeira"])
				t.caixa(Vector3i(-3, 11, -1), Vector3i(-1, 13, -1), telhado)
		"torre_balista":
			t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 1, 0), pal["madeira"])
			t.caixa(Vector3i(-1, 2, -4), Vector3i(0, 2, 5), pal["madeira"])  # trilho
			t.caixa(Vector3i(-5, 2, 3), Vector3i(4, 2, 3), pal["madeira"].darkened(0.2))  # arco
			t.caixa(Vector3i(-5, 2, 2), Vector3i(-5, 2, 2), pal["madeira"].darkened(0.2))
			t.caixa(Vector3i(4, 2, 2), Vector3i(4, 2, 2), pal["madeira"].darkened(0.2))
			t.caixa(Vector3i(-1, 3, -2), Vector3i(0, 3, 6), Color("#a0a4aa"), 0.0, 0.3)  # virote
		"torre_geada":
			t.cristal(Vector3(0, 0, 0), Vector3.UP, 6.0, 1.8, Color("#bfe6f7"), 1.2)
			t.cristal(Vector3(1.5, 0, 0.5), Vector3(0.5, 1, 0.2), 3.5, 0.9, Color("#8fe3ff"), 1.5)
			t.cristal(Vector3(-1.5, 0, -0.5), Vector3(-0.5, 1, -0.3), 3.0, 0.8, Color("#8fe3ff"), 1.5)
		"torre_chamas":
			t.caixa(Vector3i(-2, 0, -2), Vector3i(1, 2, 1), Color("#3a3d42"))  # braseiro
			t.caixa(Vector3i(-1, 1, 1), Vector3i(0, 2, 4), Color("#3a3d42"))  # bocal
			t.esfera(Vector3(0, 3.5, 0), 1.6, Color("#ff7a1a"), 3.0, 0.2)
			t.por(Vector3i(0, 5, 0), Color("#ffd23f"), 3.0)
		"torre_canhao", "torre_bombas":
			t.caixa(Vector3i(-2, 0, -2), Vector3i(1, 1, 1), pal["madeira"])
			if tipo == "torre_canhao":
				t.caixa(Vector3i(-1, 2, -3), Vector3i(0, 3, 4), Color("#2e3138"))
				t.caixa(Vector3i(-2, 1, -3), Vector3i(1, 4, -2), Color("#2e3138"))
			else:
				t.caixa(Vector3i(-1, 2, -1), Vector3i(0, 6, 0), pal["madeira"])  # braço da catapulta
				t.caixa(Vector3i(-2, 6, 0), Vector3i(1, 7, 2), pal["madeira"])
				t.caixa(Vector3i(-1, 8, 1), Vector3i(0, 8, 1), Color("#2a2a2a"))
				t.por(Vector3i(0, 9, 1), Color("#ffb02e"), 2.5)
				for p in [Vector3i(2, 0, -2), Vector3i(-3, 0, 1)]:
					t.caixa(p, p + Vector3i(1, 1, 1), Color("#6b4a2a"))
		"torre_raios":
			t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 4, 0), Color("#7a6a4a"), 0.0, 0.3)
			for y in [1, 3]:
				t.caixa(Vector3i(-2, y, -2), Vector3i(1, y, 1), Color("#a88a4a"), 0.0, 0.3)
			t.esfera(Vector3(0, 6.5, 0), 1.8, Color("#9fd8ff"), 3.0, 0.15)
		"torre_reparo":
			t.caixa(Vector3i(-1, 0, -1), Vector3i(0, 3, 0), pal["madeira"])
			t.caixa(Vector3i(-3, 4, -1), Vector3i(2, 5, 0), Color("#8a929c"), 0.0, 0.3)  # martelo
			t.esfera(Vector3(0, 7, 0), 1.2, Color("#6aff9a"), 2.5, 0.2)
		"obelisco":
			for y in 14:
				var r := 2.2 * (1.0 - float(y) / 16.0)
				for x in range(-3, 3):
					for z in range(-3, 3):
						if absf(x + 0.5) + absf(z + 0.5) <= r + 0.6:
							t.por(Vector3i(x, y, z), Color("#e6ecf4") if y % 4 != 0 else Color("#8fe3ff"), 0.0 if y % 4 != 0 else 1.5)
			t.cristal(Vector3(0, 14, 0), Vector3.UP, 3.0, 1.0, Color("#c9f4ff"), 2.5)
		"poco_lodo":
			# tentáculos de lodo girando sobre o poço
			for k in 4:
				var ang := TAU * k / 4.0
				var b := Vector3(cos(ang) * 1.8, 0, sin(ang) * 1.8)
				t.linha(b, b * 1.4 + Vector3(0, 4, 0), Color("#3fe0b0"), 1.2)
				t.por(Vector3i((b * 1.4 + Vector3(0, 4.5, 0)).floor()), Color("#9affe0"), 2.5)
			t.esfera(Vector3(0, 1.0, 0), 1.6, Color("#5affc8"), 2.0, 0.1)
		"totem_devorador":
			t.caixa(Vector3i(-2, 0, -2), Vector3i(1, 6, 1), pal["madeira"])
			t.caixa(Vector3i(-3, 2, -1), Vector3i(2, 2, 0), pal["detalhe"])  # chifres de osso
			t.caixa(Vector3i(-4, 3, -1), Vector3i(-4, 5, 0), pal["detalhe"])
			t.caixa(Vector3i(3, 3, -1), Vector3i(3, 5, 0), pal["detalhe"])
			t.esfera(Vector3(0, 8.5, 0), 2.0, pal["pedra"])
			t.esfera(Vector3(0, 8.5, 1.3), 1.1, pal["brilho"], 3.0, 0.2)
			t.caixa(Vector3i(-1, 4, 2), Vector3i(0, 4, 2), pal["brilho"], 2.0)
	return t


# --- Barreiras -----------------------------------------------------------------

## Peça central da barreira (sempre presente), centrada em x/z.
static func barreira_poste(tipo: String, faccao: String, cor: Color) -> VoxelBuilder:
	var pal: Dictionary = PALETAS.get(faccao, PALETAS["humanos"])
	var v := VoxelBuilder.new(T)
	v.variacao = 0.1
	match tipo:
		"palicada":
			v.caixa(Vector3i(-1, 0, -1), Vector3i(0, 6, 0), pal["madeira"])
			v.por(Vector3i(-1, 7, -1), pal["madeira"].lightened(0.15))
		"muralha":
			v.caixa(Vector3i(-2, 0, -2), Vector3i(1, 7, 1), pal["pedra"].lightened(0.05))
			_ameias(v, -2, -2, 1, 1, 8, pal["pedra"])
			if faccao == "corrompidos":
				v.veias(pal["brilho"], 1.5, 7, 0.08)
		"portao":
			v.caixa(Vector3i(-2, 0, -2), Vector3i(-2, 8, 1), pal["pedra"])
			v.caixa(Vector3i(1, 0, -2), Vector3i(1, 8, 1), pal["pedra"])
			v.caixa(Vector3i(-2, 8, -2), Vector3i(1, 8, 1), pal["pedra"])
			v.caixa(Vector3i(-1, 9, -1), Vector3i(0, 9, 0), cor)
		"estacas":
			for p in [Vector3i(-2, 0, -2), Vector3i(1, 0, -1), Vector3i(-1, 0, 1), Vector3i(0, 0, -2)]:
				v.linha(Vector3(p) + Vector3(0.5, 0, 0.5), Vector3(p) + Vector3(0.5, 3.5, 1.5), pal["madeira"])
				v.por(p + Vector3i(0, 3, 1), Color("#d8d0bd"))
		"muralha_reforcada":
			var ferro := Color("#4a4e56")
			v.caixa(Vector3i(-2, 0, -2), Vector3i(1, 9, 1), pal["pedra"].lightened(0.1))
			for y in [2, 6]:
				v.caixa(Vector3i(-2, y, -2), Vector3i(1, y, 1), ferro, 0.0, 0.35)
			_ameias(v, -2, -2, 1, 1, 10, pal["pedra"].lightened(0.1))
			v.por(Vector3i(-1, 11, -1), cor)
			if faccao == "corrompidos":
				v.veias(pal["brilho"], 1.5, 9, 0.08)
		"fosso":
			# canteiro de obra: terra revirada e uma pá
			v.caixa(Vector3i(-2, 0, -2), Vector3i(1, 0, 1), Color("#5a4630"))
			v.caixa(Vector3i(-2, 1, -2), Vector3i(-2, 1, 1), Color("#6a5238"))
			v.caixa(Vector3i(1, 1, -1), Vector3i(1, 2, 0), Color("#6a5238"))
			v.linha(Vector3(-0.5, 1, 0.5), Vector3(0.5, 4.5, -0.5), pal["madeira"])
			v.por(Vector3i(-1, 1, 0), Color("#8a8e96"))
		"ponte_levadica":
			# dois postes com correntes, nas pontas da travessia (eixo z)
			for z in [-2, 1]:
				v.caixa(Vector3i(-2, -1, z), Vector3i(-2, 6, z), pal["pedra"])
				v.caixa(Vector3i(1, -1, z), Vector3i(1, 6, z), pal["pedra"])
			v.caixa(Vector3i(-2, 7, -2), Vector3i(1, 7, -2), pal["madeira"])
			v.por(Vector3i(-1, 8, -2), cor)
			v.por(Vector3i(0, 8, -2), cor)
		"fosso_estacas":
			# tampa de galhos e folhas (o dono vê; o inimigo não)
			v.caixa(Vector3i(-2, 0, -2), Vector3i(1, 0, 1), Color("#4a5a2a"))
			for p in [Vector3i(-2, 1, -1), Vector3i(0, 1, 1), Vector3i(1, 1, -2)]:
				v.por(p, Color("#6a7a3a"))
			v.por(Vector3i(-1, 1, 0), Color("#8a6a3a"))
		"cano":
			var metal := Color("#6a6e76") if faccao != "goblins" else Color("#7a5a3a")
			v.caixa(Vector3i(-1, 0, -1), Vector3i(0, 1, 0), metal, 0.0, 0.35)
			v.por(Vector3i(-1, 2, -1), Color("#d4a94a"), 0.5, 0.3)
		"mina_terrestre":
			v.caixa(Vector3i(-1, 0, -1), Vector3i(0, 0, 0), Color("#3a3d42"))
			v.por(Vector3i(-1, 1, -1), Color("#ff3a2a"), 2.0)
			v.caixa(Vector3i(-2, 0, 1), Vector3i(1, 0, 1), Color("#5a4630"))
	return v


## Tabuleiro da ponte levadiça: 1 célula de comprimento ao longo de +Z,
## centrado em z = 0 (a dobradiça fica em z = -0,5).
static func ponte_tabuleiro(faccao: String, cor: Color) -> VoxelBuilder:
	var pal: Dictionary = PALETAS.get(faccao, PALETAS["humanos"])
	var v := VoxelBuilder.new(T)
	v.variacao = 0.1
	for z in range(-2, 2):
		v.caixa(Vector3i(-2, -1, z), Vector3i(1, -1, z), pal["madeira"].darkened(0.1 * float(z % 2 == 0)))
	v.caixa(Vector3i(-2, 0, -2), Vector3i(-2, 0, 1), Color("#3a3d42"))
	v.caixa(Vector3i(1, 0, -2), Vector3i(1, 0, 1), Color("#3a3d42"))
	v.por(Vector3i(-1, 0, 1), cor)
	return v


## Ligação da peça central até a borda +X da célula (gira para as 4 direções).
static func barreira_braco(tipo: String, faccao: String, _cor: Color) -> VoxelBuilder:
	var pal: Dictionary = PALETAS.get(faccao, PALETAS["humanos"])
	var v := VoxelBuilder.new(T)
	v.variacao = 0.1
	match tipo:
		"palicada":
			for x in [1, 2]:
				v.caixa(Vector3i(x - 1, 0, -1), Vector3i(x - 1, 5 + x % 2, 0), pal["madeira"].darkened(0.05 * x))
			v.caixa(Vector3i(0, 3, -1), Vector3i(1, 3, -1), pal["madeira"].darkened(0.3))
		"muralha":
			v.caixa(Vector3i(0, 0, -2), Vector3i(1, 6, 1), pal["pedra"])
			v.por(Vector3i(1, 7, -2), pal["pedra"])
			v.por(Vector3i(1, 7, 1), pal["pedra"])
		"muralha_reforcada":
			v.caixa(Vector3i(0, 0, -2), Vector3i(1, 8, 1), pal["pedra"].lightened(0.05))
			v.caixa(Vector3i(0, 2, -2), Vector3i(1, 2, 1), Color("#4a4e56"), 0.0, 0.35)
			v.caixa(Vector3i(0, 6, -2), Vector3i(1, 6, 1), Color("#4a4e56"), 0.0, 0.35)
			v.por(Vector3i(1, 9, -2), pal["pedra"])
			v.por(Vector3i(1, 9, 1), pal["pedra"])
		"cano":
			var metal := Color("#6a6e76") if faccao != "goblins" else Color("#7a5a3a")
			v.caixa(Vector3i(0, 0, -1), Vector3i(1, 1, 0), metal.darkened(0.08), 0.0, 0.35)
			v.por(Vector3i(1, 1, -1), Color("#d4a94a"), 0.4, 0.3)
		_:
			pass
	return v


## Folha do portão (abre quando aliados passam).
static func portao_folha(faccao: String, cor: Color) -> VoxelBuilder:
	var pal: Dictionary = PALETAS.get(faccao, PALETAS["humanos"])
	var v := VoxelBuilder.new(T)
	v.caixa(Vector3i(-1, 0, 0), Vector3i(0, 7, 0), pal["madeira"])
	v.caixa(Vector3i(-1, 3, 0), Vector3i(0, 4, 0), cor)
	v.caixa(Vector3i(-1, 1, 0), Vector3i(0, 1, 0), Color("#3a3d42"))
	v.caixa(Vector3i(-1, 6, 0), Vector3i(0, 6, 0), Color("#3a3d42"))
	return v


# --- Enfeites de facção ----------------------------------------------------------

static func _enfeite_faccao(v: VoxelBuilder, faccao: String, pal: Dictionary, tipo: String) -> void:
	match faccao:
		"magicos":
			if tipo in ["fortaleza", "quartel", "santuario"]:
				v.veias(pal["brilho"], 0.8, 11, 0.02, 0.09)
		"corrompidos":
			v.veias(pal["brilho"], 0.9, 13, 0.022, 0.09)
		"afogados":
			v.geada(Color("#4a7a4a"), 0.25, 17)  # musgo e algas no topo
			v.veias(pal["brilho"], 0.6, 19, 0.015, 0.09)
		"forjados":
			if tipo in ["fortaleza", "quartel", "ferraria", "santuario"]:
				v.veias(pal["brilho"], 0.7, 23, 0.012, 0.09)  # brasas nas frestas
		"feras":
			v.geada(Color("#6a8a3a"), 0.2, 29)  # capim e cipó no topo
		"goblins":
			pass
