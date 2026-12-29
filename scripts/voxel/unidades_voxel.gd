class_name UnidadesVoxel
extends RefCounted
## Modelos das unidades que não vieram prontos do BeneathTheCrater: humanos,
## goblins novos e máquinas de cerco. Todos recebem a cor do jogador (tabardo,
## bandeira, lona). Mesmo esqueleto do CriaturasVoxel: olha para +Z, "_e" em +X.

const S := 0.1

const MODELOS := ["aldeao", "lanceiro", "arqueiro", "guardiao", "clerigo", "catapulta",
	"goblin_carrinho", "goblin_estilingue", "goblin_bomba", "civil_a", "civil_b",
	"batedor", "cavaleiro", "balao", "sapador", "heroi_humano",
	"goblin_javali", "girocoptero", "goblin_sapador", "chefe_goblin", "barco"]


static func existe(nome: String) -> bool:
	return nome in MODELOS


static func builder(nome: String, cor: Color) -> VoxelBuilder:
	match nome:
		"aldeao": return aldeao(cor)
		"lanceiro": return lanceiro(cor)
		"arqueiro": return arqueiro(cor)
		"guardiao": return guardiao(cor)
		"clerigo": return clerigo(cor)
		"catapulta": return catapulta(cor)
		"goblin_carrinho": return goblin_carrinho(cor)
		"goblin_estilingue": return goblin_estilingue(cor)
		"goblin_bomba": return goblin_bomba(cor)
		"civil_a": return civil(cor, false)
		"civil_b": return civil(cor, true)
		"batedor": return batedor(cor)
		"cavaleiro": return cavaleiro(cor)
		"balao": return balao(cor)
		"sapador": return sapador(cor)
		"heroi_humano": return heroi_humano(cor)
		"goblin_javali": return goblin_javali(cor)
		"girocoptero": return girocoptero(cor)
		"goblin_sapador": return goblin_sapador(cor)
		"chefe_goblin": return chefe_goblin(cor)
		"barco": return barco(cor)
	return null


## Configuração do rig (locomoção, morte) para os modelos daqui.
static func configurar(rig: RigVoxel, nome: String) -> void:
	rig.name = nome
	match nome:
		"catapulta":
			rig.locomocao = RigVoxel.Locomocao.BIPEDE
			rig.estilo_morte = RigVoxel.Morte.DESMORONAR
			rig.velocidade = 0.7
		"guardiao":
			rig.velocidade = 0.9
		"clerigo":
			rig.cor_magia = Color("#ffe9a0")
		"goblin_bomba":
			rig.estilo_morte = RigVoxel.Morte.EXPLODIR
			rig.velocidade = 1.3
		"goblin_carrinho", "goblin_estilingue", "goblin_sapador":
			rig.velocidade = 1.25
		"batedor":
			rig.velocidade = 1.3
		"cavaleiro", "goblin_javali":
			rig.locomocao = RigVoxel.Locomocao.QUADRUPEDE
			rig.velocidade = 1.1
		"balao", "girocoptero":
			rig.locomocao = RigVoxel.Locomocao.FLUTUANTE
			rig.estilo_morte = RigVoxel.Morte.EXPLODIR
		"barco":
			rig.locomocao = RigVoxel.Locomocao.FLUTUANTE
			rig.estilo_morte = RigVoxel.Morte.DESMORONAR
		"heroi_humano", "chefe_goblin":
			rig.velocidade = 1.05
			rig.cor_magia = Color("#ffd870")


# =============================================================================
# HUMANOS
# =============================================================================

## Esqueleto humano: pernas 0-3, tronco 4-10, cabeça 11-15.
static func _humano(v: VoxelBuilder, cor: Color, roupa: Color, pele := CriaturasVoxel.PELE, calca := CriaturasVoxel.CALCA) -> void:
	v.parte("perna_e", Vector3(1.5, 4, 0), "", 0.0)
	v.caixa(Vector3i(0, 0, -1), Vector3i(2, 1, 1), CriaturasVoxel.BOTA)
	v.caixa(Vector3i(0, 2, -1), Vector3i(2, 3, 0), calca)
	v.parte("perna_d", Vector3(-1.5, 4, 0), "", PI)
	v.caixa(Vector3i(-3, 0, -1), Vector3i(-1, 1, 1), CriaturasVoxel.BOTA)
	v.caixa(Vector3i(-3, 2, -1), Vector3i(-1, 3, 0), calca)

	v.parte("tronco", Vector3(0, 4, 0))
	v.caixa(Vector3i(-4, 4, -2), Vector3i(3, 10, 1), roupa)
	# tabardo na cor do jogador, frente e costas
	v.caixa(Vector3i(-2, 4, 2), Vector3i(1, 9, 2), cor)
	v.caixa(Vector3i(-2, 5, -3), Vector3i(1, 9, -3), cor.darkened(0.2))
	v.caixa(Vector3i(-4, 6, -2), Vector3i(3, 6, 2), CriaturasVoxel.COURO_ESC)  # cinto
	v.por(Vector3i(0, 6, 3), CriaturasVoxel.LATAO, 0.0, 0.35)

	v.parte("braco_e", Vector3(4.5, 9.5, -0.5), "tronco")
	v.caixa(Vector3i(4, 5, -1), Vector3i(5, 10, 0), roupa)
	v.caixa(Vector3i(4, 4, -1), Vector3i(5, 4, 0), pele)
	v.parte("braco_d", Vector3(-4.5, 9.5, -0.5), "tronco")
	v.caixa(Vector3i(-6, 5, -1), Vector3i(-5, 10, 0), roupa)
	v.caixa(Vector3i(-6, 4, -1), Vector3i(-5, 4, 0), pele)

	v.parte("cabeca", Vector3(0, 11, 0), "tronco")
	v.caixa(Vector3i(-3, 11, -2), Vector3i(2, 15, 2), pele)
	v.por(Vector3i(-2, 13, 3), CriaturasVoxel.OLHO)
	v.por(Vector3i(1, 13, 3), CriaturasVoxel.OLHO)
	_detalhar_humano(v, cor, roupa, pele)


const CABELOS := [Color("#3a2a1e"), Color("#6a4628"), Color("#c89a58"), Color("#2a2624"), Color("#8a3a1e")]


## Acabamento do corpo humano: rosto, cabelo, gola, punhos, botas e a barra
## do tabardo. Só repinta (ou põe 1 voxel de nariz), então elmos e chapéus
## que vêm depois cobrem o que precisarem.
static func _detalhar_humano(v: VoxelBuilder, cor: Color, roupa: Color, pele: Color) -> void:
	var cabelo: Color = CABELOS[absi(hash(roupa.to_html() + cor.to_html())) % CABELOS.size()]
	v.parte("cabeca")
	# cabelo: nuca, topo e costeletas
	v.caixa(Vector3i(-3, 12, -2), Vector3i(2, 15, -2), cabelo)
	v.caixa(Vector3i(-3, 15, -2), Vector3i(2, 15, 1), cabelo)
	for x in [-3, 2]:
		v.caixa(Vector3i(x, 13, -1), Vector3i(x, 15, 1), cabelo)
	v.caixa(Vector3i(-3, 15, 2), Vector3i(2, 15, 2), cabelo.lightened(0.08))  # franja
	# sobrancelhas, nariz e boca
	v.pintar(Vector3i(-2, 14, 2), cabelo.darkened(0.2))
	v.pintar(Vector3i(1, 14, 2), cabelo.darkened(0.2))
	v.caixa(Vector3i(-1, 12, 3), Vector3i(0, 12, 3), pele.darkened(0.1))
	v.pintar(Vector3i(-1, 11, 2), pele.darkened(0.35))
	v.pintar(Vector3i(0, 11, 2), pele.darkened(0.35))
	v.pintar(Vector3i(-3, 12, 2), pele.lerp(Color("#e07a6a"), 0.25))  # bochechas
	v.pintar(Vector3i(2, 12, 2), pele.lerp(Color("#e07a6a"), 0.25))
	# tronco: gola, barra e emblema do tabardo
	v.parte("tronco")
	v.caixa(Vector3i(-2, 10, -1), Vector3i(1, 10, 1), roupa.lightened(0.18))
	v.caixa(Vector3i(-2, 4, 2), Vector3i(1, 4, 2), cor.darkened(0.32))
	v.pintar(Vector3i(-1, 8, 2), cor.lightened(0.35))
	v.pintar(Vector3i(0, 8, 2), cor.lightened(0.35))
	v.pintar(Vector3i(-1, 7, 2), cor.lightened(0.2))
	v.pintar(Vector3i(0, 7, 2), cor.lightened(0.2))
	# braços: ombro claro e punho escuro
	for nome: String in ["braco_e", "braco_d"]:
		v.parte(nome)
		var x0 := 4 if nome == "braco_e" else -6
		v.caixa(Vector3i(x0, 10, -1), Vector3i(x0 + 1, 10, 0), roupa.lightened(0.12))
		v.caixa(Vector3i(x0, 5, -1), Vector3i(x0 + 1, 5, 0), roupa.darkened(0.22))
	# botas: sola escura e cano dobrado
	for nome: String in ["perna_e", "perna_d"]:
		v.parte(nome)
		var x0 := 0 if nome == "perna_e" else -3
		v.caixa(Vector3i(x0, 0, -1), Vector3i(x0 + 2, 0, 1), CriaturasVoxel.BOTA.darkened(0.35))
		v.caixa(Vector3i(x0, 1, -1), Vector3i(x0 + 2, 1, 0), CriaturasVoxel.BOTA.lightened(0.12))


## Elmo simples de metal com nasal.
static func _elmo(v: VoxelBuilder, metal := CriaturasVoxel.METAL) -> void:
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 15, -2), Vector3i(2, 16, 2), metal)
	v.caixa(Vector3i(-3, 13, -2), Vector3i(-3, 15, 1), metal)
	v.caixa(Vector3i(2, 13, -2), Vector3i(2, 15, 1), metal)
	v.caixa(Vector3i(-3, 13, -2), Vector3i(2, 15, -2), metal)
	v.caixa(Vector3i(-1, 12, 3), Vector3i(0, 15, 3), metal)


## Aldeão com carrinho de mão: coleta ouro.
static func aldeao(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_humano(v, cor, Color("#7a6248"))
	v.parte("cabeca")
	v.caixa(Vector3i(-4, 15, -3), Vector3i(3, 15, 3), Color("#c9a85a"))  # chapéu de palha
	v.caixa(Vector3i(-2, 16, -1), Vector3i(1, 17, 1), Color("#b8974a"))
	# carrinho à frente (fica parado em relação ao corpo)
	v.parte("carrinho", Vector3(0, 3, 7), "")
	v.caixa(Vector3i(-4, 3, 6), Vector3i(3, 3, 12), CriaturasVoxel.MADEIRA)
	v.caixa(Vector3i(-4, 4, 6), Vector3i(-4, 6, 12), CriaturasVoxel.MADEIRA)
	v.caixa(Vector3i(3, 4, 6), Vector3i(3, 6, 12), CriaturasVoxel.MADEIRA)
	v.caixa(Vector3i(-4, 4, 12), Vector3i(3, 6, 12), CriaturasVoxel.MADEIRA)
	v.caixa(Vector3i(-1, 0, 11), Vector3i(0, 2, 13), Color("#3a2a20"))  # roda
	v.caixa(Vector3i(-5, 5, 3), Vector3i(-5, 5, 6), CriaturasVoxel.MADEIRA)  # cabos
	v.caixa(Vector3i(4, 5, 3), Vector3i(4, 5, 6), CriaturasVoxel.MADEIRA)
	v.parte("braco_e")
	v.caixa(Vector3i(4, 4, 1), Vector3i(5, 4, 3), CriaturasVoxel.PELE)
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 4, 1), Vector3i(-5, 4, 3), CriaturasVoxel.PELE)
	return v


static func lanceiro(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_humano(v, cor, Color("#5a5048"))
	_elmo(v)
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 4, -6), Vector3i(-6, 4, 12), CriaturasVoxel.MADEIRA)  # lança longa
	v.caixa(Vector3i(-6, 4, 13), Vector3i(-6, 4, 15), CriaturasVoxel.METAL, 0.0, 0.3)
	v.caixa(Vector3i(-7, 4, 13), Vector3i(-5, 4, 13), CriaturasVoxel.METAL, 0.0, 0.3)
	v.parte("braco_e")
	v.caixa(Vector3i(6, 3, -2), Vector3i(6, 8, 2), CriaturasVoxel.MADEIRA)  # escudinho
	v.caixa(Vector3i(7, 4, -1), Vector3i(7, 7, 1), cor)
	return v


static func arqueiro(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_humano(v, cor, Color("#3f5a3a"), CriaturasVoxel.PELE, Color("#4a4035"))
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 15, -3), Vector3i(2, 16, 2), Color("#3f5a3a"))  # capuz
	v.caixa(Vector3i(-3, 12, -3), Vector3i(2, 15, -3), Color("#3f5a3a"))
	v.por(Vector3i(-1, 17, -2), cor)  # pena
	v.por(Vector3i(-1, 18, -3), cor)
	v.parte("tronco")
	v.caixa(Vector3i(1, 6, -5), Vector3i(2, 12, -4), CriaturasVoxel.COURO)  # aljava
	v.caixa(Vector3i(1, 13, -5), Vector3i(2, 13, -4), Color("#e8e0d0"))
	# arco na mão esquerda (o braço sobe no disparo)
	v.parte("braco_e")
	v.caixa(Vector3i(5, 4, 1), Vector3i(5, 4, 1), CriaturasVoxel.MADEIRA)
	v.linha(Vector3(5.5, 4.5, 1.5), Vector3(5.5, 10.5, 3.5), CriaturasVoxel.MADEIRA)
	v.linha(Vector3(5.5, 4.5, 1.5), Vector3(5.5, -1.5, 3.5), CriaturasVoxel.MADEIRA)
	return v


static func guardiao(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var aco := Color("#8a929c")
	_humano(v, cor, aco, CriaturasVoxel.PELE, CriaturasVoxel.METAL_ESC)
	v.parte("tronco")
	v.caixa(Vector3i(-5, 9, -2), Vector3i(4, 10, 1), aco.lightened(0.1))  # ombreiras
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 11, -2), Vector3i(2, 16, 2), aco)  # elmo fechado
	v.caixa(Vector3i(-2, 13, 3), Vector3i(1, 13, 3), CriaturasVoxel.OLHO)
	v.caixa(Vector3i(-1, 17, -1), Vector3i(0, 18, 1), cor)  # crista
	v.caixa(Vector3i(-1, 12, 3), Vector3i(0, 12, 3), aco.lightened(0.15))  # viseira
	v.caixa(Vector3i(-3, 16, -2), Vector3i(2, 16, 2), aco.lightened(0.12))
	for x in [-3, 2]:
		v.por(Vector3i(x, 14, 3), CriaturasVoxel.LATAO, 0.0, 0.35)  # rebites
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 4, 1), Vector3i(-6, 4, 9), aco.lightened(0.2), 0.0, 0.3)  # espada
	v.caixa(Vector3i(-7, 4, 1), Vector3i(-5, 4, 1), CriaturasVoxel.LATAO)
	v.parte("braco_e")
	v.caixa(Vector3i(6, 2, -2), Vector3i(7, 10, 3), aco)  # escudão
	v.caixa(Vector3i(8, 3, -1), Vector3i(8, 9, 2), cor)
	v.caixa(Vector3i(8, 6, 0), Vector3i(8, 6, 1), CriaturasVoxel.OURO, 0.2)
	return v


static func clerigo(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var manto := Color("#e8e0cc")
	_humano(v, cor, manto, CriaturasVoxel.PELE, manto)
	v.parte("tronco")
	v.caixa(Vector3i(-4, 2, -2), Vector3i(3, 4, 2), manto)  # saia do manto
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 15, -3), Vector3i(2, 16, 2), manto)
	v.caixa(Vector3i(-3, 11, -3), Vector3i(2, 15, -3), manto)
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 4, 1), Vector3i(-6, 4, 1), CriaturasVoxel.MADEIRA)
	v.caixa(Vector3i(-6, 0, 1), Vector3i(-6, 15, 1), CriaturasVoxel.MADEIRA)  # cajado
	v.parte("foco", Vector3(-5.5, 16.5, 1.5), "braco_d")
	v.esfera(Vector3(-5.5, 17.0, 1.5), 1.4, Color("#ffe9a0"), 2.5, 0.2)
	v.caixa(Vector3i(-6, 18, 1), Vector3i(-6, 19, 1), CriaturasVoxel.OURO, 1.0)
	return v


## Catapulta: base com rodas (corpo) e o braço que arremessa (braco_d).
static func catapulta(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var mad := Color("#6b4a32")
	var mad_esc := Color("#4a3426")
	v.parte("corpo")
	v.caixa(Vector3i(-6, 2, -8), Vector3i(5, 3, 8), mad)
	for z in [-7, 6]:
		for x in [-8, 6]:
			v.caixa(Vector3i(x, 0, z - 1), Vector3i(x + 1, 3, z + 2), Color("#3a2a20"))
			v.caixa(Vector3i(x, 1, z), Vector3i(x + 1, 2, z + 1), CriaturasVoxel.METAL)
	v.caixa(Vector3i(-6, 4, -1), Vector3i(-5, 9, 0), mad_esc)  # cavaletes
	v.caixa(Vector3i(4, 4, -1), Vector3i(5, 9, 0), mad_esc)
	v.caixa(Vector3i(-6, 9, -1), Vector3i(5, 9, 0), mad_esc)
	v.caixa(Vector3i(-2, 4, 5), Vector3i(1, 6, 7), Color("#7a7468"))  # contrapeso de pedras
	v.caixa(Vector3i(-6, 4, -8), Vector3i(-6, 7, -8), mad_esc)  # mastro da bandeira
	v.caixa(Vector3i(-6, 8, -8), Vector3i(-6, 11, -8), mad_esc)
	v.caixa(Vector3i(-6, 9, -11), Vector3i(-6, 11, -9), cor)
	v.parte("braco_d", Vector3(0, 9.5, -0.5), "corpo")
	v.caixa(Vector3i(-1, 9, -10), Vector3i(0, 10, 2), mad)
	v.caixa(Vector3i(-2, 10, -12), Vector3i(1, 11, -9), mad_esc)  # concha
	v.caixa(Vector3i(-1, 11, -11), Vector3i(0, 11, -10), Color("#8a8478"))
	return v


## Morador: roupa simples com um detalhe na cor do dono.
static func civil(cor: Color, vestido: bool) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var roupa := Color("#b88a5a") if not vestido else Color("#8a6aa8")
	_humano(v, cor, roupa, CriaturasVoxel.PELE, Color("#5a4a3a") if not vestido else roupa)
	v.parte("cabeca")
	var cabelo := Color("#4a3020") if not vestido else Color("#d8b050")
	v.caixa(Vector3i(-3, 15, -3), Vector3i(2, 15, 2), cabelo)
	v.caixa(Vector3i(-3, 12, -3), Vector3i(2, 14, -3), cabelo)
	if vestido:
		v.parte("tronco")
		v.caixa(Vector3i(-4, 2, -2), Vector3i(3, 4, 2), roupa)
	v.parte("tronco")
	v.caixa(Vector3i(-1, 8, 2), Vector3i(0, 9, 2), cor)  # lenço
	return v


# =============================================================================
# GOBLINS
# =============================================================================

## Goblin empurrando um carrinho de mina.
static func goblin_carrinho(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	CriaturasVoxel._goblin(v, Color("#7d9a5a"), cor.darkened(0.35))
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 13, -2), Vector3i(2, 14, 1), Color("#5a4a3a"))
	v.por(Vector3i(0, 14, 2), Color("#ffd23f"), 2.0)  # lanterna de mineiro
	v.parte("carrinho", Vector3(0, 2, 7), "")
	var ferro := Color("#5a5e64")
	v.caixa(Vector3i(-4, 2, 5), Vector3i(3, 2, 11), ferro)
	v.caixa(Vector3i(-4, 3, 5), Vector3i(-4, 6, 11), ferro)
	v.caixa(Vector3i(3, 3, 5), Vector3i(3, 6, 11), ferro)
	v.caixa(Vector3i(-4, 3, 11), Vector3i(3, 6, 11), ferro)
	v.caixa(Vector3i(-4, 3, 5), Vector3i(3, 6, 5), ferro)
	v.caixa(Vector3i(-4, 6, 7), Vector3i(3, 6, 8), cor)
	for z in [6, 10]:
		v.caixa(Vector3i(-5, 0, z), Vector3i(-5, 1, z), Color("#2a2a2e"))
		v.caixa(Vector3i(4, 0, z), Vector3i(4, 1, z), Color("#2a2a2e"))
	return v


static func goblin_estilingue(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	CriaturasVoxel._goblin(v, Color("#8aa55a"), cor.darkened(0.3))
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 13, -2), Vector3i(2, 13, 1), cor)  # bandana
	v.caixa(Vector3i(-4, 12, -3), Vector3i(-4, 12, -3), cor)
	v.parte("braco_e")
	v.caixa(Vector3i(4, 4, 1), Vector3i(4, 4, 2), CriaturasVoxel.MADEIRA)
	v.caixa(Vector3i(4, 5, 2), Vector3i(4, 6, 2), CriaturasVoxel.MADEIRA)
	v.caixa(Vector3i(4, 6, 1), Vector3i(4, 7, 1), CriaturasVoxel.MADEIRA)
	v.caixa(Vector3i(4, 6, 3), Vector3i(4, 7, 3), CriaturasVoxel.MADEIRA)
	v.parte("tronco")
	v.caixa(Vector3i(-3, 4, -3), Vector3i(0, 6, -3), CriaturasVoxel.COURO)  # bolsa de pedras
	return v


## Goblin com um barril de pólvora nas costas e pavio aceso.
static func goblin_bomba(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	CriaturasVoxel._goblin(v, Color("#9aa55a"), Color("#4a3a2e"))
	v.parte("tronco")
	v.caixa(Vector3i(-3, 4, -6), Vector3i(2, 11, -3), Color("#6b4a2a"))
	v.caixa(Vector3i(-3, 6, -6), Vector3i(2, 6, -3), CriaturasVoxel.METAL_ESC)
	v.caixa(Vector3i(-3, 9, -6), Vector3i(2, 9, -3), CriaturasVoxel.METAL_ESC)
	v.caixa(Vector3i(-1, 7, -7), Vector3i(0, 8, -7), cor)
	v.caixa(Vector3i(0, 12, -5), Vector3i(0, 13, -5), Color("#3a3a3a"))
	v.por(Vector3i(0, 14, -5), Color("#ffb02e"), 3.0)
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 13, -2), Vector3i(2, 13, 2), Color("#5a4a3a"))
	v.caixa_espelho(Vector3i(-3, 12, 3), Vector3i(-2, 12, 3), METAL_OCULOS)
	return v


const METAL_OCULOS := Color("#9ab8c8")


# =============================================================================
# EXTRAS: batedores, cavalaria, voadores, sapadores e heróis
# =============================================================================

## Quatro patas retas (passo de trote: diagonais juntas). Partes pata_0..3.
static func _quatro_patas(v: VoxelBuilder, altura: int, x: int, zs: Array, cor: Color, casco: Color) -> void:
	for i in zs.size():
		for lado in [1, -1]:
			var idx: int = i * 2 + (0 if lado == 1 else 1)
			var fase := 0.0 if (i + (0 if lado == 1 else 1)) % 2 == 0 else PI
			var z: int = zs[i]
			var xx: int = x if lado == 1 else -x - 1
			v.parte("pata_%d" % idx, Vector3(xx + 0.5, altura, z + 0.5), "corpo", fase)
			v.caixa(Vector3i(xx, 1, z), Vector3i(xx + 1, altura, z + 1), cor)
			v.caixa(Vector3i(xx, 0, z), Vector3i(xx + 1, 0, z + 1), casco)


## Cavaleiro montado (só tronco para cima), preso ao "corpo" da montaria.
static func _montador(v: VoxelBuilder, base_y: int, cor: Color, roupa: Color, pele: Color) -> void:
	v.parte("tronco", Vector3(0, base_y, 0), "corpo")
	v.caixa(Vector3i(-3, base_y, -2), Vector3i(2, base_y + 5, 1), roupa)
	v.caixa(Vector3i(-2, base_y, 2), Vector3i(1, base_y + 4, 2), cor)
	v.caixa(Vector3i(-4, base_y - 2, -1), Vector3i(-4, base_y, 1), roupa)  # pernas abertas
	v.caixa(Vector3i(3, base_y - 2, -1), Vector3i(3, base_y, 1), roupa)
	v.parte("braco_e", Vector3(3.5, base_y + 4.5, -0.5), "tronco")
	v.caixa(Vector3i(3, base_y + 1, -1), Vector3i(4, base_y + 5, 0), roupa)
	v.parte("braco_d", Vector3(-3.5, base_y + 4.5, -0.5), "tronco")
	v.caixa(Vector3i(-5, base_y + 1, -1), Vector3i(-4, base_y + 5, 0), roupa)
	v.caixa(Vector3i(-5, base_y, -1), Vector3i(-4, base_y, 0), pele)
	v.parte("cabeca", Vector3(0, base_y + 6, 0), "tronco")
	v.caixa(Vector3i(-2, base_y + 6, -2), Vector3i(1, base_y + 9, 1), pele)
	v.por(Vector3i(-1, base_y + 8, 2), CriaturasVoxel.OLHO)
	v.por(Vector3i(0, base_y + 8, 2), CriaturasVoxel.OLHO)


## Batedor: capa verde com capuz, adaga curta e uma luneta no cinto.
static func batedor(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var capa := Color("#3d5a3a")
	_humano(v, cor, Color("#6a5a3e"), CriaturasVoxel.PELE, Color("#4a4035"))
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 15, -3), Vector3i(2, 16, 2), capa)
	v.caixa(Vector3i(-3, 11, -3), Vector3i(2, 15, -3), capa)
	v.caixa(Vector3i(-1, 17, -2), Vector3i(0, 17, -1), capa)
	v.parte("tronco")
	v.caixa(Vector3i(-4, 3, -4), Vector3i(3, 10, -3), capa)  # capa nas costas
	v.caixa(Vector3i(2, 5, 2), Vector3i(3, 5, 4), CriaturasVoxel.LATAO, 0.0, 0.3)  # luneta
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 4, 1), Vector3i(-6, 4, 5), Color("#c8ccd2"), 0.0, 0.3)
	v.por(Vector3i(-6, 4, 0), CriaturasVoxel.COURO_ESC)
	return v


## Cavaleiro: cavalo marrom com manta na cor do dono e cavaleiro de lança.
static func cavaleiro(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var pelo := Color("#7a5236")
	var crina := Color("#2e2018")
	var aco := Color("#8a929c")
	v.parte("corpo", Vector3(0, 8, 0))
	v.caixa(Vector3i(-3, 6, -7), Vector3i(2, 10, 6), pelo)
	v.caixa(Vector3i(-4, 8, -4), Vector3i(3, 10, 3), cor)  # manta
	v.caixa(Vector3i(-4, 7, -4), Vector3i(3, 7, 3), cor.darkened(0.3))
	v.caixa(Vector3i(-1, 9, -10), Vector3i(0, 10, -8), crina)  # rabo
	v.caixa(Vector3i(-1, 5, -11), Vector3i(0, 8, -10), crina)
	v.parte("cabeca_cavalo", Vector3(0, 10, 6), "corpo")
	v.caixa(Vector3i(-2, 10, 5), Vector3i(1, 14, 8), pelo)  # pescoço
	v.caixa(Vector3i(-2, 13, 8), Vector3i(1, 15, 12), pelo)  # cabeça
	v.caixa(Vector3i(-1, 15, 6), Vector3i(0, 15, 9), crina)
	v.caixa(Vector3i(-1, 14, 5), Vector3i(0, 14, 5), crina)
	v.por(Vector3i(-2, 15, 10), CriaturasVoxel.OLHO)
	v.por(Vector3i(1, 15, 10), CriaturasVoxel.OLHO)
	v.caixa(Vector3i(-2, 16, 7), Vector3i(-2, 16, 7), pelo)
	v.caixa(Vector3i(1, 16, 7), Vector3i(1, 16, 7), pelo)
	v.caixa(Vector3i(-2, 13, 12), Vector3i(1, 13, 12), crina.lightened(0.2))
	_quatro_patas(v, 6, 1, [-6, 4], pelo.darkened(0.15), crina)
	_montador(v, 11, cor, aco, CriaturasVoxel.PELE)
	v.parte("cabeca")
	v.caixa(Vector3i(-2, 17, -2), Vector3i(1, 20, 1), aco)  # elmo
	v.caixa(Vector3i(-2, 19, 2), Vector3i(1, 19, 2), CriaturasVoxel.OLHO)
	v.caixa(Vector3i(0, 21, -1), Vector3i(0, 22, 0), cor)
	v.parte("braco_d")
	v.caixa(Vector3i(-5, 12, -4), Vector3i(-5, 12, 14), CriaturasVoxel.MADEIRA)  # lança de justa
	v.caixa(Vector3i(-5, 12, 15), Vector3i(-5, 12, 17), aco.lightened(0.2), 0.0, 0.3)
	v.caixa(Vector3i(-6, 11, 3), Vector3i(-4, 13, 3), aco)
	v.parte("braco_e")
	v.caixa(Vector3i(5, 10, -2), Vector3i(5, 15, 2), aco)  # escudo
	v.caixa(Vector3i(6, 11, -1), Vector3i(6, 14, 1), cor)
	return v


## Balonista: cesto de vime com um arqueiro, balão listrado na cor do dono.
static func balao(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var vime := Color("#a8804a")
	v.parte("corpo", Vector3(0, 4, 0))
	v.caixa(Vector3i(-4, 0, -4), Vector3i(3, 5, 3), vime)
	v.esvaziar(Vector3i(-3, 2, -3), Vector3i(2, 5, 2))
	v.caixa(Vector3i(-4, 5, -4), Vector3i(3, 5, 3), vime.darkened(0.25))
	v.esvaziar(Vector3i(-3, 5, -3), Vector3i(2, 5, 2))
	for c in [Vector3i(-4, 6, -4), Vector3i(3, 6, -4), Vector3i(-4, 6, 3), Vector3i(3, 6, 3)]:
		v.linha(Vector3(c), Vector3(c.x * 1.6, 15, c.z * 1.6), Color("#5a4a3a"))
	v.parte("tronco", Vector3(0, 4, 0), "corpo")
	v.caixa(Vector3i(-2, 3, -1), Vector3i(1, 8, 1), Color("#3f5a3a"))
	v.caixa(Vector3i(-2, 9, -1), Vector3i(1, 11, 1), CriaturasVoxel.PELE)
	v.por(Vector3i(-1, 10, 2), CriaturasVoxel.OLHO)
	v.por(Vector3i(0, 10, 2), CriaturasVoxel.OLHO)
	v.caixa(Vector3i(-2, 12, -1), Vector3i(1, 12, 1), Color("#5a3a26"))
	v.parte("braco_e", Vector3(2.5, 8, 0), "tronco")
	v.caixa(Vector3i(2, 6, 0), Vector3i(2, 8, 2), Color("#3f5a3a"))
	v.linha(Vector3(2.5, 4, 3), Vector3(2.5, 11, 3), CriaturasVoxel.MADEIRA)
	v.parte("envelope", Vector3(0, 22, 0), "corpo")
	for y in range(15, 31):
		var r := sin(clampf((y - 13.0) / 18.0, 0.0, 1.0) * PI) * 8.0 + 1.0
		var faixa := cor if (y / 3) % 2 == 0 else Color("#efe6d2")
		for x in range(-9, 10):
			for z in range(-9, 10):
				var d := sqrt(x * x + z * z)
				if d <= r and d > r - 1.5:
					v.por(Vector3i(x, y, z), faixa)
	v.caixa(Vector3i(-4, 31, -4), Vector3i(3, 31, 3), cor.darkened(0.3))
	v.por(Vector3i(0, 14, 0), Color("#ffb02e"), 3.0)  # chama do queimador
	return v


## Barco: casco de tábuas, bancos, mastro e vela listrada na cor do dono.
static func barco(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var mad := Color("#7a5634")
	var mad_esc := Color("#553a24")
	v.parte("corpo", Vector3(0, 2, 0))
	for z in range(-10, 11):
		var k := absf(z) / 10.0
		var meia := roundi(4.5 - k * k * 4.0)
		for x in range(-meia, meia + 1):
			v.por(Vector3i(x, 0, z), mad_esc)
		var alto := 3 if absi(z) < 9 else 4
		for y in range(1, alto + 1):
			var c := mad if y % 2 == 1 else mad_esc
			v.por(Vector3i(-meia, y, z), c)
			v.por(Vector3i(meia, y, z), c)
		if absi(z) >= 9:
			for x in range(-meia, meia + 1):
				for y in range(1, alto + 1):
					v.por(Vector3i(x, y, z), mad)
	v.caixa(Vector3i(-4, 3, -1), Vector3i(4, 3, -1), cor.darkened(0.15))  # faixa no casco
	for z in [-5, 3, 6]:
		v.caixa(Vector3i(-3, 2, z), Vector3i(3, 2, z), mad.lightened(0.12))
	v.por(Vector3i(0, 5, 10), Color("#d4a94a"), 0.6)  # figura de proa
	v.por(Vector3i(0, 4, -10), Color("#ffd23f"), 2.5)  # lanterna da popa
	v.parte("mastro", Vector3(0, 3, 0), "corpo")
	v.caixa(Vector3i(0, 1, 0), Vector3i(0, 19, 0), mad_esc)
	v.caixa(Vector3i(-6, 17, 1), Vector3i(6, 17, 1), mad)
	for y in range(7, 17):
		var larg := 5 if y > 9 else 4
		for x in range(-larg, larg + 1):
			v.por(Vector3i(x, y, 1), cor if (y / 2) % 2 == 0 else Color("#efe6d2"))
	v.por(Vector3i(0, 20, 0), cor, 0.5)
	return v


## Sapador: capacete com lampião, picareta e mochila de pólvora.
static func sapador(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	_humano(v, cor, Color("#6a5040"), CriaturasVoxel.PELE, Color("#4a3a30"))
	v.parte("cabeca")
	v.caixa(Vector3i(-4, 15, -3), Vector3i(3, 16, 3), Color("#7a6a48"))
	v.por(Vector3i(0, 16, 4), Color("#ffd23f"), 2.5)
	v.parte("tronco")
	v.caixa(Vector3i(-3, 5, -5), Vector3i(2, 10, -3), CriaturasVoxel.COURO)
	v.caixa(Vector3i(-1, 11, -4), Vector3i(0, 11, -4), Color("#3a3a3a"))
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 4, -2), Vector3i(-6, 4, 7), CriaturasVoxel.MADEIRA)  # picareta
	v.caixa(Vector3i(-6, 1, 7), Vector3i(-6, 7, 7), CriaturasVoxel.METAL, 0.0, 0.3)
	v.por(Vector3i(-6, 0, 8), CriaturasVoxel.METAL)
	v.por(Vector3i(-6, 8, 8), CriaturasVoxel.METAL)
	return v


## Comandante Real: armadura dourada, capa na cor do dono e espadão.
static func heroi_humano(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var aco := Color("#b8bcc4")
	_humano(v, cor, aco, CriaturasVoxel.PELE, CriaturasVoxel.METAL_ESC)
	v.parte("tronco")
	v.caixa(Vector3i(-5, 9, -2), Vector3i(4, 10, 1), CriaturasVoxel.OURO, 0.3, 0.3)  # ombreiras
	v.caixa(Vector3i(-4, 1, -4), Vector3i(3, 10, -3), cor)  # capa longa
	v.caixa(Vector3i(-4, 0, -4), Vector3i(3, 0, -4), cor.darkened(0.3))
	v.caixa(Vector3i(-1, 7, 3), Vector3i(0, 8, 3), CriaturasVoxel.OURO, 0.6)
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 11, -2), Vector3i(2, 16, 2), aco)
	v.caixa(Vector3i(-2, 13, 3), Vector3i(1, 13, 3), CriaturasVoxel.OLHO)
	for x in [-3, -1, 1]:  # coroa
		v.caixa(Vector3i(x, 17, -2), Vector3i(x + 1, 18, -2), CriaturasVoxel.OURO, 0.5)
		v.caixa(Vector3i(x, 17, 2), Vector3i(x + 1, 18, 2), CriaturasVoxel.OURO, 0.5)
	v.caixa(Vector3i(-3, 17, -2), Vector3i(2, 17, 2), CriaturasVoxel.OURO, 0.5)
	v.esvaziar(Vector3i(-2, 17, -1), Vector3i(1, 17, 1))
	v.parte("braco_d")
	v.caixa(Vector3i(-6, 4, 1), Vector3i(-6, 5, 13), aco.lightened(0.25), 0.2, 0.25)  # espadão
	v.caixa(Vector3i(-8, 4, 1), Vector3i(-4, 4, 1), CriaturasVoxel.OURO)
	v.parte("braco_e")
	v.caixa(Vector3i(6, 2, -2), Vector3i(7, 10, 3), aco)
	v.caixa(Vector3i(8, 3, -1), Vector3i(8, 9, 2), cor)
	v.caixa(Vector3i(8, 5, 0), Vector3i(8, 7, 1), CriaturasVoxel.OURO, 0.4)
	return v


## Goblin montado num javali de presas grandes.
static func goblin_javali(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var pelo := Color("#5a4232")
	var pelo_esc := Color("#3a2a22")
	v.parte("corpo", Vector3(0, 6, 0))
	v.elipsoide(Vector3(0, 6.5, 0), Vector3(3.5, 3.0, 6.5), pelo)
	for z in range(-5, 5):
		v.por(Vector3i(0, 10, z), pelo_esc)  # cerda
		v.por(Vector3i(-1, 10, z), pelo_esc)
	v.caixa(Vector3i(-3, 9, -3), Vector3i(2, 9, 2), cor)  # sela
	v.parte("cabeca_javali", Vector3(0, 6, 6), "corpo")
	v.caixa(Vector3i(-3, 4, 5), Vector3i(2, 8, 9), pelo)
	v.caixa(Vector3i(-2, 4, 10), Vector3i(1, 6, 11), Color("#c89a8a"))  # focinho
	v.linha(Vector3(-3, 5, 9), Vector3(-4, 8, 11), CriaturasVoxel.OSSO)  # presas
	v.linha(Vector3(2, 5, 9), Vector3(3, 8, 11), CriaturasVoxel.OSSO)
	v.por(Vector3i(-2, 7, 9), Color("#ff3a2a"), 1.5)
	v.por(Vector3i(1, 7, 9), Color("#ff3a2a"), 1.5)
	v.caixa(Vector3i(-3, 9, 6), Vector3i(-3, 9, 6), pelo_esc)
	v.caixa(Vector3i(2, 9, 6), Vector3i(2, 9, 6), pelo_esc)
	_quatro_patas(v, 4, 1, [-4, 3], pelo_esc, Color("#2a2220"))
	var pele := Color("#7d9a5a")
	_montador(v, 10, cor, cor.darkened(0.35), pele)
	v.parte("cabeca")
	v.caixa(Vector3i(2, 18, 0), Vector3i(4, 18, 0), pele)  # orelhas de goblin
	v.caixa(Vector3i(-5, 18, 0), Vector3i(-3, 18, 0), pele)
	v.por(Vector3i(-1, 18, 2), Color("#ffd23f"), 1.5)
	v.por(Vector3i(0, 18, 2), Color("#ffd23f"), 1.5)
	v.caixa(Vector3i(-2, 20, -2), Vector3i(1, 20, 1), Color("#5a5e64"))  # panela de elmo
	v.parte("braco_d")
	v.caixa(Vector3i(-5, 11, 0), Vector3i(-5, 11, 7), CriaturasVoxel.MADEIRA)  # porrete com pregos
	v.caixa(Vector3i(-6, 10, 7), Vector3i(-4, 12, 9), CriaturasVoxel.MADEIRA.lightened(0.1))
	v.por(Vector3i(-7, 11, 8), CriaturasVoxel.METAL)
	v.por(Vector3i(-3, 11, 8), CriaturasVoxel.METAL)
	return v


## Girocóptero: barril de sucata com hélice girando e um goblin de óculos.
static func girocoptero(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	var lata := Color("#6a6e74")
	v.parte("corpo", Vector3(0, 4, 0))
	v.caixa(Vector3i(-3, 2, -5), Vector3i(2, 6, 4), lata)
	v.caixa(Vector3i(-3, 2, -1), Vector3i(2, 6, 0), cor)
	v.caixa(Vector3i(-1, 3, -10), Vector3i(0, 4, -6), lata.darkened(0.2))  # rabo
	v.caixa(Vector3i(-1, 4, -11), Vector3i(0, 7, -10), cor)
	v.caixa(Vector3i(-2, 1, 3), Vector3i(1, 1, 5), Color("#3a3a3a"))
	v.caixa(Vector3i(-1, 0, -2), Vector3i(0, 1, 1), CriaturasVoxel.MADEIRA)  # bomba pendurada
	v.por(Vector3i(0, 0, 2), Color("#2a2a2e"))
	v.parte("tronco", Vector3(0, 6, 1), "corpo")
	var pele := Color("#8aa55a")
	v.caixa(Vector3i(-2, 7, 0), Vector3i(1, 8, 2), cor.darkened(0.3))
	v.caixa(Vector3i(-2, 9, 0), Vector3i(1, 11, 2), pele)
	v.caixa_espelho(Vector3i(-2, 10, 3), Vector3i(-1, 10, 3), METAL_OCULOS)
	v.caixa(Vector3i(2, 10, 1), Vector3i(4, 10, 1), pele)
	v.caixa(Vector3i(-5, 10, 1), Vector3i(-3, 10, 1), pele)
	v.caixa(Vector3i(-1, 6, 1), Vector3i(0, 12, 1), Color("#3a3a3a"))  # mastro
	v.parte("helice", Vector3(0, 13, 1), "corpo")
	v.caixa(Vector3i(-9, 13, 1), Vector3i(8, 13, 1), CriaturasVoxel.MADEIRA)
	v.caixa(Vector3i(-1, 13, -8), Vector3i(0, 13, 10), CriaturasVoxel.MADEIRA)
	v.caixa(Vector3i(-1, 14, 0), Vector3i(0, 14, 1), CriaturasVoxel.METAL)
	return v


## Goblin cavador: pá maior que ele e um capacete de panela com vela.
static func goblin_sapador(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	CriaturasVoxel._goblin(v, Color("#6d8a4a"), Color("#5a4a3a"))
	v.parte("cabeca")
	v.caixa(Vector3i(-3, 13, -2), Vector3i(2, 14, 2), Color("#5a5e64"))
	v.por(Vector3i(0, 15, 0), Color("#ffe9a0"))
	v.por(Vector3i(0, 16, 0), Color("#ffb02e"), 3.0)
	v.parte("tronco")
	v.caixa(Vector3i(-2, 5, -3), Vector3i(1, 7, -3), cor)
	v.parte("braco_d")
	v.caixa(Vector3i(-5, 4, -3), Vector3i(-5, 4, 5), CriaturasVoxel.MADEIRA)
	v.caixa(Vector3i(-6, 3, 6), Vector3i(-4, 5, 8), CriaturasVoxel.METAL, 0.0, 0.3)
	return v


## Chefão Goblin: grandalhão com coroa de sucata, cutelo e capa de saco.
static func chefe_goblin(cor: Color) -> VoxelBuilder:
	var v := VoxelBuilder.new(S)
	CriaturasVoxel._goblin(v, Color("#6a9a4a"), cor.darkened(0.25))
	v.parte("tronco")
	v.caixa(Vector3i(-4, 4, -2), Vector3i(3, 9, 2), cor.darkened(0.25))  # peitoral largo
	v.caixa(Vector3i(-4, 8, -2), Vector3i(3, 9, 2), Color("#5a5e64"))
	v.caixa(Vector3i(-3, 2, -4), Vector3i(2, 8, -3), Color("#8a7048"))  # capa de saco
	v.parte("cabeca")
	for x in [-3, -1, 1]:
		v.caixa(Vector3i(x, 14, -2), Vector3i(x, 16, -2), CriaturasVoxel.OURO, 0.4)
		v.caixa(Vector3i(x, 14, 2), Vector3i(x, 16, 2), CriaturasVoxel.OURO, 0.4)
	v.caixa(Vector3i(-3, 14, -2), Vector3i(2, 14, 2), CriaturasVoxel.LATAO)
	v.esvaziar(Vector3i(-2, 14, -1), Vector3i(1, 14, 1))
	v.parte("braco_d")
	v.caixa(Vector3i(-5, 4, 0), Vector3i(-5, 4, 4), CriaturasVoxel.MADEIRA)
	v.caixa(Vector3i(-5, 2, 5), Vector3i(-5, 7, 10), Color("#a8acb2"), 0.0, 0.3)  # cutelo
	v.parte("braco_e")
	v.caixa(Vector3i(4, 2, -1), Vector3i(4, 4, 1), Color("#6b4a2a"))  # barril na mão
	return v
