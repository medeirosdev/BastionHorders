class_name FaccoesVoxel
extends RefCounted
## Modelos das facções Forjados (anões da bigorna) e Feras (tribo das presas).
## Mesmo esqueleto do UnidadesVoxel: olha para +Z, "_e" em +X, voxel de 0,1 m.

const S := 0.1

const BARBA := Color("#b8642e")
const BARBA_CINZA := Color("#c8c0b0")
const BRONZE := Color("#c08a3a")
const ACO := Color("#8a929c")
const PELO := Color("#6a5a4a")
const PELO_CLARO := Color("#a08a6a")
const OSSO := Color("#e6dcc4")
const FOCINHO := Color("#2a2420")

const MODELOS := ["anao_minerador", "anao_machado", "anao_besteiro", "anao_martelo", "anao_runista",
	"canhao_vapor", "anao_batedor", "carneiro_guerra", "dirigivel", "anao_minador", "rei_bigorna",
	"fera_catador", "fera_lobo", "fera_dardos", "fera_urso", "fera_xama", "rino_ariete",
	"fera_corredor", "montador_lobo", "gaviao", "fera_toupeira", "alfa", "lobo",
	"cervo", "javali", "lobo_cinza"]


static func existe(nome: String) -> bool:
	return nome in MODELOS


static func builder(nome: String, cor: Color) -> VoxelBuilder:
	match nome:
		"anao_minerador": return anao_minerador(cor)
		"anao_machado": return anao_machado(cor)
		"anao_besteiro": return anao_besteiro(cor)
		"anao_martelo": return anao_martelo(cor)
		"anao_runista": return anao_runista(cor)
		"canhao_vapor": return canhao_vapor(cor)
		"anao_batedor": return anao_batedor(cor)
		"carneiro_guerra": return carneiro_guerra(cor)
		"dirigivel": return dirigivel(cor)
		"anao_minador": return anao_minador(cor)
		"rei_bigorna": return rei_bigorna(cor)
		"fera_catador": return fera_catador(cor)
		"fera_lobo": return fera_lobo(cor)
		"fera_dardos": return fera_dardos(cor)
		"fera_urso": return fera_urso(cor)
		"fera_xama": return fera_xama(cor)
		"rino_ariete": return rino_ariete(cor)
		"fera_corredor": return fera_corredor(cor)
		"montador_lobo": return montador_lobo(cor)
		"gaviao": return gaviao(cor)
		"fera_toupeira": return fera_toupeira(cor)
		"alfa": return alfa(cor)
		"lobo": return lobo(cor)
		"cervo": return cervo()
		"javali": return javali()
		"lobo_cinza": return lobo_cinza()
	return null


static func configurar(rig: RigVoxel, nome: String) -> void:
	rig.name = nome
	match nome:
		"canhao_vapor":
			rig.estilo_morte = RigVoxel.Morte.EXPLODIR
			rig.velocidade = 0.7
		"carneiro_guerra", "montador_lobo", "rino_ariete", "lobo", "cervo", "javali", "lobo_cinza":
			rig.locomocao = RigVoxel.Locomocao.QUADRUPEDE
			rig.velocidade = 1.15 if nome != "rino_ariete" else 0.85
		"dirigivel", "gaviao":
			rig.locomocao = RigVoxel.Locomocao.FLUTUANTE
			rig.estilo_morte = RigVoxel.Morte.EXPLODIR if nome == "dirigivel" else RigVoxel.Morte.DESMONTAR
		"anao_runista":
			rig.cor_magia = Color("#ff9a4a")
			rig.velocidade = 1.15
		"fera_xama":
			rig.cor_magia = Color("#ffb05a")
		"rei_bigorna":
			rig.velocidade = 1.1
			rig.cor_magia = Color("#ffb05a")
		"alfa":
			rig.velocidade = 1.1
			rig.cor_magia = Color("#ff7a4a")
		"fera_urso":
			rig.velocidade = 0.85
		"fera_corredor", "fera_lobo":
			rig.velocidade = 1.3
		_:
			if nome.begins_with("anao"):
				rig.velocidade = 1.2  # perninhas curtas: passos mais rápidos


# =============================================================================
# FORJADOS
# =============================================================================

## Anão: pernas 0-2, tronco 3-8, cabeça 9-12, barba cobrindo o peito.
static func _anao(v: VoxelBuilder, cor: Color, roupa: Color, barba := BARBA, calca := CriaturasVoxel.CALCA) -> void:
	v.parte("perna_e", Vector3(1.5, 3, 0), "", 0.0)
	v.caixa(Vector3i(0, 0, -1), Vector3i(2, 1, 1), CriaturasVoxel.BOTA)
	v.caixa(Vector3i(0, 2, -1), Vector3i(2, 2, 0), calca)
	v.parte("perna_d", Vector3(-1.5, 3, 0), "", PI)
	v.caixa(Vector3i(-3, 0, -1), Vector3i(-1, 1, 1), CriaturasVoxel.BOTA)
	v.caixa(Vector3i(-3, 2, -1), Vector3i(-1, 2, 0), calca)

	v.parte("tronco", Vector3(0, 3, 0))
	v.caixa(Vector3i(-4, 3, -2), Vector3i(3, 8, 2), roupa)
	v.caixa(Vector3i(-2, 3, 3), Vector3i(1, 5, 3), cor)
	v.caixa(Vector3i(-2, 4, -3), Vector3i(1, 8, -3), cor.darkened(0.2))
	v.caixa(Vector3i(-4, 4, -2), Vector3i(3, 4, 3), CriaturasVoxel.COURO_ESC)  # cinto
	v.caixa(Vector3i(-1, 4, 4), Vector3i(0, 4, 4), BRONZE, 0.0, 0.4)

	v.parte("braco_e", Vector3(4.5, 7.5, 0), "tronco")
	v.caixa(Vector3i(4, 4, -1), Vector3i(5, 8, 0), roupa)
	v.caixa(Vector3i(4, 3, -1), Vector3i(5, 3, 0), CriaturasVoxel.PELE)
	v.parte("braco_d", Vector3(-4.5, 7.5, 0), "tronco")
	v.caixa(Vector3i(-6, 4, -1), Vector3i(-5, 8, 0), roupa)
	v.caixa(Vector3i(-6, 3, -1), Vector3i(-5, 3, 0), CriaturasVoxel.PELE)

	v.parte("cabeca", Vector3(0, 9, 0), "tronco")
	v.caixa(Vector3i(-3, 9, -2), Vector3i(2, 12, 2), CriaturasVoxel.PELE)
	v.por(Vector3i(-2, 11, 3), CriaturasVoxel.OLHO)
	v.por(Vector3i(1, 11, 3), CriaturasVoxel.OLHO)
	v.caixa(Vector3i(-1, 10, 3), Vector3i(0, 10, 4), CriaturasVoxel.PELE.darkened(0.1))  # narigão
	v.caixa(Vector3i(-3, 6, 3), Vector3i(2, 9, 3), barba)
	v.caixa(Vector3i(-2, 5, 3), Vector3i(1, 5, 3), barba.darkened(0.1))
	v.caixa(Vector3i(-1, 4, 3), Vector3i(0, 4, 3), barba.darkened(0.2))
	# barba trançada (mechas claras e escuras), bigode, sobrancelhas grossas
	for x in range(-3, 3):
		for y in range(5, 9):
			if (x + y) % 2 == 0:
				v.pintar(Vector3i(x, y, 3), barba.darkened(0.12))
	v.pintar(Vector3i(-1, 6, 3), BRONZE)  # argolas da trança
	v.pintar(Vector3i(0, 6, 3), BRONZE)
	v.caixa(Vector3i(-2, 9, 4), Vector3i(1, 9, 4), barba.lightened(0.1))
	v.pintar(Vector3i(-2, 12, 2), barba.darkened(0.25))
	v.pintar(Vector3i(-3, 12, 2), barba.darkened(0.25))
	v.pintar(Vector3i(1, 12, 2), barba.darkened(0.25))
	v.pintar(Vector3i(2, 12, 2), barba.darkened(0.25))
	v.caixa(Vector3i(-3, 12, -2), Vector3i(2, 12, -2), barba)  # cabelo da nuca
	# tronco: gola, rebites no cinto, punhos e botas reforçadas
	v.parte("tronco")
	v.caixa(Vector3i(-2, 8, -1), Vector3i(1, 8, 1), roupa.lightened(0.15))
	for x in [-4, -2, 1, 3]:
		v.pintar(Vector3i(x, 4, 2), BRONZE.darkened(0.1))
	for nome: String in ["braco_e", "braco_d"]:
		v.parte(nome)
		var x0 := 4 if nome == "braco_e" else -6
		v.caixa(Vector3i(x0, 4, -1), Vector3i(x0 + 1, 4, 0), CriaturasVoxel.COURO_ESC)
		v.caixa(Vector3i(x0, 8, -1), Vector3i(x0 + 1, 8, 0), roupa.lightened(0.12))
	for nome: String in ["perna_e", "perna_d"]:
		v.parte(nome)
		var x1 := 0 if nome == "perna_e" else -3
		v.caixa(Vector3i(x1, 0, -1), Vector3i(x1 + 2, 0, 1), CriaturasVoxel.BOTA.darkened(0.35))
		v.caixa(Vector3i(x1, 1, 1), Vector3i(x1 + 2, 1, 1), ACO)  # biqueira de ferro


static func _elmo_anao(v: VoxelBuilder, metal := ACO, chifres := false) -> void:
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 12, -2), Vector3i(2, 13, 2), metal)
	v.caixa(Vector3i(-4, 11, -2), Vector3i(-4, 12, 2), metal)
	v.caixa(Vector3i(3, 11, -2), Vector3i(3, 12, 2), metal)
	v.caixa(Vector3i(-1, 14, -1), Vector3i(0, 14, 0), metal.lightened(0.1))
	if chifres:
		v.caixa(Vector3i(-6, 13, 0), Vector3i(-5, 13, 0), OSSO)
		v.caixa(Vector3i(-6, 14, 0), Vector3i(-6, 15, 0), OSSO)
		v.caixa(Vector3i(4, 13, 0), Vector3i(5, 13, 0), OSSO)
		v.caixa(Vector3i(5, 14, 0), Vector3i(5, 15, 0), OSSO)


static func anao_minerador(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_anao(v, cor, Color("#6a5a48"))
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 12, -2), Vector3i(2, 13, 2), Color("#c8a040"))  # capacete de mineiro
	v.por(Vector3i(-1, 12, 3), Color("#fff0a0"), 3.0)  # lampião
	v.parte("tronco")
	v.caixa(Vector3i(-3, 4, -6), Vector3i(2, 8, -3), Color("#8a6a42"))  # saco nas costas
	v.caixa(Vector3i(-2, 8, -5), Vector3i(1, 8, -4), Color("#d4a94a"), 0.6, 0.3)
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 3, -1), Vector3i(-6, 3, 6), CriaturasVoxel.MADEIRA)  # picareta
	v.caixa(Vector3i(-6, 0, 6), Vector3i(-6, 5, 6), CriaturasVoxel.METAL, 0.0, 0.3)
	return v


static func anao_machado(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_anao(v, cor, Color("#5a524c"))
	_elmo_anao(v, ACO, true)
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 3, 0), Vector3i(-6, 3, 7), CriaturasVoxel.MADEIRA)
	v.caixa(Vector3i(-6, 1, 6), Vector3i(-6, 5, 8), ACO.lightened(0.2), 0.0, 0.35)  # lâmina
	v.parte("braco_e")
	for x in range(6, 8):  # escudo redondo
		v.caixa(Vector3i(x, 2, -2), Vector3i(x, 7, 3), CriaturasVoxel.MADEIRA if x == 6 else cor)
	v.caixa(Vector3i(8, 4, 0), Vector3i(8, 5, 1), BRONZE, 0.0, 0.4)
	return v


static func anao_besteiro(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_anao(v, cor, Color("#4a5a3a"), BARBA.darkened(0.3))
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 12, -2), Vector3i(2, 13, 2), CriaturasVoxel.COURO)  # boné de couro
	v.caixa(Vector3i(-3, 12, 3), Vector3i(2, 12, 4), CriaturasVoxel.COURO)
	v.parte("braco_e")
	v.caixa(Vector3i(5, 3, 0), Vector3i(5, 3, 7), CriaturasVoxel.MADEIRA)  # besta
	v.caixa(Vector3i(2, 3, 6), Vector3i(8, 3, 6), ACO, 0.0, 0.35)
	v.linha(Vector3(2.5, 3.5, 6.5), Vector3(5.5, 3.5, 2.5), Color("#e8e0d0"))
	v.linha(Vector3(8.5, 3.5, 6.5), Vector3(5.5, 3.5, 2.5), Color("#e8e0d0"))
	v.parte("tronco")
	v.caixa(Vector3i(1, 5, -5), Vector3i(2, 8, -4), CriaturasVoxel.COURO)  # aljava de virotes
	return v


static func anao_martelo(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var placa := Color("#7a828c")
	_anao(v, cor, placa, BARBA_CINZA, CriaturasVoxel.METAL_ESC)
	v.parte("tronco")
	v.caixa(Vector3i(-5, 7, -2), Vector3i(4, 8, 2), placa.lightened(0.15), 0.0, 0.3)  # ombreiras
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 9, -2), Vector3i(2, 13, -2), placa)
	v.caixa(Vector3i(-3, 12, -2), Vector3i(2, 13, 2), placa)
	v.caixa(Vector3i(-3, 11, 3), Vector3i(2, 11, 3), placa.darkened(0.2))  # viseira
	v.caixa(Vector3i(-1, 14, -1), Vector3i(0, 15, 1), cor)
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 3, -2), Vector3i(-6, 3, 8), CriaturasVoxel.MADEIRA)  # martelão
	v.caixa(Vector3i(-8, 1, 8), Vector3i(-4, 5, 11), Color("#4a4d52"), 0.0, 0.4)
	v.caixa(Vector3i(-8, 3, 9), Vector3i(-4, 3, 10), BRONZE, 0.0, 0.4)
	return v


static func anao_runista(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var manto := Color("#6a3a2a")
	_anao(v, cor, manto, BARBA_CINZA)
	v.parte("tronco")
	v.caixa(Vector3i(-4, 2, -2), Vector3i(3, 3, 2), manto)  # saia do manto
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 12, -3), Vector3i(2, 13, 2), manto)  # capuz
	v.caixa(Vector3i(-3, 9, -3), Vector3i(2, 12, -3), manto)
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 0, 1), Vector3i(-6, 12, 1), CriaturasVoxel.MADEIRA)  # cajado
	v.caixa(Vector3i(-7, 12, 0), Vector3i(-5, 14, 2), Color("#4a4d52"), 0.0, 0.3)
	v.caixa(Vector3i(-7, 13, 3), Vector3i(-5, 13, 3), Color("#ff9a4a"), 3.0)  # runa
	v.por(Vector3i(-6, 14, 1), Color("#ffd27a"), 3.0)
	return v


static func canhao_vapor(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var ferro := Color("#3a3d42")
	v.parte("corpo")
	v.caixa(Vector3i(-5, 2, -7), Vector3i(4, 3, 6), CriaturasVoxel.MADEIRA)
	for z in [-6, 5]:
		for x in [-7, 5]:
			v.caixa(Vector3i(x, 0, z - 1), Vector3i(x + 1, 3, z + 2), Color("#2e2620"))
			v.caixa(Vector3i(x, 1, z), Vector3i(x + 1, 2, z + 1), BRONZE, 0.0, 0.4)
	# caldeira atrás, com chaminé fumegante
	for y in range(4, 10):
		for x in range(-3, 3):
			for z in range(-7, -2):
				if Vector2(x + 0.5, z + 4.5).length() <= 2.6:
					v.por(Vector3i(x, y, z), BRONZE if y % 3 == 0 else Color("#6a5a4a"), 0.0, 0.35)
	v.caixa(Vector3i(-1, 10, -5), Vector3i(0, 13, -4), ferro, 0.0, 0.3)
	v.por(Vector3i(-1, 14, -5), Color("#ff9a4a"), 2.5)
	v.caixa(Vector3i(-5, 4, 5), Vector3i(-5, 9, 5), CriaturasVoxel.MADEIRA)  # bandeira
	v.caixa(Vector3i(-5, 7, 2), Vector3i(-5, 9, 4), cor)
	# cano (sobe e recua no disparo)
	v.parte("braco_d", Vector3(0, 6, -1), "corpo")
	v.caixa(Vector3i(-2, 5, -2), Vector3i(1, 7, 9), ferro, 0.0, 0.4)
	v.caixa(Vector3i(-2, 4, 9), Vector3i(1, 8, 10), BRONZE, 0.0, 0.45)
	v.esvaziar(Vector3i(-1, 5, 10), Vector3i(0, 7, 10))
	return v


static func anao_batedor(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_anao(v, cor, Color("#6a5a3e"), BARBA.lightened(0.1), Color("#4a4035"))
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 12, -2), Vector3i(2, 12, 2), CriaturasVoxel.COURO)
	v.caixa(Vector3i(-3, 11, 3), Vector3i(-2, 11, 3), Color("#8fd8ff"), 1.0, 0.3)  # óculos
	v.caixa(Vector3i(1, 11, 3), Vector3i(2, 11, 3), Color("#8fd8ff"), 1.0, 0.3)
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 3, 1), Vector3i(-6, 3, 4), Color("#c8ccd2"), 0.0, 0.3)
	return v


static func _quatro_patas(v: VoxelBuilder, altura: int, x: int, zs: Array, cor: Color, casco: Color, grossura := 1) -> void:
	for i in zs.size():
		for lado in [1, -1]:
			var idx: int = i * 2 + (0 if lado == 1 else 1)
			var fase := 0.0 if (i + (0 if lado == 1 else 1)) % 2 == 0 else PI
			var z: int = zs[i]
			var xx: int = x if lado == 1 else -x - grossura
			v.parte("pata_%d" % idx, Vector3(xx + 0.5, altura, z + 0.5), "corpo", fase)
			v.caixa(Vector3i(xx, 1, z), Vector3i(xx + grossura, altura, z + grossura), cor)
			v.caixa(Vector3i(xx, 0, z), Vector3i(xx + grossura, 0, z + grossura), casco)


## Montador (do quadril para cima) preso ao "corpo" da montaria.
static func _montador(v: VoxelBuilder, base_y: int, cor: Color, roupa: Color, pele: Color) -> void:
	v.parte("tronco", Vector3(0, base_y, 0), "corpo")
	v.caixa(Vector3i(-3, base_y, -2), Vector3i(2, base_y + 4, 1), roupa)
	v.caixa(Vector3i(-2, base_y, 2), Vector3i(1, base_y + 3, 2), cor)
	v.caixa(Vector3i(-4, base_y - 2, -1), Vector3i(-4, base_y, 1), roupa)
	v.caixa(Vector3i(3, base_y - 2, -1), Vector3i(3, base_y, 1), roupa)
	v.parte("braco_e", Vector3(3.5, base_y + 3.5, -0.5), "tronco")
	v.caixa(Vector3i(3, base_y + 1, -1), Vector3i(4, base_y + 4, 0), roupa)
	v.parte("braco_d", Vector3(-3.5, base_y + 3.5, -0.5), "tronco")
	v.caixa(Vector3i(-5, base_y + 1, -1), Vector3i(-4, base_y + 4, 0), roupa)
	v.caixa(Vector3i(-5, base_y, -1), Vector3i(-4, base_y, 0), pele)
	v.parte("cabeca", Vector3(0, base_y + 5, 0), "tronco")
	v.caixa(Vector3i(-2, base_y + 5, -2), Vector3i(1, base_y + 8, 1), pele)
	v.por(Vector3i(-1, base_y + 7, 2), CriaturasVoxel.OLHO)
	v.por(Vector3i(0, base_y + 7, 2), CriaturasVoxel.OLHO)


static func carneiro_guerra(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var la := Color("#d8d0bd")
	var chifre := Color("#a08a6a")
	v.parte("corpo", Vector3(0, 7, 0))
	v.caixa(Vector3i(-3, 5, -6), Vector3i(2, 9, 5), la)
	v.caixa(Vector3i(-4, 6, -5), Vector3i(3, 8, 4), la.darkened(0.06))
	v.caixa(Vector3i(-3, 9, -3), Vector3i(2, 9, 2), cor)  # sela
	v.caixa(Vector3i(-4, 7, -2), Vector3i(-4, 8, 1), cor.darkened(0.25))
	v.caixa(Vector3i(3, 7, -2), Vector3i(3, 8, 1), cor.darkened(0.25))
	v.parte("cabeca_bicho", Vector3(0, 8, 5), "corpo")
	v.caixa(Vector3i(-2, 7, 6), Vector3i(1, 10, 9), Color("#5a4a3e"))
	v.por(Vector3i(-2, 9, 9), CriaturasVoxel.OLHO)
	v.por(Vector3i(1, 9, 9), CriaturasVoxel.OLHO)
	for lado in [-1, 1]:  # chifres enrolados
		var x0: int = 2 if lado == 1 else -3
		v.caixa(Vector3i(x0, 10, 6), Vector3i(x0 + lado, 11, 7), chifre)
		v.caixa(Vector3i(x0 + lado * 2, 8, 6), Vector3i(x0 + lado * 2, 11, 8), chifre)
		v.caixa(Vector3i(x0 + lado, 7, 8), Vector3i(x0 + lado, 8, 9), chifre)
	_quatro_patas(v, 5, 1, [-5, 3], Color("#5a4a3e"), CriaturasVoxel.BOTA)
	_montador(v, 10, cor, Color("#7a828c"), CriaturasVoxel.PELE)
	v.parte("cabeca")
	v.caixa(Vector3i(-2, 13, 2), Vector3i(1, 15, 2), BARBA)
	v.caixa(Vector3i(-2, 18, -2), Vector3i(1, 19, 1), ACO)
	v.parte("braco_d")
	v.caixa(Vector3i(-5, 10, -1), Vector3i(-5, 10, 6), CriaturasVoxel.MADEIRA)  # machadinha
	v.caixa(Vector3i(-5, 8, 5), Vector3i(-5, 12, 7), ACO.lightened(0.2), 0.0, 0.35)
	return v


static func dirigivel(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	v.parte("corpo", Vector3(0, 3, 0))
	v.caixa(Vector3i(-2, 0, -4), Vector3i(1, 3, 4), CriaturasVoxel.MADEIRA)  # gôndola
	v.esvaziar(Vector3i(-1, 2, -3), Vector3i(0, 3, 3))
	v.caixa(Vector3i(-1, 2, -1), Vector3i(0, 4, 0), CriaturasVoxel.PELE)  # piloto
	v.caixa(Vector3i(-1, 5, -1), Vector3i(0, 5, 0), ACO)
	v.caixa(Vector3i(-1, 1, -6), Vector3i(0, 3, -5), Color("#3a3d42"), 0.0, 0.3)  # motor
	v.caixa(Vector3i(-3, 2, -7), Vector3i(2, 2, -7), Color("#c8ccd2"), 0.0, 0.3)  # hélice
	for c in [Vector3i(-2, 3, -4), Vector3i(1, 3, -4), Vector3i(-2, 3, 4), Vector3i(1, 3, 4)]:
		v.linha(Vector3(c), Vector3(c.x * 1.5, 9, c.z * 1.2), Color("#5a4a3a"))
	v.parte("envelope", Vector3(0, 13, 0), "corpo")
	for y in range(9, 18):
		for z in range(-10, 11):
			for x in range(-5, 5):
				var d := Vector3((x + 0.5) / 4.6, (y - 13.0) / 4.4, z / 10.0).length()
				if d <= 1.0 and d > 0.78:
					v.por(Vector3i(x, y, z), cor if (z + 10) / 4 % 2 == 0 else Color("#8a7a6a"))
	v.caixa(Vector3i(-1, 17, -11), Vector3i(0, 20, -9), cor.darkened(0.3))  # leme
	v.caixa(Vector3i(-4, 13, -11), Vector3i(3, 13, -9), cor.darkened(0.3))
	return v


static func anao_minador(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_anao(v, cor, Color("#6a5040"), BARBA.darkened(0.15), Color("#4a3a30"))
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 12, -2), Vector3i(2, 13, 2), Color("#c8a040"))
	v.por(Vector3i(-1, 12, 3), Color("#fff0a0"), 3.0)
	v.parte("tronco")
	v.caixa(Vector3i(-3, 4, -5), Vector3i(2, 7, -3), Color("#3a3d42"), 0.0, 0.3)  # tanque
	v.parte("braco_d")
	for k in 6:  # broca em cone
		var r := 2 - k / 3
		v.caixa(Vector3i(-6 - r, 3 - r, 1 + k), Vector3i(-6 + r, 3 + r, 1 + k), Color("#8a929c") if k % 2 == 0 else Color("#5a5e66"), 0.0, 0.4)
	return v


static func rei_bigorna(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var ouro := CriaturasVoxel.OURO
	_anao(v, cor, Color("#9a8a6a"), BARBA_CINZA, CriaturasVoxel.METAL_ESC)
	v.parte("tronco")
	v.caixa(Vector3i(-5, 7, -2), Vector3i(4, 8, 2), ouro, 0.3, 0.35)
	v.caixa(Vector3i(-4, 0, -4), Vector3i(3, 8, -3), cor)  # capa
	v.caixa(Vector3i(-4, 0, -4), Vector3i(3, 0, -4), cor.darkened(0.3))
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 12, -2), Vector3i(2, 13, 2), ouro, 0.4, 0.35)  # coroa-elmo
	for x in [-3, -1, 1]:
		v.caixa(Vector3i(x, 14, 2), Vector3i(x + 1, 15, 2), ouro, 0.5, 0.35)
		v.caixa(Vector3i(x, 14, -2), Vector3i(x + 1, 15, -2), ouro, 0.5, 0.35)
	v.por(Vector3i(-1, 14, 3), Color("#ff6a3a"), 1.5)
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 3, -2), Vector3i(-6, 3, 9), CriaturasVoxel.MADEIRA)  # martelo-bigorna
	v.caixa(Vector3i(-9, 0, 9), Vector3i(-3, 6, 13), Color("#4a4d52"), 0.0, 0.45)
	v.caixa(Vector3i(-9, 3, 9), Vector3i(-3, 3, 13), ouro, 0.4, 0.4)
	v.caixa(Vector3i(-7, 6, 11), Vector3i(-5, 6, 11), Color("#ff9a4a"), 2.0)
	v.parte("braco_e")
	v.caixa(Vector3i(6, 1, -2), Vector3i(7, 8, 3), ouro.darkened(0.2), 0.0, 0.4)
	v.caixa(Vector3i(8, 3, 0), Vector3i(8, 6, 1), cor)
	return v


# =============================================================================
# FERAS
# =============================================================================

## Homem-fera: corpo humano peludo, focinho, orelhas e rabo.
static func _fera(v: VoxelBuilder, cor: Color, pelo := PELO, roupa := Color("#5a3a22"), orelha_alta := true) -> void:
	var claro := pelo.lightened(0.25)
	v.parte("perna_e", Vector3(1.5, 4, 0), "", 0.0)
	v.caixa(Vector3i(0, 0, -1), Vector3i(2, 1, 2), pelo.darkened(0.2))
	v.caixa(Vector3i(0, 2, -1), Vector3i(2, 3, 0), pelo)
	v.parte("perna_d", Vector3(-1.5, 4, 0), "", PI)
	v.caixa(Vector3i(-3, 0, -1), Vector3i(-1, 1, 2), pelo.darkened(0.2))
	v.caixa(Vector3i(-3, 2, -1), Vector3i(-1, 3, 0), pelo)

	v.parte("tronco", Vector3(0, 4, 0))
	v.caixa(Vector3i(-4, 4, -2), Vector3i(3, 10, 1), pelo)
	v.caixa(Vector3i(-3, 6, 2), Vector3i(2, 9, 2), claro)  # peito
	v.caixa(Vector3i(-4, 4, -2), Vector3i(3, 5, 2), roupa)  # tanga
	v.caixa(Vector3i(-2, 3, 2), Vector3i(1, 4, 2), cor)
	v.caixa(Vector3i(-4, 9, -2), Vector3i(-1, 10, 2), cor)  # faixa no ombro
	v.caixa(Vector3i(-1, 5, -3), Vector3i(0, 6, -6), pelo.darkened(0.1))  # rabo
	v.por(Vector3i(-1, 4, -6), claro)

	v.parte("braco_e", Vector3(4.5, 9.5, -0.5), "tronco")
	v.caixa(Vector3i(4, 5, -1), Vector3i(5, 10, 0), pelo)
	v.caixa(Vector3i(4, 4, -1), Vector3i(5, 4, 1), pelo.darkened(0.3))
	v.parte("braco_d", Vector3(-4.5, 9.5, -0.5), "tronco")
	v.caixa(Vector3i(-6, 5, -1), Vector3i(-5, 10, 0), pelo)
	v.caixa(Vector3i(-6, 4, -1), Vector3i(-5, 4, 1), pelo.darkened(0.3))

	v.parte("cabeca", Vector3(0, 11, 0), "tronco")
	v.caixa(Vector3i(-3, 11, -2), Vector3i(2, 15, 2), pelo)
	v.caixa(Vector3i(-2, 11, 3), Vector3i(1, 13, 5), claro)  # focinho
	v.caixa(Vector3i(-1, 13, 5), Vector3i(0, 13, 5), FOCINHO)
	v.por(Vector3i(-2, 11, 5), OSSO)
	v.por(Vector3i(1, 11, 5), OSSO)
	v.por(Vector3i(-2, 14, 3), Color("#ffcf4a"), 0.8)
	v.por(Vector3i(1, 14, 3), Color("#ffcf4a"), 0.8)
	# pelagem: listras no dorso, testa mais escura, juba de pelo claro
	v.pintar(Vector3i(-2, 15, 2), pelo.darkened(0.3))
	v.pintar(Vector3i(1, 15, 2), pelo.darkened(0.3))
	v.caixa(Vector3i(-3, 15, -2), Vector3i(2, 15, 0), pelo.darkened(0.15))
	v.pintar(Vector3i(-1, 12, 5), claro.darkened(0.2))  # boca
	v.pintar(Vector3i(0, 12, 5), claro.darkened(0.2))
	v.parte("tronco")
	for y in range(6, 11, 2):
		v.caixa(Vector3i(-3, y, -2), Vector3i(2, y, -2), pelo.darkened(0.22))
	for x in range(-4, 4, 2):
		v.pintar(Vector3i(x, 4, 2), OSSO)  # contas de osso na tanga

	if orelha_alta:
		v.caixa(Vector3i(-3, 16, -1), Vector3i(-2, 17, 0), pelo.darkened(0.15))
		v.caixa(Vector3i(1, 16, -1), Vector3i(2, 17, 0), pelo.darkened(0.15))
	else:
		v.caixa(Vector3i(-4, 15, -1), Vector3i(-3, 15, 0), pelo.darkened(0.15))
		v.caixa(Vector3i(2, 15, -1), Vector3i(3, 15, 0), pelo.darkened(0.15))


static func fera_catador(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_fera(v, cor, Color("#8a6a4a"))
	v.parte("tronco")
	v.caixa(Vector3i(-3, 5, -6), Vector3i(2, 10, -3), Color("#b8945a"))  # cesto de vime
	v.esvaziar(Vector3i(-2, 8, -5), Vector3i(1, 10, -4))
	v.caixa(Vector3i(-2, 9, -5), Vector3i(1, 9, -4), Color("#d4a94a"), 0.5, 0.3)
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 4, -1), Vector3i(-6, 4, 5), OSSO)  # pá de osso
	v.caixa(Vector3i(-7, 3, 5), Vector3i(-5, 5, 6), OSSO.darkened(0.1))
	return v


static func fera_lobo(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_fera(v, cor, Color("#6a6a70"))
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 4, 0), Vector3i(-6, 4, 7), CriaturasVoxel.MADEIRA)  # porrete cravejado
	v.caixa(Vector3i(-7, 3, 6), Vector3i(-5, 5, 9), CriaturasVoxel.MADEIRA.lightened(0.1))
	v.por(Vector3i(-8, 4, 8), OSSO)
	v.por(Vector3i(-4, 4, 7), OSSO)
	v.parte("braco_e")
	for z in [1, 2]:  # garras
		v.por(Vector3i(5, 3, z), OSSO)
	return v


static func fera_dardos(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_fera(v, cor, Color("#9a7a4a"), Color("#4a3a22"), false)
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 16, -2), Vector3i(2, 16, 2), cor)  # tiara de penas
	v.por(Vector3i(-1, 17, -2), Color("#e8e0d0"))
	v.por(Vector3i(0, 18, -2), cor.lightened(0.3))
	v.parte("tronco")
	for x in [-1, 0, 1]:  # dardos nas costas
		v.caixa(Vector3i(x, 6, -3), Vector3i(x, 14, -3), CriaturasVoxel.MADEIRA)
		v.por(Vector3i(x, 15, -3), OSSO)
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 4, -3), Vector3i(-6, 4, 6), CriaturasVoxel.MADEIRA)
	v.caixa(Vector3i(-6, 4, 7), Vector3i(-6, 4, 8), OSSO)
	return v


static func fera_urso(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var marrom := Color("#5a3e2a")
	_fera(v, cor, marrom, Color("#3a2a1a"), false)
	v.parte("tronco")
	v.caixa(Vector3i(-5, 6, -3), Vector3i(4, 11, 2), marrom)  # corpanzil
	v.caixa(Vector3i(-3, 6, 3), Vector3i(2, 9, 3), marrom.lightened(0.2))
	v.caixa(Vector3i(-5, 10, -3), Vector3i(4, 11, 2), cor.darkened(0.1))  # pele de guerra
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 16, -1), Vector3i(-3, 16, 0), marrom.darkened(0.2))
	v.caixa(Vector3i(2, 16, -1), Vector3i(2, 16, 0), marrom.darkened(0.2))
	v.parte("braco_d")
	v.caixa(Vector3i(-7, 4, -1), Vector3i(-5, 10, 1), marrom)
	for z in [1, 2, 3]:
		v.por(Vector3i(-7 + z % 2, 3, z), OSSO)
	v.parte("braco_e")
	v.caixa(Vector3i(4, 4, -1), Vector3i(6, 10, 1), marrom)
	for z in [1, 2, 3]:
		v.por(Vector3i(5 + z % 2, 3, z), OSSO)
	return v


static func fera_xama(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_fera(v, cor, Color("#7a6a5a"), Color("#3a2e22"))
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 12, 3), Vector3i(2, 15, 3), OSSO)  # máscara de caveira
	v.por(Vector3i(-2, 14, 4), Color("#ffb05a"), 2.0)
	v.por(Vector3i(1, 14, 4), Color("#ffb05a"), 2.0)
	v.caixa(Vector3i(-5, 15, 0), Vector3i(-4, 17, 0), OSSO)
	v.caixa(Vector3i(3, 15, 0), Vector3i(4, 17, 0), OSSO)
	v.parte("tronco")
	for x in [-3, -1, 1]:  # colar de dentes
		v.por(Vector3i(x, 8, 3), OSSO)
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 0, 1), Vector3i(-6, 13, 1), CriaturasVoxel.MADEIRA)
	v.esfera(Vector3(-6, 14.5, 1), 1.3, OSSO)
	v.por(Vector3i(-6, 14, 2), Color("#ffb05a"), 3.0)
	return v


static func rino_ariete(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var pele := Color("#7a7670")
	v.parte("corpo", Vector3(0, 8, 0))
	v.caixa(Vector3i(-5, 6, -8), Vector3i(4, 12, 6), pele)
	v.caixa(Vector3i(-6, 8, -6), Vector3i(5, 11, 4), pele.darkened(0.05))
	v.caixa(Vector3i(-5, 12, -5), Vector3i(4, 13, 3), cor)  # manta de guerra
	v.caixa(Vector3i(-6, 9, -5), Vector3i(-6, 12, 3), cor.darkened(0.25))
	v.caixa(Vector3i(5, 9, -5), Vector3i(5, 12, 3), cor.darkened(0.25))
	v.caixa(Vector3i(-1, 13, -2), Vector3i(0, 17, -2), CriaturasVoxel.MADEIRA)  # estandarte de osso
	v.caixa(Vector3i(-1, 18, -2), Vector3i(0, 18, -2), OSSO)
	v.caixa(Vector3i(-1, 9, -10), Vector3i(0, 10, -9), pele.darkened(0.2))
	v.parte("cabeca_bicho", Vector3(0, 10, 6), "corpo")
	v.caixa(Vector3i(-3, 7, 7), Vector3i(2, 11, 11), pele)
	v.caixa(Vector3i(-4, 7, 11), Vector3i(3, 11, 12), Color("#5a5e66"), 0.0, 0.35)  # placa de aríete
	v.caixa(Vector3i(-1, 11, 12), Vector3i(0, 15, 13), OSSO)  # chifre
	v.caixa(Vector3i(-1, 15, 12), Vector3i(0, 16, 12), OSSO)
	v.por(Vector3i(-3, 10, 10), CriaturasVoxel.OLHO)
	v.por(Vector3i(2, 10, 10), CriaturasVoxel.OLHO)
	_quatro_patas(v, 6, 2, [-6, 3], pele.darkened(0.15), Color("#3a3634"), 2)
	return v


static func fera_corredor(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_fera(v, cor, Color("#c08a4a"))
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 16, -1), Vector3i(-2, 19, 0), Color("#c08a4a"))  # orelhas compridas
	v.caixa(Vector3i(1, 16, -1), Vector3i(2, 19, 0), Color("#c08a4a"))
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 4, 1), Vector3i(-6, 4, 4), OSSO)
	return v


static func lobo(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_lobo_corpo(v, cor, Color("#5a5a62"), 0)
	return v


static func _lobo_corpo(v: VoxelBuilder, cor: Color, pelo: Color, extra: int) -> void:
	var claro := pelo.lightened(0.25)
	v.parte("corpo", Vector3(0, 6 + extra, 0))
	v.caixa(Vector3i(-2 - extra, 5, -6 - extra), Vector3i(1 + extra, 8 + extra, 5 + extra), pelo)
	v.caixa(Vector3i(-2, 5, 3), Vector3i(1, 6, 5 + extra), claro)
	v.caixa(Vector3i(-1, 8 + extra, -3), Vector3i(0, 8 + extra, 3), cor)  # coleira/faixa
	v.caixa(Vector3i(-1, 7, -7 - extra), Vector3i(0, 8, -9 - extra), pelo.darkened(0.1))  # rabo
	v.por(Vector3i(-1, 6, -9 - extra), claro)
	v.parte("cabeca_bicho", Vector3(0, 8 + extra, 5 + extra), "corpo")
	var z0 := 6 + extra
	v.caixa(Vector3i(-2, 7 + extra, z0), Vector3i(1, 10 + extra, z0 + 3), pelo)
	v.caixa(Vector3i(-1, 7 + extra, z0 + 4), Vector3i(0, 8 + extra, z0 + 6), claro)
	v.por(Vector3i(-1, 8 + extra, z0 + 6), FOCINHO)
	v.por(Vector3i(-2, 9 + extra, z0 + 3), Color("#ffcf4a"), 1.2)
	v.por(Vector3i(1, 9 + extra, z0 + 3), Color("#ffcf4a"), 1.2)
	v.caixa(Vector3i(-2, 11 + extra, z0 + 1), Vector3i(-2, 12 + extra, z0 + 1), pelo.darkened(0.2))
	v.caixa(Vector3i(1, 11 + extra, z0 + 1), Vector3i(1, 12 + extra, z0 + 1), pelo.darkened(0.2))
	_quatro_patas(v, 5 + extra, 1 + extra / 2, [-5 - extra, 3 + extra], pelo.darkened(0.15), FOCINHO)


static func montador_lobo(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_lobo_corpo(v, cor, Color("#4a4a52"), 2)
	_montador(v, 12, cor, Color("#8a6a4a"), Color("#8a6a4a"))
	v.parte("cabeca")
	v.caixa(Vector3i(-1, 17, 2), Vector3i(0, 18, 4), Color("#a08a6a"))  # focinho do montador
	v.caixa(Vector3i(-2, 21, -1), Vector3i(-2, 22, 0), Color("#6a4a2a"))
	v.caixa(Vector3i(1, 21, -1), Vector3i(1, 22, 0), Color("#6a4a2a"))
	v.parte("braco_d")
	v.caixa(Vector3i(-5, 12, -3), Vector3i(-5, 12, 9), CriaturasVoxel.MADEIRA)  # lança de osso
	v.caixa(Vector3i(-5, 12, 10), Vector3i(-5, 12, 12), OSSO)
	return v


static func gaviao(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var pena := Color("#6a4a2a")
	var asa := Color("#8a6a42")
	v.parte("corpo", Vector3(0, 9, 0))
	v.caixa(Vector3i(-2, 7, -4), Vector3i(1, 10, 3), pena)
	v.caixa(Vector3i(-1, 7, 1), Vector3i(0, 8, 3), Color("#e8d8b8"))  # peito
	v.caixa(Vector3i(-1, 9, 4), Vector3i(0, 11, 6), Color("#efe6d2"))  # cabeça branca
	v.caixa(Vector3i(-1, 9, 7), Vector3i(0, 9, 8), Color("#e8b030"))  # bico
	v.por(Vector3i(-1, 10, 6), CriaturasVoxel.OLHO)
	v.por(Vector3i(0, 10, 6), CriaturasVoxel.OLHO)
	v.caixa(Vector3i(-2, 8, -7), Vector3i(1, 8, -5), pena.darkened(0.2))  # cauda
	v.caixa(Vector3i(-1, 10, -2), Vector3i(0, 10, 1), cor)  # sela
	for lado in [1, -1]:  # asas abertas
		for k in 8:
			var x: int = (2 + k) if lado == 1 else (-3 - k)
			var largura := 3 - k / 3
			v.caixa(Vector3i(x, 9 + k / 4, -largura), Vector3i(x, 9 + k / 4, largura - 1), asa if k < 6 else cor)
	v.caixa(Vector3i(-2, 5, 0), Vector3i(-2, 6, 1), Color("#e8b030"))  # garras
	v.caixa(Vector3i(1, 5, 0), Vector3i(1, 6, 1), Color("#e8b030"))
	return v


static func fera_toupeira(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var preto := Color("#3a3438")
	_fera(v, cor, preto, Color("#5a3a22"), false)
	v.parte("cabeca")
	v.caixa(Vector3i(-1, 12, 5), Vector3i(0, 12, 6), Color("#e88a9a"))  # narizinho rosa
	v.parte("braco_d")
	v.caixa(Vector3i(-7, 3, -1), Vector3i(-5, 4, 2), Color("#e8c8b8"))  # mãozona de cavar
	v.caixa(Vector3i(-7, 3, 3), Vector3i(-5, 3, 3), OSSO)
	v.parte("braco_e")
	v.caixa(Vector3i(4, 3, -1), Vector3i(6, 4, 2), Color("#e8c8b8"))
	v.caixa(Vector3i(4, 3, 3), Vector3i(6, 3, 3), OSSO)
	return v


static func alfa(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var pelo := Color("#4a4a52")
	_fera(v, cor, pelo, Color("#2a2220"))
	v.parte("tronco")
	v.caixa(Vector3i(-5, 7, -3), Vector3i(4, 11, 2), pelo)
	v.caixa(Vector3i(-4, 1, -4), Vector3i(3, 11, -3), cor)  # manto de pele
	v.caixa(Vector3i(-5, 10, -3), Vector3i(4, 11, 3), Color("#e6dcc4"))  # gola de ossos
	v.parte("cabeca")
	for x in [-3, -1, 1]:  # coroa de presas
		v.caixa(Vector3i(x, 16, -2), Vector3i(x, 18, -2), OSSO)
		v.caixa(Vector3i(x + 1, 16, 2), Vector3i(x + 1, 17, 2), OSSO)
	v.por(Vector3i(-2, 14, 3), Color("#ff5a3a"), 2.0)
	v.por(Vector3i(1, 14, 3), Color("#ff5a3a"), 2.0)
	for lado in [-1, 1]:  # dois machados de osso
		var braco := "braco_d" if lado == -1 else "braco_e"
		var x := -6 if lado == -1 else 5
		v.parte(braco)
		v.caixa(Vector3i(x, 4, 0), Vector3i(x, 4, 7), CriaturasVoxel.MADEIRA)
		v.caixa(Vector3i(x, 2, 6), Vector3i(x, 6, 8), OSSO)
		v.por(Vector3i(x, 4, 9), Color("#c84a3a"))
	return v



# --- Fauna selvagem (neutra) ----------------------------------------------------------

static func cervo() -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var pelo := Color("#9a6a3e")
	var claro := Color("#e8d8b8")
	var chifre := Color("#d8c8a0")
	v.parte("corpo", Vector3(0, 8, 0))
	v.caixa(Vector3i(-2, 7, -5), Vector3i(1, 10, 4), pelo)
	v.caixa(Vector3i(-1, 7, -4), Vector3i(0, 7, 3), claro)  # barriga
	for p in [Vector3i(-2, 10, -2), Vector3i(1, 10, 0), Vector3i(-2, 9, 2), Vector3i(1, 9, -3)]:
		v.por(p, claro)  # pintas
	v.caixa(Vector3i(-1, 9, -6), Vector3i(0, 10, -6), claro)  # rabinho branco
	v.parte("cabeca_bicho", Vector3(0, 11, 4), "corpo")
	v.caixa(Vector3i(-1, 10, 4), Vector3i(0, 13, 5), pelo)  # pescoço
	v.caixa(Vector3i(-1, 13, 5), Vector3i(0, 15, 8), pelo)
	v.caixa(Vector3i(-1, 13, 9), Vector3i(0, 14, 9), pelo.darkened(0.15))
	v.por(Vector3i(-1, 13, 10), FOCINHO)
	v.por(Vector3i(0, 13, 10), FOCINHO)
	v.por(Vector3i(-2, 15, 7), Color("#1a1410"))
	v.por(Vector3i(1, 15, 7), Color("#1a1410"))
	v.por(Vector3i(-2, 16, 5), pelo.darkened(0.2))  # orelhas
	v.por(Vector3i(1, 16, 5), pelo.darkened(0.2))
	for lado in [-1, 1]:
		var x0: int = -1 if lado == -1 else 0
		v.linha(Vector3i(x0, 16, 6), Vector3i(x0 + lado * 2, 19, 5), chifre)
		v.linha(Vector3i(x0 + lado * 2, 19, 5), Vector3i(x0 + lado * 3, 21, 4), chifre)
		v.por(Vector3i(x0 + lado * 3, 19, 7), chifre)
		v.por(Vector3i(x0 + lado * 1, 20, 3), chifre)
	_quatro_patas(v, 7, 1, [-4, 3], pelo.darkened(0.1), FOCINHO)
	return v


static func javali() -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var pelo := Color("#4a3a30")
	var escuro := Color("#2e2420")
	var presa := Color("#f0e8d0")
	v.parte("corpo", Vector3(0, 5, 0))
	v.caixa(Vector3i(-3, 3, -5), Vector3i(2, 8, 4), pelo)
	v.caixa(Vector3i(-1, 9, -4), Vector3i(0, 9, 3), escuro)  # crina eriçada
	for z in [-3, -1, 1, 3]:
		v.por(Vector3i(-1, 10, z), escuro)
	v.caixa(Vector3i(-1, 6, -6), Vector3i(0, 6, -7), escuro)  # rabo
	v.parte("cabeca_bicho", Vector3(0, 6, 5), "corpo")
	v.caixa(Vector3i(-2, 3, 5), Vector3i(1, 7, 7), pelo)
	v.caixa(Vector3i(-1, 3, 8), Vector3i(0, 5, 9), pelo.lightened(0.15))
	v.caixa(Vector3i(-1, 3, 10), Vector3i(0, 4, 10), Color("#c89a8a"))  # focinho
	v.linha(Vector3i(-2, 4, 9), Vector3i(-3, 6, 9), presa)
	v.linha(Vector3i(1, 4, 9), Vector3i(2, 6, 9), presa)
	v.por(Vector3i(-2, 6, 7), Color("#ff5a3a"), 0.8)
	v.por(Vector3i(1, 6, 7), Color("#ff5a3a"), 0.8)
	v.por(Vector3i(-2, 8, 6), escuro)
	v.por(Vector3i(1, 8, 6), escuro)
	_quatro_patas(v, 3, 1, [-4, 3], escuro, Color("#1a1410"), 2)
	return v


static func lobo_cinza() -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_lobo_corpo(v, Color("#3a3a40"), Color("#7a7a82"), 1)
	return v
