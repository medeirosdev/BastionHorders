class_name ModelosRTS
extends RefCounted
## Cache de todos os modelos da partida: unidades (rigs animados), estruturas,
## barreiras, cenário e projéteis. Cada modelo é gerado uma vez por
## combinação (tipo, facção, cor).

static var _rigs: Dictionary = {}     # chave -> PackedScene
static var _malhas: Dictionary = {}   # chave -> ArrayMesh
static var _voxels: Dictionary = {}   # chave -> [PackedVector3Array, PackedColorArray] (para destroços)
static var _estruturas: Dictionary = {}  # chave -> {base, topo, altura_topo}


# --- Unidades -------------------------------------------------------------------

static func rig_unidade(modelo: String, cor: Color) -> RigVoxel:
	var chave := modelo + "|" + cor.to_html()
	var cena: PackedScene = _rigs.get(chave)
	if cena == null:
		var rig: RigVoxel
		var vb: VoxelBuilder
		if GuerraVoxel.existe(modelo):
			vb = GuerraVoxel.builder(modelo, cor)
		elif FaccoesVoxel.existe(modelo):
			vb = FaccoesVoxel.builder(modelo, cor)
		elif UnidadesVoxel.existe(modelo):
			vb = UnidadesVoxel.builder(modelo, cor)
		else:
			vb = CriaturasVoxel.builder(modelo)
			Acabamento.faixa_time(vb, cor)
		Acabamento.unidade(vb)
		rig = vb.construir_rig()
		if GuerraVoxel.existe(modelo):
			GuerraVoxel.configurar(rig, modelo)
		elif FaccoesVoxel.existe(modelo):
			FaccoesVoxel.configurar(rig, modelo)
		elif UnidadesVoxel.existe(modelo):
			UnidadesVoxel.configurar(rig, modelo)
		else:
			CriaturasVoxel.configurar(rig, modelo)
		for filho in rig.find_children("*", "", true, false):
			filho.owner = rig
		cena = PackedScene.new()
		cena.pack(rig)
		rig.free()
		_rigs[chave] = cena
	return cena.instantiate() as RigVoxel


# --- Estruturas -----------------------------------------------------------------

## {"base": ArrayMesh, "topo": ArrayMesh ou null, "altura_topo": float,
##  "voxels": [pos, cores]} (malha base com canto em 0,0,0).
static func estrutura(tipo: String, faccao: String, cor: Color) -> Dictionary:
	var chave := tipo + "|" + faccao + "|" + cor.to_html()
	if _estruturas.has(chave):
		return _estruturas[chave]
	var b := EstruturasVoxel.estrutura(tipo, faccao, cor)
	var base: VoxelBuilder = b["base"]
	var res := {
		"base": base.construir(false),
		"topo": (b["topo"] as VoxelBuilder).construir(true) if b["topo"] != null else null,
		"altura_topo": b["altura_topo"],
		"voxels": _amostra_voxels(base, 260),
	}
	_estruturas[chave] = res
	return res


static func barreira(tipo: String, faccao: String, cor: Color) -> Dictionary:
	var chave := "barreira|" + tipo + "|" + faccao + "|" + cor.to_html()
	if _estruturas.has(chave):
		return _estruturas[chave]
	var poste := EstruturasVoxel.barreira_poste(tipo, faccao, cor)
	var braco := EstruturasVoxel.barreira_braco(tipo, faccao, cor)
	var pal: Dictionary = EstruturasVoxel.PALETAS.get(faccao, EstruturasVoxel.PALETAS["humanos"])
	var pedra: Color = pal["pedra"]
	var extras := [pedra.lightened(0.05), pedra.lightened(0.1)]
	Acabamento.estrutura(poste, pal, extras)
	Acabamento.estrutura(braco, pal, extras)
	var res := {
		"poste": poste.construir(true),
		"braco": braco.construir(false) if not braco.voxels.is_empty() else null,
		"folha": EstruturasVoxel.portao_folha(faccao, cor).construir(false) if tipo == "portao" \
			else (EstruturasVoxel.ponte_tabuleiro(faccao, cor).construir(false) if tipo == "ponte_levadica" else null),
		"voxels": _amostra_voxels(poste, 40),
	}
	_estruturas[chave] = res
	return res


## Voxels da superfície (posição local em metros, cor) para virar destroços.
static func _amostra_voxels(v: VoxelBuilder, maximo: int) -> Array:
	var pos := PackedVector3Array()
	var cores := PackedColorArray()
	var lista: Array = []
	for p: Vector3i in v.voxels:
		if v.exposto(p):
			lista.append(p)
	lista.shuffle()
	for i in mini(maximo, lista.size()):
		var p: Vector3i = lista[i]
		var d: Array = v.voxels[p]
		var c: Color = d[0]
		c.a = d[1]
		pos.append((Vector3(p) + Vector3(0.5, 0.5, 0.5)) * v.tamanho)
		cores.append(c)
	return [pos, cores]


# --- Cenário -----------------------------------------------------------------------

static func malha(nome: String) -> ArrayMesh:
	if _malhas.has(nome):
		return _malhas[nome]
	var m: ArrayMesh
	match nome:
		"mina": m = _mina().construir(true)
		"mina_infinita": m = _mina_infinita().construir(true)
		"mina_vazia": m = _mina(true).construir(true)
		"arvore_0": m = _arvore(0).construir(true)
		"arvore_1": m = _arvore(1).construir(true)
		"arvore_2": m = _arvore(2).construir(true)
		"pinheiro_0": m = _pinheiro(0).construir(true)
		"pinheiro_1": m = _pinheiro(1).construir(true)
		"outono_0": m = _arvore_cor(Color("#d0702a"), 0).construir(true)
		"outono_1": m = _arvore_cor(Color("#b8402a"), 1).construir(true)
		"outono_2": m = _arvore_cor(Color("#d8a830"), 2).construir(true)
		"pinheiro_neve_0": m = _pinheiro(0, true).construir(true)
		"pinheiro_neve_1": m = _pinheiro(1, true).construir(true)
		"cacto_0": m = _cacto(0).construir(true)
		"cacto_1": m = _cacto(1).construir(true)
		"arvore_seca": m = _arvore_seca().construir(true)
		"palmeira_0": m = _palmeira(0).construir(true)
		"palmeira_1": m = _palmeira(1).construir(true)
		"flor_0": m = _flores(Color("#e8d040")).construir(true)
		"flor_1": m = _flores(Color("#e86a8a")).construir(true)
		"flor_2": m = _flores(Color("#f0f0f0")).construir(true)
		"capim": m = _capim(Color("#5a8a34")).construir(true)
		"capim_neve": m = _capim(Color("#8a9a7a")).construir(true)
		"capim_seco": m = _capim(Color("#a88a4a")).construir(true)
		"rocha_0": m = _rocha(0).construir(true)
		"rocha_1": m = _rocha(1).construir(true)
		"saco_ouro": m = _saco_ouro().construir(true)
		"flecha": m = _flecha(Color("#6b4a32"), Color("#a0a4aa")).construir(true)
		"virote": m = _virote().construir(true)
		"pedra": m = _bola(2.2, Color("#8a8478"), 0.0, 0.1).construir(true)
		"pedrinha": m = _bola(0.9, Color("#8a8478"), 0.0, 0.05).construir(true)
		"bala": m = _bola(1.6, Color("#2a2c30"), 0.0, 0.1).construir(true)
		"bomba": m = _bomba().construir(true)
		"acido": m = _bola(1.8, Color("#9aff6a"), 1.5, 0.1).construir(true)
		"andaime": m = _andaime().construir(false)
		"insignia": m = _insignia().construir(true)
		"estrela": m = _estrela().construir(true)
		"tiro": m = _tiro().construir(true)
		"obus": m = _bola(1.4, Color("#3a3d30"), 0.0, 0.2).construir(true)
		"missil": m = _missil().construir(true)
		"estrela_elixir": m = _estrela(Color("#ff4fd2")).construir(true)
		"gota_elixir": m = _bola(1.2, Color("#ff4fd2"), 1.6, 0.2).construir(true)
		"caneca": m = _caneca().construir(true)
		"livro": m = _livro().construir(true)
		"pepita": m = _bola(1.1, Color("#ffd23f"), 1.4, 0.2).construir(true)
		"pedestal": m = _pedestal().construir(false)
		"marco_colina": m = _marco_colina().construir(false)
		"gema_ouro": m = _gema(Color("#ffd23f")).construir(true)
		"gema_visao": m = _gema(Color("#8fe3ff")).construir(true)
		"gema_velocidade": m = _gema(Color("#9aff8a")).construir(true)
		"caldeirao": m = _caldeirao().construir(true)
		"meteorito": m = _meteorito().construir(true)
		"tenda_mercador": m = _tenda_mercador().construir(true)
		_:
			var tv := TirosVoxel.modelo(nome)
			m = tv.construir(true) if tv != null else ArrayMesh.new()
	_malhas[nome] = m
	return m


static func _caneca() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.05)
	v.caixa(Vector3i(-1, 0, -1), Vector3i(1, 2, 1), Color("#e8e0d0"))
	v.caixa(Vector3i(0, 2, 0), Vector3i(0, 2, 0), Color("#5a3a20"))
	v.caixa(Vector3i(2, 1, 0), Vector3i(2, 2, 0), Color("#e8e0d0"))
	return v


static func _livro() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.05)
	v.caixa(Vector3i(-2, 0, -1), Vector3i(1, 2, 1), Color("#8a2a2a"))
	v.caixa(Vector3i(-2, 0, 0), Vector3i(1, 2, 0), Color("#f0e8d0"))
	return v


## Pedestal de pedra das relíquias (canto em 0,0,0 => centralizado à mão).
static func _pedestal() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.1)
	var pedra := Color("#8a847a")
	v.caixa(Vector3i(-6, 0, -6), Vector3i(5, 1, 5), pedra.darkened(0.1))
	v.caixa(Vector3i(-4, 2, -4), Vector3i(3, 7, 3), pedra)
	v.caixa(Vector3i(-5, 8, -5), Vector3i(4, 8, 4), pedra.lightened(0.1))
	for c in [Vector3i(-6, 2, -6), Vector3i(5, 2, -6), Vector3i(-6, 2, 5), Vector3i(5, 2, 5)]:
		v.caixa(c, c + Vector3i(0, 3, 0), Color("#d4a94a"), 0.4, 0.3)
	return v


## Rei da Colina: altar com braseiro no meio e um círculo de menires.
static func _marco_colina() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.1)
	var pedra := Color("#b4ad9f")
	var escura := Color("#7c776e")
	# degraus do altar
	v.caixa(Vector3i(-11, 0, -11), Vector3i(10, 1, 10), escura)
	v.caixa(Vector3i(-8, 2, -8), Vector3i(7, 3, 7), pedra.darkened(0.08))
	v.caixa(Vector3i(-5, 4, -5), Vector3i(4, 9, 4), pedra)
	# braseiro: tigela de ferro com brasas
	v.caixa(Vector3i(-6, 10, -6), Vector3i(5, 11, 5), Color("#3a3633"))
	v.caixa(Vector3i(-6, 12, -6), Vector3i(5, 13, 5), Color("#4a4440"))
	v.esvaziar(Vector3i(-5, 12, -5), Vector3i(4, 13, 4))
	v.caixa(Vector3i(-5, 12, -5), Vector3i(4, 12, 4), Color("#ff8a3a"), 1.2, 0.4)
	for k in 9:
		var a := TAU * float(k) / 9.0
		v.por(Vector3i(roundi(cos(a) * 3.0), 13, roundi(sin(a) * 3.0)), Color("#ffc060"), 1.3, 0.4)
	# ouro nas quinas do altar
	for c in [Vector3i(-5, 4, -5), Vector3i(4, 4, -5), Vector3i(-5, 4, 4), Vector3i(4, 4, 4)]:
		v.caixa(c, c + Vector3i(0, 5, 0), Color("#d4a94a"), 0.35, 0.3)
	# menires em volta (inclinados de leve, com musgo no pé)
	for k in 8:
		var a := TAU * float(k) / 8.0 + 0.2
		var cx := roundi(cos(a) * 52.0)
		var cz := roundi(sin(a) * 52.0)
		var alto := 13 + (k * 5) % 7
		for y in alto:
			var w := 3 if y < alto - 3 else 2
			var dx := (y / 6) * (1 if k % 2 == 0 else -1)
			v.caixa(Vector3i(cx - w + dx, y, cz - 2), Vector3i(cx + w - 1 + dx, y, cz + 1), pedra.darkened(0.04 * float(k % 3)))
		v.caixa(Vector3i(cx - 4, 0, cz - 3), Vector3i(cx + 3, 0, cz + 2), Color("#5a7a3a"))
		v.caixa(Vector3i(cx - 1, alto / 2, cz - 3), Vector3i(cx, alto / 2 + 1, cz - 3), Color("#7ad0ff"), 0.9, 0.3)
	return v


static func _gema(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(0.08)
	v.cristal(Vector3(0, -2, 0), Vector3.UP, 5.0, 2.2, cor, 2.0)
	v.cristal(Vector3(0, -2, 0), Vector3.DOWN, 2.5, 2.0, cor.darkened(0.2), 1.5)
	return v


## Estrela dourada sobre torres melhoradas (nível 2).
## Estrelinha de veterano (com espessura: aparece de qualquer ângulo).
static func _tiro() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.035)
	v.caixa(Vector3i(0, 0, -4), Vector3i(0, 0, 3), Color("#ffe9a0"), 3.0, 0.1)
	return v


static func _missil() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.05)
	v.caixa(Vector3i(-1, -1, -4), Vector3i(0, 0, 3), Color("#d8dcd0"), 0.0, 0.3)
	v.caixa(Vector3i(-1, -1, 4), Vector3i(0, 0, 4), Color("#c83a2a"))
	for d in [Vector3i(-2, -1, -4), Vector3i(1, -1, -4), Vector3i(-1, -2, -4), Vector3i(-1, 1, -4)]:
		v.por(d, Color("#5a5e52"))
	v.caixa(Vector3i(-1, -1, -5), Vector3i(0, 0, -5), Color("#ffb02e"), 3.0)
	return v


static func _estrela(ouro := Color("#ffd23f")) -> VoxelBuilder:
	var v := VoxelBuilder.new(0.045)
	v.caixa(Vector3i(-1, -1, -1), Vector3i(1, 1, 1), ouro, 1.6, 0.25)
	for d in [Vector3i(0, 2, 0), Vector3i(0, -2, 0), Vector3i(2, 0, 0), Vector3i(-2, 0, 0), Vector3i(0, 0, 2), Vector3i(0, 0, -2)]:
		v.por(d, ouro, 1.8, 0.25)
	return v


static func _insignia() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.1)
	var ouro := Color("#ffd23f")
	v.caixa(Vector3i(-1, 0, 0), Vector3i(1, 4, 0), ouro, 1.2, 0.25)
	v.caixa(Vector3i(-3, 2, 0), Vector3i(3, 2, 0), ouro, 1.2, 0.25)
	v.caixa(Vector3i(-2, 1, 0), Vector3i(2, 3, 0), ouro, 1.2, 0.25)
	v.por(Vector3i(0, 5, 0), ouro, 1.5)
	v.por(Vector3i(0, -1, 0), ouro, 1.5)
	return v


## Caldeirão de óleo fervente em cima da muralha.
static func _caldeirao() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.1)
	var ferro := Color("#2e3034")
	v.caixa(Vector3i(-2, 0, -2), Vector3i(2, 2, 2), ferro, 0.0, 0.4)
	v.esvaziar(Vector3i(-1, 1, -1), Vector3i(1, 2, 1))
	v.caixa(Vector3i(-1, 1, -1), Vector3i(1, 1, 1), Color("#ff8a1a"), 2.5)
	v.caixa(Vector3i(-3, 2, 0), Vector3i(-3, 3, 0), ferro)
	v.caixa(Vector3i(3, 2, 0), Vector3i(3, 3, 0), ferro)
	return v


static func _mina(vazia := false) -> VoxelBuilder:
	var v := VoxelBuilder.new(0.25)
	v.variacao = 0.12
	var rocha := Color("#6e6a62")
	v.elipsoide(Vector3(6, 0, 6), Vector3(6.2, 5.5, 6.2), rocha)
	v.elipsoide(Vector3(4, 3, 7), Vector3(3, 4, 3), rocha.lightened(0.08))
	v.elipsoide(Vector3(8, 2, 4), Vector3(3.5, 3, 3), rocha.darkened(0.08))
	if not vazia:
		v.veias(Color("#ffcf3a"), 0.7, 21, 0.05, 0.2)
		v.cristal(Vector3(6, 4, 8), Vector3(0.2, 1, 0.5), 4.0, 1.2, Color("#ffd75a"), 1.6)
		v.cristal(Vector3(3, 3, 5), Vector3(-0.6, 1, 0.1), 3.0, 0.9, Color("#ffd75a"), 1.6)
	# entrada escorada
	v.esvaziar(Vector3i(5, 0, 11), Vector3i(7, 3, 13))
	v.caixa(Vector3i(4, 0, 11), Vector3i(4, 4, 11), Color("#5a3e26"))
	v.caixa(Vector3i(8, 0, 11), Vector3i(8, 4, 11), Color("#5a3e26"))
	v.caixa(Vector3i(4, 4, 11), Vector3i(8, 4, 11), Color("#5a3e26"))
	v.caixa(Vector3i(5, 0, 10), Vector3i(7, 3, 10), Color("#1a1612"))
	return v


## Mina infinita: a mina comum tomada por cristais grandes de ouro claro e
## um anel de pedras brilhantes em volta.
static func _mina_infinita() -> VoxelBuilder:
	var v := _mina()
	var claro := Color("#ffe9a0")
	v.veias(Color("#ffe27a"), 0.9, 33, 0.06, 0.22)
	v.cristal(Vector3(8, 4, 7), Vector3(0.5, 1, 0.3), 5.0, 1.4, claro, 1.2)
	v.cristal(Vector3(5, 5, 5), Vector3(-0.2, 1, -0.3), 6.0, 1.6, claro, 1.2)
	v.cristal(Vector3(9, 2, 9), Vector3(0.6, 1, 0.6), 3.5, 1.0, claro, 1.2)
	for k in 8:
		var a := TAU * k / 8.0
		v.por(Vector3i(6 + roundi(cos(a) * 6.6), 0, 6 + roundi(sin(a) * 6.6)), claro, 1.0)
	return v


## Mina de meteoro: rocha escura e queimada, com cristais roxos e veias de ouro.
static func _meteorito() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.25)
	v.variacao = 0.14
	var rocha := Color("#3a3438")
	v.elipsoide(Vector3(6, 0, 6), Vector3(6.4, 4.5, 6.4), Color("#4a3a30"))  # borda da cratera
	v.esvaziar(Vector3i(2, 2, 2), Vector3i(10, 6, 10))
	v.elipsoide(Vector3(6, 2, 6), Vector3(3.6, 3.8, 3.4), rocha)
	v.veias(Color("#ffcf3a"), 1.2, 7, 0.07, 0.25)
	v.cristal(Vector3(6, 4, 6), Vector3(0.2, 1, 0.3), 4.5, 1.2, Color("#c070ff"), 2.2)
	v.cristal(Vector3(4, 3, 7), Vector3(-0.7, 1, 0.2), 3.0, 0.9, Color("#ffd75a"), 1.8)
	v.cristal(Vector3(8, 3, 5), Vector3(0.7, 1, -0.3), 3.0, 0.9, Color("#c070ff"), 2.0)
	return v


## Tenda listrada do mercador viajante, com caixotes.
static func _tenda_mercador() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.2)
	var lona_a := Color("#c8402a")
	var lona_b := Color("#efe0b8")
	for y in 7:
		var r := 4 - y / 2
		for x in range(-r, r + 1):
			for z in range(-3, 4):
				if absi(x) == r or y == 6:
					v.por(Vector3i(x, y, z), lona_a if (x + 10) % 2 == 0 else lona_b)
	v.caixa(Vector3i(0, 7, 0), Vector3i(0, 9, 0), Color("#5a3e26"))
	v.por(Vector3i(0, 10, 0), Color("#ffd23f"), 1.5)
	v.caixa(Vector3i(5, 0, -2), Vector3i(7, 2, 0), Color("#8a6a3a"))
	v.caixa(Vector3i(5, 3, -1), Vector3i(6, 3, 0), Color("#d4a94a"), 0.6)
	v.caixa(Vector3i(-7, 0, 1), Vector3i(-5, 1, 3), Color("#7a5634"))
	return v


static func _arvore(var_i: int) -> VoxelBuilder:
	var v := VoxelBuilder.new(0.25)
	v.variacao = 0.1
	var folhas: Color = [Color("#4f8a3a"), Color("#6a9a3a"), Color("#c87a2a")][var_i]
	var alt := 5 + var_i
	v.caixa(Vector3i(-1, 0, -1), Vector3i(0, alt, 0), Color("#5a3e26"))
	v.esfera(Vector3(0, alt + 2.0, 0), 2.8 + var_i * 0.3, folhas)
	v.esfera(Vector3(1.2, alt + 3.2, 0.6), 1.8, folhas.lightened(0.1))
	v.esfera(Vector3(-1.0, alt + 1.4, -0.8), 1.8, folhas.darkened(0.1))
	return v


static func _arvore_cor(folhas: Color, var_i: int) -> VoxelBuilder:
	var v := VoxelBuilder.new(0.25)
	v.variacao = 0.12
	var alt := 5 + var_i
	v.caixa(Vector3i(-1, 0, -1), Vector3i(0, alt, 0), Color("#4e3624"))
	v.esfera(Vector3(0, alt + 2.0, 0), 2.7 + var_i * 0.3, folhas)
	v.esfera(Vector3(1.3, alt + 3.0, 0.5), 1.8, folhas.lightened(0.12))
	v.esfera(Vector3(-1.1, alt + 1.5, -0.7), 1.9, folhas.darkened(0.12))
	# folhas caídas em volta
	for k in 6:
		var a := k * 1.1 + var_i
		v.por(Vector3i(roundi(cos(a) * 3.0), 0, roundi(sin(a) * 3.0)), folhas.darkened(0.2))
	return v


static func _cacto(var_i: int) -> VoxelBuilder:
	var v := VoxelBuilder.new(0.25)
	v.variacao = 0.1
	var verde := Color("#4a7a3a")
	var alt := 6 + var_i * 2
	v.caixa(Vector3i(-1, 0, -1), Vector3i(0, alt, 0), verde)
	v.caixa(Vector3i(1, 2 + var_i, -1), Vector3i(2, 2 + var_i, 0), verde)
	v.caixa(Vector3i(2, 2 + var_i, -1), Vector3i(2, 5 + var_i, 0), verde.lightened(0.06))
	if var_i == 1:
		v.caixa(Vector3i(-3, 4, -1), Vector3i(-2, 4, 0), verde)
		v.caixa(Vector3i(-3, 4, -1), Vector3i(-3, 7, 0), verde.darkened(0.06))
	v.por(Vector3i(0, alt + 1, 0), Color("#e86a8a"))
	return v


static func _arvore_seca() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.25)
	var tronco := Color("#6a5040")
	v.caixa(Vector3i(0, 0, 0), Vector3i(0, 6, 0), tronco)
	v.linha(Vector3(0, 4, 0), Vector3(3, 7, 1), tronco)
	v.linha(Vector3(0, 5, 0), Vector3(-2, 8, -1), tronco)
	v.linha(Vector3(0, 6, 0), Vector3(1, 9, -2), tronco.lightened(0.08))
	return v


static func _palmeira(var_i: int) -> VoxelBuilder:
	var v := VoxelBuilder.new(0.25)
	v.variacao = 0.1
	var alt := 9 + var_i * 2
	var curva := 1.0 if var_i == 0 else -1.0
	for y in alt:
		var dx := roundi(sin(float(y) / alt * 1.4) * 2.0 * curva)
		v.por(Vector3i(dx, y, 0), Color("#8a6a44") if y % 2 == 0 else Color("#7a5a38"))
	var topo := Vector3(roundi(sin(1.4) * 2.0 * curva), alt, 0)
	var folha := Color("#3a8a34")
	for k in 6:
		var a := k * TAU / 6.0 + var_i * 0.4
		var fim := topo + Vector3(cos(a) * 4.0, -1.5, sin(a) * 4.0)
		v.linha(topo, topo + Vector3(cos(a) * 2.0, 0.5, sin(a) * 2.0), folha.lightened(0.08))
		v.linha(topo + Vector3(cos(a) * 2.0, 0.5, sin(a) * 2.0), fim, folha)
	v.por(Vector3i(topo) + Vector3i(0, -1, 1), Color("#6a4a2a"))
	v.por(Vector3i(topo) + Vector3i(1, -1, 0), Color("#6a4a2a"))
	return v


static func _flores(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(0.12)
	var caule := Color("#4a7a30")
	for k in 4:
		var p := Vector3i([0, 2, -2, 1][k], 0, [0, 1, 1, -2][k])
		v.caixa(p, p + Vector3i(0, 1 + k % 2, 0), caule)
		v.por(p + Vector3i(0, 2 + k % 2, 0), cor)
	return v


static func _capim(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(0.12)
	v.variacao = 0.15
	for k in 6:
		var p := Vector3i([0, 1, -1, 2, -2, 0][k], 0, [0, 1, 0, -1, 1, -2][k])
		v.caixa(p, p + Vector3i(0, 1 + k % 3, 0), cor.lightened(0.05 * (k % 2)))
	return v


static func _pinheiro(var_i: int, neve := false) -> VoxelBuilder:
	var v := VoxelBuilder.new(0.25)
	v.variacao = 0.1
	var folhas := Color("#2f6a3a") if var_i == 0 else Color("#3a7a4a")
	v.caixa(Vector3i(-1, 0, -1), Vector3i(0, 3, 0), Color("#4a3426"))
	var camadas := 4 + var_i
	for k in camadas:
		var r := 3.2 - k * 0.6
		for x in range(-4, 4):
			for z in range(-4, 4):
				if Vector2(x + 0.5, z + 0.5).length() <= r:
					v.caixa(Vector3i(x, 3 + k * 2, z), Vector3i(x, 4 + k * 2, z), folhas.darkened(0.06 * (k % 2)))
	if neve:
		v.geada(Color("#f0f6fa"), -0.45, 3, true)
	return v


static func _rocha(var_i: int) -> VoxelBuilder:
	var v := VoxelBuilder.new(0.25)
	v.variacao = 0.14
	var c := Color("#7a766e")
	v.elipsoide(Vector3(0, 0, 0), Vector3(3.5 + var_i, 3.0 + var_i, 3.2), c)
	v.elipsoide(Vector3(1.5, 1.0, 1.0), Vector3(2.2, 2.6, 2.0), c.lightened(0.06))
	return v


static func _saco_ouro() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.08)
	v.caixa(Vector3i(-2, 0, -2), Vector3i(1, 2, 1), Color("#8a6a3a"))
	v.caixa(Vector3i(-1, 3, -1), Vector3i(0, 3, 0), Color("#5a3e26"))
	v.caixa(Vector3i(-2, 3, -2), Vector3i(1, 3, 1), Color("#ffcf3a"), 1.2, 0.3)
	return v


static func _flecha(haste: Color, ponta: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(0.05)
	v.caixa(Vector3i(0, 0, -6), Vector3i(0, 0, 5), haste)
	v.caixa(Vector3i(0, 0, 6), Vector3i(0, 0, 7), ponta)
	v.por(Vector3i(0, 1, -6), Color("#e8e0d0"))
	v.por(Vector3i(0, -1, -6), Color("#e8e0d0"))
	return v


static func _virote() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.08)
	v.caixa(Vector3i(0, 0, -7), Vector3i(0, 0, 6), Color("#5a3e26"))
	v.caixa(Vector3i(-1, -1, 7), Vector3i(0, 0, 8), Color("#a0a4aa"))
	return v


static func _bola(raio: float, cor: Color, brilho: float, t: float) -> VoxelBuilder:
	var v := VoxelBuilder.new(t)
	v.esfera(Vector3.ZERO, raio, cor, brilho)
	return v


static func _bomba() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.08)
	v.esfera(Vector3.ZERO, 2.0, Color("#2a2a2e"))
	v.por(Vector3i(0, 2, 0), Color("#6a5a3a"))
	v.por(Vector3i(0, 3, 0), Color("#ffb02e"), 3.0)
	return v


## Andaime de construção (1 célula), repetido sobre a pegada do prédio.
static func _andaime() -> VoxelBuilder:
	var v := VoxelBuilder.new(0.25)
	var m := Color("#8a6a42")
	v.caixa(Vector3i(0, 0, 0), Vector3i(0, 3, 0), m)
	v.caixa(Vector3i(0, 3, 0), Vector3i(3, 3, 0), m)
	v.caixa(Vector3i(0, 3, 0), Vector3i(0, 3, 3), m)
	return v
