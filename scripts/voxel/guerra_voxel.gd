class_name GuerraVoxel
extends RefCounted
## Facção Spec Ops: soldados de uma guerra moderna (fuzis, capacetes,
## blindados de esteira, caminhão de mísseis, helicóptero) e os prédios
## militares (QG de concreto, casernas de chapa curva, barracas, hangar).
## Unidades: olham para +Z, "_e" em +X, voxel de 0,1 m. Prédios: 4 voxels
## por célula, canto em (0, 0, 0), como no EstruturasVoxel.

const S := 0.1

const OLIVA := Color("#5e6b3a")
const OLIVA_ESC := Color("#434d2a")
const OLIVA_CLARO := Color("#7a8650")
const CAQUI := Color("#b8a878")
const ACO := Color("#4a4e52")
const ACO_ESC := Color("#2e3134")
const BORRACHA := Color("#222224")
const VIDRO := Color("#3a5866")
const AREIA := Color("#c2b080")

const MODELOS := ["fuzileiro", "atirador", "medico", "engenheiro", "comandante",
	"tanque", "lanca_misseis", "jipe", "moto", "meia_lagarta", "helicoptero"]


static func existe(nome: String) -> bool:
	return nome in MODELOS


static func builder(nome: String, cor: Color) -> VoxelBuilder:
	match nome:
		"fuzileiro": return fuzileiro(cor)
		"atirador": return atirador(cor)
		"medico": return medico(cor)
		"engenheiro": return engenheiro(cor)
		"comandante": return comandante(cor)
		"tanque": return tanque(cor)
		"lanca_misseis": return lanca_misseis(cor)
		"jipe": return jipe(cor)
		"moto": return moto(cor)
		"meia_lagarta": return meia_lagarta(cor)
		"helicoptero": return helicoptero(cor)
	return null


static func configurar(rig: RigVoxel, nome: String) -> void:
	rig.name = nome
	match nome:
		"tanque", "meia_lagarta":
			rig.estilo_morte = RigVoxel.Morte.EXPLODIR
			rig.velocidade = 0.8
		"lanca_misseis", "jipe", "moto":
			rig.estilo_morte = RigVoxel.Morte.EXPLODIR
			rig.velocidade = 1.0
		"helicoptero":
			rig.locomocao = RigVoxel.Locomocao.FLUTUANTE
			rig.estilo_morte = RigVoxel.Morte.EXPLODIR
		"medico":
			rig.cor_magia = Color("#9aff9a")
			rig.velocidade = 1.1
		"comandante":
			rig.cor_magia = Color("#ffd870")
			rig.velocidade = 1.05
		_:
			rig.velocidade = 1.1


# =============================================================================
# INFANTARIA
# =============================================================================

## Soldado: corpo humano com farda, colete, capacete redondo de aba curta e
## faixa da cor do time no braço e no capacete.
static func _soldado(v: VoxelBuilder, cor: Color, farda := OLIVA, colete := OLIVA_ESC, capacete := true) -> void:
	UnidadesVoxel._humano(v, cor, farda, CriaturasVoxel.PELE, farda.darkened(0.12))
	v.parte("tronco")
	# colete sobre o tabardo: bolsos e a faixa do time só no ombro
	v.caixa(Vector3i(-3, 5, 2), Vector3i(2, 9, 2), colete)
	v.caixa(Vector3i(-3, 6, -3), Vector3i(2, 9, -3), colete.darkened(0.1))
	for x in [-3, -1, 1]:
		v.pintar(Vector3i(x, 6, 2), colete.lightened(0.12))  # bolsos de munição
		v.pintar(Vector3i(x + 1, 6, 2), colete.lightened(0.12))
	v.caixa(Vector3i(-4, 5, -2), Vector3i(3, 5, 2), CriaturasVoxel.COURO_ESC)  # cinto
	v.pintar(Vector3i(0, 5, 2), ACO)
	v.caixa(Vector3i(-3, 6, -5), Vector3i(2, 10, -4), colete.darkened(0.05))  # mochila
	v.caixa(Vector3i(-3, 10, -5), Vector3i(2, 10, -4), CAQUI.darkened(0.2))  # manta enrolada
	for nome: String in ["braco_e", "braco_d"]:
		v.parte(nome)
		var x0 := 4 if nome == "braco_e" else -6
		v.caixa(Vector3i(x0, 8, -1), Vector3i(x0 + 1, 8, 0), cor)  # braçadeira do time
		v.caixa(Vector3i(x0, 5, -1), Vector3i(x0 + 1, 5, 0), farda.darkened(0.15))  # punho dobrado
	for nome: String in ["perna_e", "perna_d"]:
		v.parte(nome)
		var x1 := 0 if nome == "perna_e" else -3
		v.caixa(Vector3i(x1, 2, -1), Vector3i(x1 + 2, 2, 0), CriaturasVoxel.BOTA.lightened(0.05))  # cano da bota
	if capacete:
		v.parte("cabeca")
		var c := OLIVA.darkened(0.05)
		v.caixa(Vector3i(-4, 15, -3), Vector3i(3, 15, 3), c)   # aba
		v.caixa(Vector3i(-3, 16, -2), Vector3i(2, 17, 2), c)   # cúpula
		v.caixa(Vector3i(-4, 14, -3), Vector3i(-4, 14, 1), c)  # laterais
		v.caixa(Vector3i(3, 14, -3), Vector3i(3, 14, 1), c)
		v.caixa(Vector3i(-3, 14, -3), Vector3i(2, 14, -3), c)
		v.caixa(Vector3i(-3, 16, 3), Vector3i(2, 16, 3), cor.darkened(0.1))  # faixa do time
		v.pintar(Vector3i(-2, 17, 0), c.lightened(0.1))
		v.pintar(Vector3i(1, 17, -1), c.darkened(0.15))
		v.caixa(Vector3i(-2, 11, 3), Vector3i(1, 11, 3), CriaturasVoxel.COURO_ESC)  # jugular


## Fuzil na mão esquerda, ao longo do braço: em pé fica de cano para baixo;
## na mira (braço esticado) aponta para a frente.
static func _fuzil(v: VoxelBuilder, comprido := false, luneta := false) -> void:
	v.parte("braco_e")
	var y0 := -3 if comprido else -1
	v.caixa(Vector3i(6, y0, 0), Vector3i(6, 5, 0), ACO_ESC, 0.0, 0.3)      # cano e caixa
	v.caixa(Vector3i(6, 4, 1), Vector3i(6, 8, 1), CriaturasVoxel.MADEIRA)  # coronha
	v.caixa(Vector3i(6, 2, 1), Vector3i(6, 3, 1), CriaturasVoxel.MADEIRA)  # guarda-mão
	v.por(Vector3i(6, 3, -1), ACO)  # carregador
	if luneta:
		v.caixa(Vector3i(7, 2, 0), Vector3i(7, 5, 0), BORRACHA)
		v.por(Vector3i(7, 1, 0), VIDRO, 0.6)


static func fuzileiro(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_soldado(v, cor)
	_fuzil(v)
	return v


static func atirador(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var camuflado := Color("#5a6440")
	_soldado(v, cor, camuflado, Color("#4a5234"), false)
	v.parte("cabeca")
	# chapéu de aba mole com tiras de folhagem
	v.caixa(Vector3i(-4, 15, -3), Vector3i(3, 15, 3), Color("#6a6e48"))
	v.caixa(Vector3i(-3, 16, -2), Vector3i(2, 16, 2), Color("#6a6e48"))
	for p in [Vector3i(-4, 14, 2), Vector3i(3, 14, -2), Vector3i(-1, 17, 0), Vector3i(2, 16, 3), Vector3i(-3, 16, -3)]:
		v.por(p, Color("#4a6a2e"))
	v.caixa(Vector3i(-3, 16, 3), Vector3i(2, 16, 3), cor.darkened(0.15))
	# manchas de camuflagem na farda
	for nome: String in ["tronco", "braco_e", "braco_d", "perna_e", "perna_d"]:
		v.parte(nome)
		for p: Vector3i in v.voxels_da_parte(nome):
			var h := VoxelBuilder.aleatorio(p, 7)
			if h > 0.78:
				v.pintar(p, Color("#3e4a2a"))
			elif h < 0.12:
				v.pintar(p, Color("#7a7048"))
	_fuzil(v, true, true)
	return v


static func medico(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_soldado(v, cor, OLIVA_CLARO, OLIVA)
	var branco := Color("#e8e8e0")
	var verde := Color("#3aa84a")
	v.parte("cabeca")
	v.caixa(Vector3i(-1, 16, 3), Vector3i(0, 16, 3), branco)  # placa no capacete
	v.parte("braco_e")
	v.caixa(Vector3i(4, 7, -1), Vector3i(5, 8, 0), branco)  # braçadeira branca com cruz verde
	v.pintar(Vector3i(5, 7, 0), verde)
	v.parte("tronco")
	v.caixa(Vector3i(-3, 6, -6), Vector3i(2, 10, -4), branco.darkened(0.08))  # mochila de primeiros socorros
	v.caixa(Vector3i(-1, 7, -6), Vector3i(0, 9, -6), verde)
	v.caixa(Vector3i(-2, 8, -6), Vector3i(1, 8, -6), verde)
	v.parte("braco_d")
	v.caixa(Vector3i(-7, 2, -1), Vector3i(-5, 4, 1), branco.darkened(0.15))  # maleta
	v.por(Vector3i(-6, 3, 2), verde)
	_fuzil(v)
	return v


static func engenheiro(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_soldado(v, cor, Color("#6a6248"), Color("#4e4836"))
	var laranja := Color("#e8842a")
	v.parte("tronco")
	v.caixa(Vector3i(-3, 8, 2), Vector3i(2, 8, 2), laranja)  # faixa refletiva
	v.caixa(Vector3i(-3, 8, -3), Vector3i(2, 8, -3), laranja)
	# cargas de demolição nas costas
	v.caixa(Vector3i(-3, 6, -6), Vector3i(2, 9, -5), Color("#c8b890"))
	v.caixa(Vector3i(-3, 7, -7), Vector3i(2, 7, -7), Color("#2a2a2a"))
	v.por(Vector3i(-2, 9, -7), Color("#ff3a2a"), 1.6)  # luz do detonador
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 2, 0), Vector3i(-6, 4, 0), ACO)  # chave inglesa
	v.caixa(Vector3i(-7, 1, 0), Vector3i(-5, 1, 0), ACO.lightened(0.1))
	v.parte("braco_e")
	v.caixa(Vector3i(5, 2, 0), Vector3i(6, 3, 2), Color("#c8b890"))  # carga na mão
	v.por(Vector3i(6, 3, 3), Color("#ff3a2a"), 1.5)
	return v


static func comandante(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var casaco := Color("#6a5e3e")
	_soldado(v, cor, casaco, casaco.darkened(0.12), false)
	v.parte("cabeca")
	# quepe de oficial com pala e insígnia dourada
	v.caixa(Vector3i(-3, 15, -2), Vector3i(2, 15, 2), casaco.darkened(0.2))
	v.caixa(Vector3i(-4, 16, -3), Vector3i(3, 17, 3), casaco.darkened(0.05))
	v.caixa(Vector3i(-3, 15, 3), Vector3i(2, 15, 4), Color("#2a2420"))  # pala
	v.caixa(Vector3i(-1, 16, 4), Vector3i(0, 16, 4), Color("#ffd23f"), 0.6, 0.25)
	v.caixa(Vector3i(-4, 16, -3), Vector3i(3, 16, -3), cor)
	v.parte("tronco")
	# casaco longo, ombreiras douradas, binóculo no peito e faixa do time
	v.caixa(Vector3i(-4, 2, -2), Vector3i(3, 4, 2), casaco)
	v.caixa(Vector3i(-5, 10, -2), Vector3i(-4, 10, 1), Color("#ffd23f"), 0.3, 0.3)
	v.caixa(Vector3i(3, 10, -2), Vector3i(4, 10, 1), Color("#ffd23f"), 0.3, 0.3)
	v.caixa(Vector3i(-2, 7, 3), Vector3i(1, 8, 3), BORRACHA)
	v.pintar(Vector3i(-2, 8, 3), VIDRO)
	v.pintar(Vector3i(1, 8, 3), VIDRO)
	v.linha(Vector3(-3.5, 9.5, 2.5), Vector3(2.5, 5.5, 2.5), cor)
	v.caixa(Vector3i(-3, 5, -6), Vector3i(2, 9, -6), cor.darkened(0.25))  # capa curta
	v.esvaziar(Vector3i(-3, 6, -5), Vector3i(2, 10, -4))  # sem mochila
	_fuzil(v)
	return v


# =============================================================================
# VEÍCULOS
# =============================================================================

## Roda que gira (parte "roda_*"): disco de borracha com cubo claro.
static func _roda(v: VoxelBuilder, nome: String, x0: int, x1: int, cy: int, cz: int, raio := 1, pai := "corpo") -> void:
	v.parte(nome, Vector3((x0 + x1) * 0.5 + 0.5, cy + 0.5, cz + 0.5), pai)
	for y in range(cy - raio, cy + raio + 1):
		for z in range(cz - raio, cz + raio + 1):
			if Vector2(y - cy, z - cz).length() <= raio + 0.5:
				v.caixa(Vector3i(x0, y, z), Vector3i(x1, y, z), BORRACHA)
	var lado := x1 if x1 > 0 else x0
	v.pintar(Vector3i(lado, cy, cz), ACO.lightened(0.15))
	v.pintar(Vector3i(lado, cy + raio, cz), BORRACHA.lightened(0.18))  # marca que mostra o giro


## Esteira: faixa escura com sapatas claras e rodas de apoio que giram.
static func _esteira(v: VoxelBuilder, x0: int, x1: int, z0: int, z1: int, alto: int, prefixo: String) -> void:
	v.parte("corpo")
	v.caixa(Vector3i(x0, 0, z0 + 1), Vector3i(x1, alto, z1 - 1), BORRACHA)
	v.caixa(Vector3i(x0, 1, z0), Vector3i(x1, alto - 1, z1), BORRACHA)
	for z in range(z0, z1 + 1, 2):
		v.pintar(Vector3i(x0, alto, z), Color("#3a3a36"))
		v.pintar(Vector3i(x1, alto, z), Color("#3a3a36"))
		v.pintar(Vector3i(x0, 0, z), Color("#3a3a36"))
		v.pintar(Vector3i(x1, 0, z), Color("#3a3a36"))
	var fora := x0 - 1 if x0 < 0 else x1 + 1
	var k := 0
	for z in range(z0 + 2, z1 - 1, 4):
		_roda(v, "roda_%s%d" % [prefixo, k], fora, fora, 1, z, 1)
		k += 1


static func tanque(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var casco := OLIVA
	v.parte("corpo")
	v.caixa(Vector3i(-6, 2, -10), Vector3i(5, 4, 9), casco)
	v.caixa(Vector3i(-6, 5, -9), Vector3i(5, 6, 5), casco.lightened(0.04))
	v.caixa(Vector3i(-6, 5, 6), Vector3i(5, 5, 8), casco.darkened(0.05))  # glacis inclinado
	v.caixa(Vector3i(-5, 4, 10), Vector3i(4, 4, 10), casco.darkened(0.12))
	v.caixa(Vector3i(-6, 6, -10), Vector3i(5, 6, -10), casco.darkened(0.15))
	# escapes, caixa de ferramentas, para-lamas e a estrela do time
	v.caixa(Vector3i(-4, 5, -11), Vector3i(-3, 5, -11), ACO_ESC)
	v.caixa(Vector3i(2, 5, -11), Vector3i(3, 5, -11), ACO_ESC)
	v.caixa(Vector3i(-5, 7, -8), Vector3i(-2, 7, -6), OLIVA_ESC)
	v.caixa(Vector3i(-9, 5, -11), Vector3i(-7, 5, 10), casco.darkened(0.1))
	v.caixa(Vector3i(6, 5, -11), Vector3i(8, 5, 10), casco.darkened(0.1))
	v.caixa(Vector3i(-2, 5, 7), Vector3i(1, 5, 7), cor)
	v.por(Vector3i(-3, 3, 10), Color("#ffe9a0"), 1.2)  # faróis
	v.por(Vector3i(2, 3, 10), Color("#ffe9a0"), 1.2)
	_esteira(v, -9, -7, -11, 10, 4, "e")
	_esteira(v, 6, 8, -11, 10, 4, "d")
	# torre com escotilha e antena; o cano recua no tiro
	v.parte("torre", Vector3(0, 7, -1), "corpo")
	v.caixa(Vector3i(-4, 7, -6), Vector3i(3, 10, 3), casco.lightened(0.08))
	v.caixa(Vector3i(-3, 11, -5), Vector3i(2, 11, 2), casco.lightened(0.05))
	v.caixa(Vector3i(-3, 12, -4), Vector3i(-1, 12, -2), OLIVA_ESC)  # escotilha
	v.caixa(Vector3i(-4, 8, -2), Vector3i(-4, 9, 0), cor)  # faixa do time nas laterais
	v.caixa(Vector3i(3, 8, -2), Vector3i(3, 9, 0), cor)
	v.caixa(Vector3i(2, 12, -5), Vector3i(2, 19, -5), ACO_ESC)  # antena
	v.por(Vector3i(2, 20, -5), cor)
	v.caixa(Vector3i(-3, 8, 4), Vector3i(2, 10, 4), casco.darkened(0.1))  # mantelete
	v.parte("cano", Vector3(0, 9, 5), "torre")
	v.caixa(Vector3i(-1, 8, 5), Vector3i(0, 9, 15), ACO, 0.0, 0.35)
	v.caixa(Vector3i(-2, 8, 15), Vector3i(1, 9, 16), ACO_ESC, 0.0, 0.35)  # freio de boca
	v.esvaziar(Vector3i(-1, 8, 16), Vector3i(0, 9, 16))
	return v


static func lanca_misseis(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var lata := OLIVA
	v.parte("corpo")
	v.caixa(Vector3i(-5, 2, -11), Vector3i(4, 3, 10), ACO_ESC)  # chassi
	v.caixa(Vector3i(-5, 4, 5), Vector3i(4, 9, 10), lata)       # cabine
	v.caixa(Vector3i(-4, 7, 10), Vector3i(3, 8, 10), VIDRO, 0.3, 0.1)
	v.caixa(Vector3i(-5, 7, 6), Vector3i(-5, 8, 8), VIDRO, 0.3, 0.1)
	v.caixa(Vector3i(4, 7, 6), Vector3i(4, 8, 8), VIDRO, 0.3, 0.1)
	v.caixa(Vector3i(-5, 5, 7), Vector3i(-5, 5, 8), cor)  # portas na cor do time
	v.caixa(Vector3i(4, 5, 7), Vector3i(4, 5, 8), cor)
	v.caixa(Vector3i(-5, 4, -11), Vector3i(4, 4, 4), lata.darkened(0.08))  # carroceria
	v.caixa(Vector3i(-4, 4, 11), Vector3i(3, 5, 11), ACO)  # para-choque
	v.por(Vector3i(-4, 6, 11), Color("#ffe9a0"), 1.2)
	v.por(Vector3i(3, 6, 11), Color("#ffe9a0"), 1.2)
	v.caixa(Vector3i(-6, 6, 3), Vector3i(-6, 9, 3), ACO_ESC)  # escape
	for z in [-8, -3, 7]:
		_roda(v, "roda_e%d" % z, -7, -6, 1, z, 1)
		_roda(v, "roda_d%d" % z, 5, 6, 1, z, 1)
	# rampa inclinada com 6 tubos de mísseis (pontas vermelhas na frente)
	v.parte("torre", Vector3(0, 5, -3), "corpo")
	v.caixa(Vector3i(-3, 5, -6), Vector3i(2, 5, 0), ACO)
	v.parte("cano", Vector3(0, 7, -4), "torre")
	for k in 9:
		v.caixa(Vector3i(-4, 6 + k / 2, -10 + k), Vector3i(3, 8 + k / 2, -10 + k), OLIVA_ESC if k % 3 != 0 else lata)
	for x in [-3, 0, 2]:
		for y in [10, 12]:
			v.por(Vector3i(x, y - 1, -1), Color("#c83a2a"))
	v.caixa(Vector3i(-4, 9, -6), Vector3i(-4, 10, -4), cor)
	v.caixa(Vector3i(3, 9, -6), Vector3i(3, 10, -4), cor)
	return v


static func jipe(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var lata := OLIVA_CLARO.darkened(0.08)
	v.parte("corpo")
	v.caixa(Vector3i(-4, 2, -7), Vector3i(3, 3, 7), ACO_ESC)
	v.caixa(Vector3i(-4, 4, -7), Vector3i(3, 5, 3), lata)          # caçamba
	v.esvaziar(Vector3i(-3, 5, -6), Vector3i(2, 5, 2))
	v.caixa(Vector3i(-4, 4, 4), Vector3i(3, 5, 7), lata.lightened(0.05))  # capô
	v.caixa(Vector3i(-3, 4, 8), Vector3i(2, 5, 8), ACO_ESC)        # grade
	v.por(Vector3i(-3, 5, 8), Color("#ffe9a0"), 1.2)
	v.por(Vector3i(2, 5, 8), Color("#ffe9a0"), 1.2)
	v.caixa(Vector3i(-1, 6, 5), Vector3i(0, 6, 6), cor)            # estrela do time no capô
	v.caixa(Vector3i(-4, 6, 3), Vector3i(3, 6, 3), ACO_ESC)        # para-brisa rebatido
	v.caixa(Vector3i(-4, 4, -8), Vector3i(-2, 6, -8), BORRACHA)    # estepe
	# motorista de capacete e caixas de suprimento atrás
	v.caixa(Vector3i(-3, 5, 0), Vector3i(-1, 8, 1), OLIVA)
	v.caixa(Vector3i(-3, 9, 0), Vector3i(-1, 10, 2), CriaturasVoxel.PELE)
	v.caixa(Vector3i(-3, 11, -0), Vector3i(-1, 11, 2), OLIVA.darkened(0.05))
	v.caixa(Vector3i(0, 5, -6), Vector3i(2, 6, -3), Color("#6a5a3a"))
	v.caixa(Vector3i(-3, 5, -6), Vector3i(-1, 7, -4), OLIVA_ESC)
	v.pintar(Vector3i(1, 6, -3), Color("#d4a94a"))
	for z in [-5, 5]:
		_roda(v, "roda_e%d" % z, -5, -5, 2, z, 2)
		_roda(v, "roda_d%d" % z, 4, 4, 2, z, 2)
	return v


static func moto(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	v.parte("corpo")
	v.caixa(Vector3i(-1, 3, -4), Vector3i(0, 4, 4), ACO_ESC)    # quadro
	v.caixa(Vector3i(-1, 5, -2), Vector3i(0, 5, 2), OLIVA)       # tanque
	v.caixa(Vector3i(-3, 7, 4), Vector3i(2, 7, 4), ACO)          # guidão
	v.caixa(Vector3i(-1, 5, 4), Vector3i(0, 6, 4), ACO)
	v.por(Vector3i(0, 6, 5), Color("#ffe9a0"), 1.2)
	# piloto sentado, de óculos
	v.caixa(Vector3i(-2, 5, -3), Vector3i(1, 6, -1), OLIVA.darkened(0.1))
	v.caixa(Vector3i(-2, 7, -2), Vector3i(1, 10, 0), OLIVA)
	v.caixa(Vector3i(-2, 8, 1), Vector3i(1, 8, 1), cor)
	v.caixa(Vector3i(-2, 11, -2), Vector3i(1, 13, 1), CriaturasVoxel.PELE)
	v.caixa(Vector3i(-2, 12, 2), Vector3i(1, 12, 2), VIDRO, 0.4)
	v.caixa(Vector3i(-2, 14, -2), Vector3i(1, 14, 1), CriaturasVoxel.COURO)
	v.caixa(Vector3i(-3, 8, 2), Vector3i(-3, 8, 4), OLIVA)       # braços no guidão
	v.caixa(Vector3i(2, 8, 2), Vector3i(2, 8, 4), OLIVA)
	# sidecar com metralhadora leve
	v.caixa(Vector3i(2, 2, -3), Vector3i(5, 4, 2), OLIVA_CLARO)
	v.esvaziar(Vector3i(3, 4, -2), Vector3i(4, 4, 1))
	v.caixa(Vector3i(3, 5, 2), Vector3i(4, 5, 5), ACO_ESC)
	v.caixa(Vector3i(2, 3, 0), Vector3i(2, 3, 1), cor)
	_roda(v, "roda_f", -1, 0, 2, 5, 2)
	_roda(v, "roda_t", -1, 0, 2, -5, 2)
	_roda(v, "roda_s", 6, 6, 1, -1, 1)
	return v


static func meia_lagarta(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var lata := OLIVA
	v.parte("corpo")
	v.caixa(Vector3i(-5, 3, -9), Vector3i(4, 7, 3), lata)         # caixa blindada aberta
	v.esvaziar(Vector3i(-4, 5, -8), Vector3i(3, 7, 2))
	v.caixa(Vector3i(-4, 3, 4), Vector3i(3, 6, 9), lata.lightened(0.05))  # capô blindado
	v.caixa(Vector3i(-4, 7, 3), Vector3i(3, 8, 3), lata.darkened(0.1))     # para-brisa blindado
	v.caixa(Vector3i(-2, 7, 3), Vector3i(1, 7, 3), VIDRO, 0.3)
	v.caixa(Vector3i(-3, 4, 10), Vector3i(2, 5, 10), ACO_ESC)
	v.caixa(Vector3i(-5, 5, -4), Vector3i(-5, 6, -1), cor)
	v.caixa(Vector3i(4, 5, -4), Vector3i(4, 6, -1), cor)
	v.caixa(Vector3i(-3, 5, -6), Vector3i(-1, 8, -5), OLIVA_ESC)  # soldado dentro
	v.caixa(Vector3i(-3, 9, -6), Vector3i(-1, 9, -5), OLIVA.darkened(0.1))
	_esteira(v, -7, -6, -10, 1, 3, "e")
	_esteira(v, 5, 6, -10, 1, 3, "d")
	_roda(v, "roda_fe", -6, -5, 2, 7, 2)
	_roda(v, "roda_fd", 4, 5, 2, 7, 2)
	# metralhadora no pino com escudo
	v.parte("cano", Vector3(0, 9, -2), "corpo")
	v.caixa(Vector3i(0, 7, -2), Vector3i(0, 8, -2), ACO_ESC)
	v.caixa(Vector3i(-1, 9, -4), Vector3i(0, 9, 5), ACO_ESC, 0.0, 0.3)
	v.caixa(Vector3i(-3, 9, 1), Vector3i(2, 11, 1), lata.darkened(0.12))
	v.esvaziar(Vector3i(-1, 9, 1), Vector3i(0, 9, 1))
	return v


static func helicoptero(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var lata := OLIVA
	v.parte("corpo", Vector3(0, 4, 0))
	v.caixa(Vector3i(-3, 2, -5), Vector3i(2, 6, 5), lata)
	v.caixa(Vector3i(-2, 3, 6), Vector3i(1, 6, 7), VIDRO, 0.4, 0.1)   # cabine de vidro
	v.caixa(Vector3i(-2, 6, 4), Vector3i(1, 6, 5), VIDRO, 0.4, 0.1)
	v.caixa(Vector3i(-1, 2, 8), Vector3i(0, 4, 8), lata.darkened(0.1))  # nariz
	v.caixa(Vector3i(-1, 4, -14), Vector3i(0, 5, -6), lata.darkened(0.05))  # cauda
	v.caixa(Vector3i(-1, 6, -14), Vector3i(0, 9, -13), cor)           # deriva na cor do time
	v.caixa(Vector3i(-3, 4, -1), Vector3i(-3, 5, 2), cor)
	v.caixa(Vector3i(2, 4, -1), Vector3i(2, 5, 2), cor)
	v.caixa(Vector3i(-4, 0, -4), Vector3i(-4, 0, 5), ACO_ESC)         # esquis
	v.caixa(Vector3i(3, 0, -4), Vector3i(3, 0, 5), ACO_ESC)
	for z in [-2, 3]:
		v.caixa(Vector3i(-4, 1, z), Vector3i(-3, 1, z), ACO_ESC)
		v.caixa(Vector3i(2, 1, z), Vector3i(3, 1, z), ACO_ESC)
	v.caixa(Vector3i(-7, 3, 0), Vector3i(-4, 3, 0), ACO_ESC)          # asinhas com casulos de foguete
	v.caixa(Vector3i(3, 3, 0), Vector3i(6, 3, 0), ACO_ESC)
	v.caixa(Vector3i(-7, 2, -2), Vector3i(-6, 3, 3), OLIVA_ESC)
	v.caixa(Vector3i(5, 2, -2), Vector3i(6, 3, 3), OLIVA_ESC)
	v.caixa(Vector3i(-1, 7, -1), Vector3i(0, 8, 0), ACO_ESC)          # mastro
	v.parte("helice", Vector3(0, 9, 0), "corpo")
	v.caixa(Vector3i(-15, 9, 0), Vector3i(14, 9, 0), BORRACHA.lightened(0.06))
	v.caixa(Vector3i(-1, 9, -15), Vector3i(0, 9, 14), BORRACHA.lightened(0.06))
	v.caixa(Vector3i(-1, 10, -1), Vector3i(0, 10, 0), ACO)
	v.parte("rotor_cauda", Vector3(1.5, 7.5, -13.5), "corpo")
	v.caixa(Vector3i(1, 5, -14), Vector3i(1, 10, -14), BORRACHA.lightened(0.06))
	v.caixa(Vector3i(1, 7, -16), Vector3i(1, 7, -11), BORRACHA.lightened(0.06))
	return v


# =============================================================================
# PRÉDIOS
# =============================================================================

const PREDIOS := ["fortaleza", "quartel", "fazenda", "deposito", "ferraria", "oficina", "santuario"]


static func tem_predio(tipo: String) -> bool:
	return tipo in PREDIOS


static func predio(tipo: String, v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color) -> void:
	match tipo:
		"fortaleza": _qg(v, w, d, pal, cor)
		"quartel": _caserna(v, w, d, pal, cor, 4.5)
		"oficina": _hangar(v, w, d, pal, cor)
		"fazenda": _alojamento(v, w, d, pal, cor)
		"deposito": _municao(v, w, d, pal, cor)
		"ferraria": _fabrica(v, w, d, pal, cor)
		"santuario": _hospital(v, w, d, pal, cor)


## Fileira de sacos de areia de (x0, z0) a (x1, z1), em uma ou duas camadas.
static func _sacos(v: VoxelBuilder, x0: int, z0: int, x1: int, z1: int, y: int, camadas := 2) -> void:
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			for k in camadas:
				var tom := AREIA.darkened(0.08 * float((x + z + k) % 2) + 0.04 * float(k))
				v.por(Vector3i(x, y + k, z), tom)


static func _qg(v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color) -> void:
	var concreto: Color = pal["parede"]
	v.caixa(Vector3i(0, 0, 0), Vector3i(w - 1, 0, d - 1), pal["base"])
	# anel de sacos de areia com a entrada aberta na frente
	_sacos(v, 0, 0, w - 1, 0, 1)
	_sacos(v, 0, 0, 0, d - 1, 1)
	_sacos(v, w - 1, 0, w - 1, d - 1, 1)
	_sacos(v, 0, d - 1, w / 2 - 3, d - 1, 1)
	_sacos(v, w / 2 + 2, d - 1, w - 1, d - 1, 1)
	# bloco de concreto em dois andares com parapeito
	v.caixa(Vector3i(3, 1, 3), Vector3i(w - 4, 7, d - 5), concreto)
	v.caixa(Vector3i(5, 8, 4), Vector3i(w - 6, 11, d - 7), concreto.lightened(0.05))
	for x in range(3, w - 3):
		if x % 2 == 0:
			v.por(Vector3i(x, 8, 3), concreto.darkened(0.1))
			v.por(Vector3i(x, 8, d - 5), concreto.darkened(0.1))
	v.caixa(Vector3i(3, 7, 3), Vector3i(w - 4, 7, d - 5), concreto.darkened(0.12))  # laje
	# janelas de fenda e porta blindada
	for x in range(5, w - 5, 3):
		v.caixa(Vector3i(x, 4, d - 5), Vector3i(x + 1, 4, d - 5), pal["janela"])
		v.por(Vector3i(x, 4, d - 4), concreto.darkened(0.2))
		v.caixa(Vector3i(x, 9, d - 7), Vector3i(x + 1, 9, d - 7), Color("#ffd27a"), 1.0)
	v.caixa(Vector3i(w / 2 - 2, 1, d - 5), Vector3i(w / 2 + 1, 4, d - 5), ACO_ESC)
	v.caixa(Vector3i(w / 2 - 2, 5, d - 5), Vector3i(w / 2 + 1, 5, d - 5), cor)
	v.caixa(Vector3i(w / 2 - 2, 1, d - 4), Vector3i(w / 2 + 1, 1, d - 4), concreto.darkened(0.15))
	# radar giratório (fixo no modelo), antena com luz e bandeira
	v.caixa(Vector3i(6, 12, 6), Vector3i(6, 14, 6), ACO)
	for x in range(3, 10):
		for y in range(14, 19):
			if Vector2(x - 6, y - 16).length() <= 2.6:
				v.por(Vector3i(x, y, 7 + absi(x - 6) / 2), Color("#c8ccd0"), 0.0, 0.35)
	v.por(Vector3i(6, 16, 8), cor, 0.6)
	v.caixa(Vector3i(w - 7, 12, 6), Vector3i(w - 7, 21, 6), ACO_ESC)
	v.por(Vector3i(w - 7, 22, 6), Color("#ff3a2a"), 2.5)
	v.caixa(Vector3i(w - 9, 17, 6), Vector3i(w - 5, 17, 6), ACO_ESC)
	EstruturasVoxel._bandeira(v, w / 2, 12, d - 8, cor.lightened(0.1), ACO)
	# postos de vigia nos cantos de trás
	for c in [Vector2i(1, 1), Vector2i(w - 3, 1)]:
		v.caixa(Vector3i(c.x, 1, c.y), Vector3i(c.x + 1, 6, c.y + 1), concreto.darkened(0.05))
		v.caixa(Vector3i(c.x - 1, 7, c.y - 0), Vector3i(c.x + 2, 7, c.y + 2), OLIVA_ESC)


## Caserna de chapa curva (meio cilindro ao longo de X), aberta nas pontas.
static func _caserna(v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color, raio: float) -> void:
	v.caixa(Vector3i(0, 0, 0), Vector3i(w - 1, 0, d - 1), pal["base"])
	var cz := (d - 1) * 0.5
	var chapa := OLIVA.lightened(0.04)
	for x in range(0, w):
		for z in range(0, d):
			var dz := absf(z - cz)
			if dz > raio + 0.5:
				continue
			var alto := int(sqrt(maxf(0.0, raio * raio - dz * dz)) * 1.25)
			for y in range(1, alto + 2):
				var borda := y == alto + 1 or dz > raio - 0.6
				if not borda and x > 0 and x < w - 1:
					continue  # oca por dentro
				var c := chapa.darkened(0.08 * float(x % 2))
				if x == 0 or x == w - 1:
					c = pal["parede"]
				v.por(Vector3i(x, y, z), c)
	# porta e janelas na ponta da frente (+X) e faixa do time no telhado
	v.caixa(Vector3i(w - 1, 1, int(cz) - 1), Vector3i(w - 1, 3, int(cz) + 1), ACO_ESC)
	v.caixa(Vector3i(w - 1, 4, int(cz) - 3), Vector3i(w - 1, 4, int(cz) - 2), pal["janela"])
	v.caixa(Vector3i(w - 1, 4, int(cz) + 2), Vector3i(w - 1, 4, int(cz) + 3), pal["janela"])
	var topo := int(raio * 1.25) + 1
	v.caixa(Vector3i(2, topo, int(cz)), Vector3i(w - 3, topo, int(cz) + 1), cor)
	for x in range(1, w - 1, 3):
		v.caixa(Vector3i(x, 1, d - 1), Vector3i(x, 2, d - 1), pal["janela"])
	_sacos(v, 0, 0, 2, 0, 1, 1)


static func _hangar(v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color) -> void:
	_caserna(v, w, d, pal, cor, 5.5)
	# frente aberta com um míssil no carrinho e listras de aviso no chão
	var cz := (d - 1) * 0.5
	v.esvaziar(Vector3i(w - 1, 1, int(cz) - 3), Vector3i(w - 1, 5, int(cz) + 3))
	v.caixa(Vector3i(3, 1, int(cz)), Vector3i(w - 3, 1, int(cz)), ACO_ESC)
	v.caixa(Vector3i(4, 2, int(cz)), Vector3i(w - 4, 2, int(cz)), Color("#d8dcd0"))
	v.por(Vector3i(w - 3, 2, int(cz)), Color("#c83a2a"))
	for z in range(int(cz) - 3, int(cz) + 4):
		v.por(Vector3i(w - 1, 0, z), Color("#f2c230") if z % 2 == 0 else Color("#1e1e22"))


## Alojamento: duas barracas de lona em "A" com estacas.
static func _alojamento(v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color) -> void:
	v.caixa(Vector3i(0, 0, 0), Vector3i(w - 1, 0, d - 1), Color("#5a5236"))
	var lona := Color("#6a7046")
	for z0 in [0, d / 2]:
		var meia := d / 4
		for k in meia + 1:
			for x in range(0, w):
				var c := lona.darkened(0.06 * float((x + k) % 2))
				v.por(Vector3i(x, 1 + k, z0 + k), c)
				v.por(Vector3i(x, 1 + k, z0 + d / 2 - 1 - k), c)
		v.caixa(Vector3i(w - 1, 1, z0 + 1), Vector3i(w - 1, 1, z0 + d / 2 - 2), Color("#2a2a22"))
		v.caixa(Vector3i(1, meia + 1, z0 + meia - 1), Vector3i(w - 2, meia + 1, z0 + meia), lona.lightened(0.08))
		v.por(Vector3i(w - 1, meia, z0 + meia - 1), cor)


static func _municao(v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color) -> void:
	v.caixa(Vector3i(0, 0, 0), Vector3i(w - 1, 0, d - 1), pal["base"])
	# pilhas de caixas de munição (verde com faixa amarela) e barris
	var caixa := OLIVA_ESC
	for p in [Vector3i(1, 1, 1), Vector3i(4, 1, 1), Vector3i(1, 1, 4), Vector3i(1, 3, 1), Vector3i(4, 3, 1)]:
		v.caixa(p, p + Vector3i(2, 1, 2), caixa.darkened(0.05 * float(p.y)))
		v.caixa(Vector3i(p.x, p.y + 1, p.z + 2), Vector3i(p.x + 2, p.y + 1, p.z + 2), Color("#d8b040"))
	for c in [Vector2i(5, 5), Vector2i(6, 4)]:
		v.caixa(Vector3i(c.x, 1, c.y), Vector3i(c.x, 3, c.y), Color("#4a5a6a"))
		v.por(Vector3i(c.x, 2, c.y), Color("#8a9aaa"))
	v.caixa(Vector3i(4, 5, 1), Vector3i(4, 6, 1), ACO)
	v.caixa(Vector3i(4, 7, 1), Vector3i(6, 7, 1), cor)
	_sacos(v, 0, d - 1, w - 1, d - 1, 1)
	_sacos(v, w - 1, 0, w - 1, d - 2, 1, 1)


## Fábrica de blindados: telhado dentado, chaminé e portão de garagem.
static func _fabrica(v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color) -> void:
	var tijolo := Color("#8a5a42")
	v.caixa(Vector3i(0, 0, 0), Vector3i(w - 1, 0, d - 1), pal["base"])
	v.caixa(Vector3i(0, 1, 0), Vector3i(w - 1, 6, d - 2), tijolo)
	for x in range(0, w, 4):  # telhado em dentes de serra
		for k in 3:
			v.caixa(Vector3i(x + k, 7 + k, 0), Vector3i(x + k, 7 + k, d - 2), ACO.lightened(0.05))
		v.caixa(Vector3i(x + 3, 7, 0), Vector3i(x + 3, 9, d - 2), VIDRO, 0.25, 0.1)
	v.caixa(Vector3i(1, 1, d - 2), Vector3i(w - 2, 4, d - 2), Color("#5a5e5a"))  # portão de enrolar
	for y in range(1, 5):
		v.caixa(Vector3i(1, y, d - 1), Vector3i(w - 2, y, d - 1), Color("#6a6e6a").darkened(0.05 * float(y % 2)))
	v.caixa(Vector3i(1, 5, d - 1), Vector3i(w - 2, 5, d - 1), cor)
	v.caixa(Vector3i(w - 2, 7, 1), Vector3i(w - 1, 14, 2), tijolo.darkened(0.1))  # chaminé
	v.por(Vector3i(w - 2, 15, 1), Color("#ff9a4a"), 1.5)


## Hospital de campanha: barraca branca grande com a cruz verde e bandeira.
static func _hospital(v: VoxelBuilder, w: int, d: int, pal: Dictionary, cor: Color) -> void:
	v.caixa(Vector3i(0, 0, 0), Vector3i(w - 1, 0, d - 1), pal["base"])
	var lona := Color("#e2e2d8")
	var verde := Color("#3aa84a")
	v.caixa(Vector3i(0, 1, 1), Vector3i(w - 1, 3, d - 2), lona)
	for k in 3:
		v.caixa(Vector3i(0, 4 + k, 1 + k), Vector3i(w - 1, 4 + k, d - 2 - k), lona.darkened(0.05 * float(k)))
	v.caixa(Vector3i(w / 2 - 1, 7, 3), Vector3i(w / 2, 7, 4), verde)  # cruz no teto
	v.caixa(Vector3i(w / 2 - 2, 7, 3), Vector3i(w / 2 + 1, 7, 3), verde)
	v.caixa(Vector3i(w / 2 - 1, 2, d - 2), Vector3i(w / 2, 3, d - 2), verde)  # cruz na frente
	v.caixa(Vector3i(w / 2 - 2, 3, d - 2), Vector3i(w / 2 + 1, 3, d - 2), verde)
	v.caixa(Vector3i(1, 1, d - 2), Vector3i(2, 2, d - 2), Color("#2a2a22"))
	v.caixa(Vector3i(w - 2, 1, 0), Vector3i(w - 2, 6, 0), ACO)
	v.caixa(Vector3i(w - 2, 5, 1), Vector3i(w - 2, 6, 2), cor)
