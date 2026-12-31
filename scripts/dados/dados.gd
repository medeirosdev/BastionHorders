class_name Dados
extends RefCounted
## Tabela de tudo que existe na partida: facções, unidades, prédios, barreiras
## e torres. Mexer nos números aqui é o jeito de balancear o jogo.
##
## Distâncias em células (1 célula = 1 m). Tempos em segundos.

const POP_MAXIMA := 400
const OURO_INICIAL := 500
const REEMBOLSO_DEMOLIR := 0.2  # demolir devolve 20% do custo
const FATOR_OURO_MINAS := 2
## Mina infinita ao lado de cada base inicial: nunca acaba e rende sozinha
## este tanto de ouro por minuto para quem tem Fortaleza/Depósito colado nela.
const RENDA_MINA_INFINITA := 200.0
const RAIO_MINA_INFINITA := 12.0  # minas do mapa nascem com o dobro do ouro base
const RAIO_CONSTRUCAO := 9  # células a partir de qualquer prédio seu (muros não contam)
const BONUS_ALCANCE_GUARNICAO := 2.0

## Cores dos jogadores (até 4).
const CORES: Array[Color] = [Color("#3f7cff"), Color("#e8483c"), Color("#4fcf5a"), Color("#f2c230")]
const NOMES_COR: Array[String] = ["Azul", "Vermelho", "Verde", "Amarelo"]

## Multiplicador de dano: tipo de dano -> armadura -> fator
const DANO_X_ARMADURA := {
	"corte": {"leve": 1.0, "pesada": 0.8, "estrutura": 0.45, "muro": 0.35},
	"perfurante": {"leve": 1.1, "pesada": 0.55, "estrutura": 0.3, "muro": 0.2},
	"balistico": {"leve": 0.8, "pesada": 1.6, "estrutura": 0.6, "muro": 0.5},
	"cerco": {"leve": 0.6, "pesada": 0.8, "estrutura": 2.5, "muro": 3.0},
	"magico": {"leve": 1.25, "pesada": 1.25, "estrutura": 0.5, "muro": 0.4},
	"fogo": {"leve": 1.3, "pesada": 0.9, "estrutura": 0.8, "muro": 0.6},
	"explosao": {"leve": 1.0, "pesada": 1.0, "estrutura": 1.0, "muro": 0.8},
}

# -----------------------------------------------------------------------------
# ELIXIR
# -----------------------------------------------------------------------------
## Segundo recurso: sugado do chão pela Bomba de Elixir e gasto para melhorar
## um tipo de tropa em até 3 estrelas (vale para quem já existe e para quem vier).
const ELIXIR_INICIAL := 0
const ELIXIR_MAX_NIVEL := 3
const ELIXIR_BONUS := 0.15  # +15% de vida e de dano por estrela
const ELIXIR_FATOR_CUSTO := [1.0, 1.9, 3.2]


## Elixir para levar o tipo de tropa do nível atual ao próximo.
static func custo_elixir(tipo: String, nivel_atual: int) -> int:
	if nivel_atual >= ELIXIR_MAX_NIVEL:
		return 0
	var base := 30.0 + float(UNIDADES[tipo].get("custo", 60)) * 0.45
	return int(roundf(base * float(ELIXIR_FATOR_CUSTO[nivel_atual]) / 5.0) * 5.0)

# -----------------------------------------------------------------------------
# FACÇÕES
# -----------------------------------------------------------------------------
## Cada facção tem as mesmas "vagas" (coletor, básico, distância, pesado,
## especial, cerco), com unidades próprias, nomes de prédio próprios, um bônus
## e uma torre exclusiva.
const SLOTS := ["coletor", "basico", "distancia", "pesado", "especial", "cerco"]
## Em que prédio cada vaga treina, e o que precisa existir antes.
const PREDIO_DO_SLOT := {
	"coletor": "fortaleza", "basico": "quartel", "distancia": "quartel",
	"pesado": "quartel", "especial": "santuario", "cerco": "oficina",
	"caravana": "deposito", "batedor": "quartel", "cavalaria": "quartel", "voador": "santuario",
	"sapador": "oficina", "heroi": "fortaleza", "barco": "doca",
}
const REQUER_DO_SLOT := {"pesado": "ferraria", "cavalaria": "ferraria", "heroi": "santuario"}

const FACCOES := {
	"humanos": {
		"nome": "Humanos", "cor_ui": Color("#d9c27a"),
		"desc": "Equilibrados e teimosos. Muralhas e torres mais resistentes, constroem mais rápido.",
		"bonus": "Barreiras e torres com +35% de vida · construção 20% mais rápida",
		"unidades": ["carroca", "lanceiro", "arqueiro", "guardiao", "clerigo", "catapulta"],
		"extras": ["batedor", "cavaleiro", "balonista", "sapador", "heroi_humano"],
		"torre": "torre_sino",
		"predios": {
			"fortaleza": "Fortaleza", "fazenda": "Fazenda", "quartel": "Quartel", "deposito": "Depósito",
			"ferraria": "Ferraria", "oficina": "Oficina", "santuario": "Capela",
		},
	},
	"goblins": {
		"nome": "Goblins", "cor_ui": Color("#8fd14f"),
		"desc": "Baratos, rápidos e muitos. Uma horda que explode muros.",
		"bonus": "Unidades treinam 25% mais rápido · Chiqueiro dá +10 de população",
		"unidades": ["carrinho_goblin", "goblin_saqueador", "goblin_estilingue", "britadeira", "goblin_xama", "goblin_bombardeiro"],
		"extras": ["rato_batedor", "goblin_javali", "girocoptero", "goblin_cavador", "heroi_goblin"],
		"torre": "torre_bombas",
		"predios": {
			"fortaleza": "Toca-Mãe", "fazenda": "Chiqueiro", "quartel": "Barracão", "deposito": "Ferro-Velho",
			"ferraria": "Fundição", "oficina": "Oficina de Bombas", "santuario": "Cabana do Xamã",
		},
	},
	"magicos": {
		"nome": "Mágicos", "cor_ui": Color("#8fe3ff"),
		"desc": "Poucos e poderosos. Construtos de gelo e cristal, prédios que se regeneram.",
		"bonus": "Estruturas regeneram vida · torres com +1,5 de alcance",
		"unidades": ["aranha_cristal", "sentinela", "mago_gelo", "golem_gelo", "oraculo", "torreta_runica"],
		"extras": ["cao_geada", "rastejador", "sentinela_voadora", "vigia_escavador", "heroi_magico"],
		"torre": "obelisco",
		"predios": {
			"fortaleza": "Cidadela", "fazenda": "Jardim Lunar", "quartel": "Academia", "deposito": "Relicário",
			"ferraria": "Forja Rúnica", "oficina": "Ateliê de Construtos", "santuario": "Observatório",
		},
	},
	"corrompidos": {
		"nome": "Corrompidos", "cor_ui": Color("#b06aff"),
		"desc": "Filhos do meteoro. Roubam vida e levantam os mortos inimigos.",
		"bonus": "Unidades roubam 15% do dano em vida · inimigos mortos podem voltar como Ecos",
		"unidades": ["servo_sombrio", "caido", "acolito", "golem_meteorito", "olho_abismo", "bolha_mae"],
		"extras": ["louva_deus", "besouro", "coisa_alada", "cavador_sombrio", "heroi_corrompido"],
		"torre": "totem_devorador",
		"predios": {
			"fortaleza": "Fenda", "fazenda": "Ninho", "quartel": "Cripta", "deposito": "Ossuário",
			"ferraria": "Altar Negro", "oficina": "Câmara de Esporos", "santuario": "Poço dos Olhos",
		},
	},
	"afogados": {
		"nome": "Afogados", "cor_ui": Color("#5affc8"),
		"desc": "Os que o pântano engoliu. Lentos de matar: se curam fora de combate e afundam o inimigo no lodo.",
		"bonus": "Unidades se curam fora de combate · ataques deixam o inimigo lento",
		"unidades": ["escafandrista", "acorrentado", "esporulado", "mae_palida", "pregador", "leviata"],
		"extras": ["sanguessuga", "besouro_lodo", "cria_pantano", "escavador_lodo", "heroi_afogado"],
		"torre": "poco_lodo",
		"predios": {
			"fortaleza": "Grande Poço", "fazenda": "Viveiro", "quartel": "Casco Velho", "deposito": "Cofre Submerso",
			"ferraria": "Forja Úmida", "oficina": "Estaleiro", "santuario": "Santuário da Maré",
		},
	},
	"forjados": {
		"nome": "Forjados", "cor_ui": Color("#ff9a4a"),
		"desc": "O clã da bigorna. Baixos, teimosos e blindados: mineram mais e aguentam mais pancada.",
		"bonus": "Unidades com +20% de vida e 10% mais lentas · coletores carregam 25% a mais",
		"unidades": ["minerador", "machadeiro", "besteiro", "quebra_escudos", "runista", "canhao_vapor"],
		"extras": ["batedor_tunel", "carneiro_guerra", "dirigivel", "minador", "heroi_forjado"],
		"torre": "torre_vapor",
		"predios": {
			"fortaleza": "Salão da Montanha", "fazenda": "Cervejaria", "quartel": "Salão de Guerra", "deposito": "Cofre de Pedra",
			"ferraria": "Grande Forja", "oficina": "Engenharia", "santuario": "Templo da Runa",
		},
	},
	"feras": {
		"nome": "Feras", "cor_ui": Color("#e8705a"),
		"desc": "A tribo das presas. Rápidos e famintos: cada abate fecha as feridas do caçador.",
		"bonus": "Unidades 15% mais rápidas · cada abate cura 20% da vida de quem matou",
		"unidades": ["catador", "presa", "lancador", "brutamontes", "xama_ossos", "rinoceronte"],
		"extras": ["corredor", "montador_lobo", "gaviao", "toupeira", "heroi_fera"],
		"torre": "torre_espinhos",
		"predios": {
			"fortaleza": "Covil do Alfa", "fazenda": "Toca", "quartel": "Arena de Ossos", "deposito": "Pilha de Presas",
			"ferraria": "Forja de Ossos", "oficina": "Curral de Guerra", "santuario": "Círculo de Pedras",
		},
	},
	"specops": {
		"nome": "Spec Ops", "cor_ui": Color("#a8b46a"),
		"desc": "Soldados de uma guerra moderna: fuzis, tanques clássicos e lança-mísseis. Atiram de longe e chegam rápido.",
		"bonus": "Quem atira tem +15% de alcance · jipes de suprimento 15% mais rápidos",
		"unidades": ["jipe_suprimento", "fuzileiro", "atirador", "tanque", "medico", "lanca_misseis"],
		"extras": ["moto_batedor", "meia_lagarta", "helicoptero", "engenheiro", "comandante"],
		"torre": "ninho_metralhadora",
		"predios": {
			"fortaleza": "Quartel-General", "fazenda": "Alojamento", "quartel": "Caserna", "deposito": "Depósito de Munição",
			"ferraria": "Fábrica de Blindados", "oficina": "Hangar de Mísseis", "santuario": "Hospital de Campanha",
			"casa": "Casa da Vila", "mercado": "Posto de Troca", "doca": "Cais Militar",
		},
	},
}
const ORDEM_FACCOES := ["humanos", "goblins", "magicos", "corrompidos", "afogados", "forjados", "feras", "specops"]

# -----------------------------------------------------------------------------
# UNIDADES
# -----------------------------------------------------------------------------
## custo, tempo, pop, hp, armadura, vel (células/s), visao, dano, tipo_dano,
## recarga, alcance (0 = não ataca), area (raio do dano em área), min_alcance,
## projetil, modelo (criatura voxel), escala do modelo.
## Extras: carga/tempo_coleta (coletor), cura/raio_cura, lento, kamikaze,
## roubo (fração do dano que vira vida), voa.
const UNIDADES := {
	# --- Humanos ---------------------------------------------------------------
	"carroca": {
		"nome": "Carroça", "slot": "coletor", "modelo": "aldeao", "escala": 0.8,
		"custo": 75, "tempo": 8.0, "pop": 1, "hp": 140, "armadura": "pesada", "vel": 3.4, "visao": 6.0,
		"carga": 12, "tempo_coleta": 2.2, "raio": 0.45,
	},
	"lanceiro": {
		"nome": "Lanceiro", "slot": "basico", "modelo": "lanceiro", "escala": 0.8,
		"custo": 60, "tempo": 6.0, "pop": 1, "hp": 115, "armadura": "leve", "vel": 3.1, "visao": 7.0,
		"dano": 10, "tipo_dano": "corte", "recarga": 1.0, "alcance": 1.1, "raio": 0.35,
	},
	"arqueiro": {
		"nome": "Arqueiro", "slot": "distancia", "modelo": "arqueiro", "escala": 0.8,
		"custo": 80, "tempo": 7.0, "pop": 1, "hp": 70, "armadura": "leve", "vel": 3.0, "visao": 9.0,
		"dano": 9, "tipo_dano": "perfurante", "recarga": 1.3, "alcance": 7.0, "projetil": "flecha", "raio": 0.35,
	},
	"guardiao": {
		"nome": "Guardião", "slot": "pesado", "modelo": "guardiao", "escala": 0.85,
		"custo": 150, "tempo": 11.0, "pop": 2, "hp": 300, "armadura": "pesada", "vel": 2.6, "visao": 7.0,
		"dano": 17, "tipo_dano": "corte", "recarga": 1.4, "alcance": 1.2, "raio": 0.42,
	},
	"clerigo": {
		"nome": "Clérigo", "slot": "especial", "modelo": "clerigo", "escala": 0.8,
		"custo": 140, "tempo": 11.0, "pop": 2, "hp": 100, "armadura": "leve", "vel": 2.9, "visao": 8.0,
		"dano": 6, "tipo_dano": "magico", "recarga": 1.6, "alcance": 5.0, "projetil": "orbe",
		"cura": 10.0, "raio_cura": 4.5, "raio": 0.35,
	},
	"catapulta": {
		"nome": "Catapulta", "slot": "cerco", "modelo": "catapulta", "escala": 1.0,
		"custo": 220, "tempo": 15.0, "pop": 3, "hp": 170, "armadura": "pesada", "vel": 1.9, "visao": 9.0,
		"dano": 42, "tipo_dano": "cerco", "recarga": 4.2, "alcance": 11.0, "min_alcance": 3.0, "area": 1.6,
		"projetil": "pedra", "raio": 0.7,
	},
	# --- Goblins ---------------------------------------------------------------
	"carrinho_goblin": {
		"nome": "Carrinho Goblin", "slot": "coletor", "modelo": "goblin_carrinho", "escala": 0.85,
		"custo": 60, "tempo": 6.0, "pop": 1, "hp": 110, "armadura": "pesada", "vel": 3.8, "visao": 6.0,
		"carga": 10, "tempo_coleta": 1.8, "raio": 0.42,
	},
	"goblin_saqueador": {
		"nome": "Goblin Saqueador", "slot": "basico", "modelo": "goblin_catador", "escala": 0.75,
		"custo": 40, "tempo": 4.0, "pop": 1, "hp": 75, "armadura": "leve", "vel": 3.8, "visao": 7.0,
		"dano": 7, "tipo_dano": "corte", "recarga": 0.8, "alcance": 1.0, "raio": 0.3,
	},
	"goblin_estilingue": {
		"nome": "Goblin Estilingueiro", "slot": "distancia", "modelo": "goblin_estilingue", "escala": 0.75,
		"custo": 55, "tempo": 5.0, "pop": 1, "hp": 55, "armadura": "leve", "vel": 3.6, "visao": 8.0,
		"dano": 7, "tipo_dano": "perfurante", "recarga": 1.1, "alcance": 6.5, "projetil": "pedrinha", "raio": 0.3,
	},
	"britadeira": {
		"nome": "Autômato-Britadeira", "slot": "pesado", "modelo": "automato_britadeira", "escala": 0.7,
		"custo": 170, "tempo": 12.0, "pop": 2, "hp": 330, "armadura": "pesada", "vel": 2.5, "visao": 7.0,
		"dano": 18, "tipo_dano": "cerco", "recarga": 1.2, "alcance": 1.3, "raio": 0.5,
	},
	"goblin_xama": {
		"nome": "Xamã Goblin", "slot": "especial", "modelo": "goblin_xama", "escala": 0.75,
		"custo": 130, "tempo": 10.0, "pop": 2, "hp": 80, "armadura": "leve", "vel": 3.2, "visao": 8.0,
		"dano": 15, "tipo_dano": "fogo", "recarga": 2.0, "alcance": 7.0, "area": 1.5, "projetil": "fogo",
		"raio": 0.3,
	},
	"goblin_bombardeiro": {
		"nome": "Goblin Bombardeiro", "slot": "cerco", "modelo": "goblin_bomba", "escala": 0.75,
		"custo": 90, "tempo": 7.0, "pop": 1, "hp": 60, "armadura": "leve", "vel": 4.2, "visao": 7.0,
		"dano": 130, "tipo_dano": "cerco", "recarga": 1.0, "alcance": 0.9, "area": 2.3, "kamikaze": true,
		"prefere_estruturas": true, "raio": 0.32,
	},
	# --- Mágicos ---------------------------------------------------------------
	"aranha_cristal": {
		"nome": "Aranha de Cristal", "slot": "coletor", "modelo": "aranha_cristal", "escala": 0.6,
		"custo": 90, "tempo": 9.0, "pop": 1, "hp": 150, "armadura": "pesada", "vel": 3.6, "visao": 6.0,
		"carga": 15, "tempo_coleta": 2.4, "raio": 0.45,
	},
	"sentinela": {
		"nome": "Sentinela Selada", "slot": "basico", "modelo": "sentinela_selada", "escala": 0.7,
		"custo": 95, "tempo": 8.0, "pop": 1, "hp": 170, "armadura": "pesada", "vel": 2.8, "visao": 7.0,
		"dano": 12, "tipo_dano": "corte", "recarga": 1.1, "alcance": 1.2, "raio": 0.4,
	},
	"mago_gelo": {
		"nome": "Mago de Gelo", "slot": "distancia", "modelo": "mago_gelo", "escala": 0.75,
		"custo": 110, "tempo": 9.0, "pop": 1, "hp": 75, "armadura": "leve", "vel": 2.9, "visao": 9.0,
		"dano": 10, "tipo_dano": "magico", "recarga": 1.5, "alcance": 7.5, "projetil": "gelo", "lento": 0.35,
		"raio": 0.35,
	},
	"golem_gelo": {
		"nome": "Golem de Gelo", "slot": "pesado", "modelo": "golem_gelo", "escala": 0.6,
		"custo": 240, "tempo": 15.0, "pop": 3, "hp": 540, "armadura": "pesada", "vel": 2.2, "visao": 7.0,
		"dano": 28, "tipo_dano": "corte", "recarga": 1.8, "alcance": 1.4, "area": 1.2, "raio": 0.65,
	},
	"oraculo": {
		"nome": "Oráculo da Maré", "slot": "especial", "modelo": "sacerdote_mare", "escala": 0.75,
		"custo": 170, "tempo": 12.0, "pop": 2, "hp": 110, "armadura": "leve", "vel": 2.8, "visao": 8.0,
		"dano": 10, "tipo_dano": "magico", "recarga": 1.8, "alcance": 6.0, "projetil": "orbe",
		"cura": 9.0, "raio_cura": 5.0, "raio": 0.35,
	},
	"torreta_runica": {
		"nome": "Torreta Rúnica", "slot": "cerco", "modelo": "torreta_aranha", "escala": 0.7,
		"custo": 240, "tempo": 16.0, "pop": 3, "hp": 210, "armadura": "pesada", "vel": 1.9, "visao": 9.0,
		"dano": 36, "tipo_dano": "cerco", "recarga": 3.6, "alcance": 11.0, "min_alcance": 2.5, "area": 1.3,
		"projetil": "raio_runico", "raio": 0.6,
	},
	# --- Corrompidos -----------------------------------------------------------
	"servo_sombrio": {
		"nome": "Servo Sombrio", "slot": "coletor", "modelo": "operario_sombra", "escala": 0.75,
		"custo": 70, "tempo": 7.0, "pop": 1, "hp": 130, "armadura": "pesada", "vel": 3.5, "visao": 6.0,
		"carga": 12, "tempo_coleta": 2.2, "raio": 0.4,
	},
	"caido": {
		"nome": "Caído", "slot": "basico", "modelo": "explorador_caido", "escala": 0.75,
		"custo": 55, "tempo": 5.0, "pop": 1, "hp": 125, "armadura": "leve", "vel": 2.9, "visao": 7.0,
		"dano": 9, "tipo_dano": "corte", "recarga": 1.0, "alcance": 1.1, "raio": 0.35,
	},
	"acolito": {
		"nome": "Acólito do Meteoro", "slot": "distancia", "modelo": "acolito_meteoro", "escala": 0.7,
		"custo": 85, "tempo": 7.0, "pop": 1, "hp": 70, "armadura": "leve", "vel": 3.0, "visao": 9.0,
		"dano": 10, "tipo_dano": "magico", "recarga": 1.4, "alcance": 7.0, "projetil": "meteoro", "raio": 0.35,
	},
	"golem_meteorito": {
		"nome": "Golem de Meteorito", "slot": "pesado", "modelo": "golem_meteorito", "escala": 0.6,
		"custo": 200, "tempo": 14.0, "pop": 3, "hp": 430, "armadura": "pesada", "vel": 2.3, "visao": 7.0,
		"dano": 25, "tipo_dano": "corte", "recarga": 1.6, "alcance": 1.4, "area": 1.2, "raio": 0.6,
	},
	"olho_abismo": {
		"nome": "Olho do Abismo", "slot": "especial", "modelo": "olho_abismo", "escala": 0.65,
		"custo": 160, "tempo": 12.0, "pop": 2, "hp": 120, "armadura": "leve", "vel": 2.7, "visao": 9.0,
		"dano": 13, "tipo_dano": "magico", "recarga": 1.0, "alcance": 6.0, "projetil": "feixe_dreno",
		"roubo": 1.0, "raio": 0.4,
	},
	"bolha_mae": {
		"nome": "Bolha-Mãe", "slot": "cerco", "modelo": "bolha_mae", "escala": 0.55,
		"custo": 210, "tempo": 15.0, "pop": 3, "hp": 250, "armadura": "pesada", "vel": 1.8, "visao": 9.0,
		"dano": 38, "tipo_dano": "cerco", "recarga": 4.0, "alcance": 10.0, "min_alcance": 3.0, "area": 1.8,
		"projetil": "acido", "raio": 0.7,
	},
	# --- Todas as facções ---------------------------------------------------------
	"caravana": {
		"nome": "Caravana", "slot": "caravana", "modelo": "mercador", "escala": 0.9,
		"desc": "Vai e volta sozinha entre os seus dois depósitos mais distantes. Quanto mais longe, mais ouro rende. Se for emboscada, o inimigo leva a carga.",
		"custo": 120, "tempo": 10.0, "pop": 2, "hp": 260, "armadura": "pesada", "vel": 2.7, "visao": 6.0,
		"caravana": true, "raio": 0.5,
	},
	"barco": {
		"nome": "Barco", "slot": "barco", "modelo": "barco", "escala": 1.0,
		"desc": "Leva até 8 tropas pela água. Com tropas selecionadas, clique direito no barco para embarcar. Com o barco selecionado, clique direito na margem para desembarcar lá (G desembarca onde está). No inverno fica preso no gelo.",
		"custo": 110, "tempo": 12.0, "pop": 1, "hp": 380, "armadura": "pesada", "vel": 3.8, "visao": 8.0,
		"barco": true, "capacidade": 8, "raio": 0.75,
	},
	# --- Afogados (5ª facção) ------------------------------------------------------
	"escafandrista": {
		"nome": "Escafandrista", "slot": "coletor", "modelo": "afogado_escafandro", "escala": 0.7,
		"custo": 70, "tempo": 7.0, "pop": 1, "hp": 150, "armadura": "pesada", "vel": 3.2, "visao": 6.0,
		"carga": 12, "tempo_coleta": 2.3, "raio": 0.42,
	},
	"acorrentado": {
		"nome": "Acorrentado", "slot": "basico", "modelo": "carregador_corrente", "escala": 0.7,
		"custo": 60, "tempo": 6.0, "pop": 1, "hp": 135, "armadura": "leve", "vel": 2.9, "visao": 7.0,
		"dano": 10, "tipo_dano": "corte", "recarga": 1.1, "alcance": 1.2, "raio": 0.38,
	},
	"esporulado": {
		"nome": "Esporulado", "slot": "distancia", "modelo": "hospedeiro_esporulado", "escala": 0.6,
		"custo": 85, "tempo": 7.0, "pop": 1, "hp": 80, "armadura": "leve", "vel": 2.8, "visao": 9.0,
		"dano": 9, "tipo_dano": "magico", "recarga": 1.4, "alcance": 6.5, "projetil": "acido", "raio": 0.36,
	},
	"mae_palida": {
		"nome": "Mãe Pálida", "slot": "pesado", "modelo": "mae_palida", "escala": 0.45,
		"custo": 230, "tempo": 15.0, "pop": 3, "hp": 560, "armadura": "pesada", "vel": 2.1, "visao": 7.0,
		"dano": 26, "tipo_dano": "corte", "recarga": 1.7, "alcance": 1.4, "area": 1.3, "raio": 0.65,
	},
	"pregador": {
		"nome": "Pregador Afogado", "slot": "especial", "modelo": "sacerdote_mare", "escala": 0.75,
		"custo": 150, "tempo": 11.0, "pop": 2, "hp": 110, "armadura": "leve", "vel": 2.8, "visao": 8.0,
		"dano": 9, "tipo_dano": "magico", "recarga": 1.7, "alcance": 6.0, "projetil": "orbe",
		"cura": 9.0, "raio_cura": 5.0, "raio": 0.35,
	},
	"leviata": {
		"nome": "Leviatã", "slot": "cerco", "modelo": "leviata_cisterna", "escala": 0.45,
		"custo": 230, "tempo": 16.0, "pop": 3, "hp": 260, "armadura": "pesada", "vel": 1.8, "visao": 9.0,
		"dano": 40, "tipo_dano": "cerco", "recarga": 4.2, "alcance": 10.5, "min_alcance": 3.0, "area": 1.7,
		"projetil": "acido", "raio": 0.7,
	},
	# --- Extras: batedor, cavalaria, voador, sapador e herói de cada facção --------
	"batedor": {
		"nome": "Batedor", "slot": "batedor", "modelo": "batedor", "escala": 0.8,
		"desc": "Rápido e de visão longa. Descobre armadilhas escondidas por perto.",
		"custo": 50, "tempo": 5.0, "pop": 1, "hp": 70, "armadura": "leve", "vel": 4.6, "visao": 12.0,
		"dano": 5, "tipo_dano": "corte", "recarga": 0.9, "alcance": 1.0, "revela": true, "raio": 0.32,
	},
	"cavaleiro": {
		"nome": "Cavaleiro", "slot": "cavalaria", "modelo": "cavaleiro", "escala": 0.85,
		"desc": "Investida: o primeiro golpe depois de correr dá dano dobrado.",
		"custo": 160, "tempo": 12.0, "pop": 2, "hp": 290, "armadura": "pesada", "vel": 4.2, "visao": 8.0,
		"dano": 16, "tipo_dano": "corte", "recarga": 1.2, "alcance": 1.3, "investida": true, "raio": 0.55,
	},
	"balonista": {
		"nome": "Balonista", "slot": "voador", "modelo": "balao", "escala": 0.8,
		"desc": "Voa por cima de muros e terreno. Só torres e tropas de longe o acertam.",
		"custo": 170, "tempo": 13.0, "pop": 2, "hp": 150, "armadura": "leve", "vel": 2.8, "visao": 11.0,
		"dano": 11, "tipo_dano": "perfurante", "recarga": 1.4, "alcance": 6.5, "projetil": "flecha", "voa": true, "raio": 0.5,
	},
	"sapador": {
		"nome": "Sapador", "slot": "sapador", "modelo": "sapador", "escala": 0.8,
		"desc": "Cava por baixo da muralha: em 6 s o trecho desaba e abre passagem.",
		"custo": 110, "tempo": 10.0, "pop": 1, "hp": 150, "armadura": "pesada", "vel": 2.8, "visao": 7.0,
		"dano": 6, "tipo_dano": "cerco", "recarga": 1.0, "alcance": 0.9, "sapa": true, "tempo_sapa": 6.0, "raio": 0.38,
	},
	"heroi_humano": {
		"nome": "Comandante Real", "slot": "heroi", "modelo": "heroi_humano", "escala": 0.95,
		"desc": "Herói (um por vez). Sobe de nível com abates. Investida, Grito de Guerra e Escudo Real.",
		"custo": 400, "tempo": 25.0, "pop": 3, "hp": 900, "armadura": "pesada", "vel": 3.1, "visao": 10.0,
		"dano": 30, "tipo_dano": "corte", "recarga": 1.1, "alcance": 1.3, "raio": 0.5,
		"heroi": true, "habilidades": ["investida", "grito", "escudo_real"],
	},
	"rato_batedor": {
		"nome": "Rato-Batedor", "slot": "batedor", "modelo": "rato_escoria", "escala": 0.55,
		"desc": "Rapidíssimo e de visão longa. Descobre armadilhas escondidas por perto.",
		"custo": 40, "tempo": 4.0, "pop": 1, "hp": 55, "armadura": "leve", "vel": 5.2, "visao": 11.0,
		"dano": 4, "tipo_dano": "corte", "recarga": 0.8, "alcance": 0.9, "revela": true, "raio": 0.3,
	},
	"goblin_javali": {
		"nome": "Goblin no Javali", "slot": "cavalaria", "modelo": "goblin_javali", "escala": 0.8,
		"desc": "Investida: o primeiro golpe depois de correr dá dano dobrado.",
		"custo": 130, "tempo": 10.0, "pop": 2, "hp": 230, "armadura": "pesada", "vel": 4.6, "visao": 8.0,
		"dano": 13, "tipo_dano": "corte", "recarga": 1.0, "alcance": 1.2, "investida": true, "raio": 0.5,
	},
	"girocoptero": {
		"nome": "Girocóptero", "slot": "voador", "modelo": "girocoptero", "escala": 0.8,
		"desc": "Voa por cima de tudo e larga bombas. Só torres e tropas de longe o acertam.",
		"custo": 150, "tempo": 12.0, "pop": 2, "hp": 120, "armadura": "leve", "vel": 3.4, "visao": 10.0,
		"dano": 22, "tipo_dano": "cerco", "recarga": 2.2, "alcance": 4.5, "area": 1.4, "projetil": "bomba", "voa": true, "raio": 0.5,
	},
	"goblin_cavador": {
		"nome": "Goblin Cavador", "slot": "sapador", "modelo": "goblin_sapador", "escala": 0.75,
		"desc": "Cava por baixo da muralha: em 5 s o trecho desaba e abre passagem.",
		"custo": 90, "tempo": 8.0, "pop": 1, "hp": 110, "armadura": "leve", "vel": 3.4, "visao": 7.0,
		"dano": 5, "tipo_dano": "cerco", "recarga": 0.9, "alcance": 0.9, "sapa": true, "tempo_sapa": 5.0, "raio": 0.32,
	},
	"heroi_goblin": {
		"nome": "Chefão Goblin", "slot": "heroi", "modelo": "chefe_goblin", "escala": 0.9,
		"desc": "Herói (um por vez). Sobe de nível com abates. Barril Explosivo, Frenesi e Saque.",
		"custo": 360, "tempo": 22.0, "pop": 3, "hp": 760, "armadura": "pesada", "vel": 3.6, "visao": 10.0,
		"dano": 26, "tipo_dano": "corte", "recarga": 0.9, "alcance": 1.2, "raio": 0.45,
		"heroi": true, "habilidades": ["barril", "frenesi", "saque"],
	},
	"cao_geada": {
		"nome": "Cão de Geada", "slot": "batedor", "modelo": "cao_geada", "escala": 0.55,
		"desc": "Rápido e de visão longa; a mordida deixa lento. Descobre armadilhas.",
		"custo": 60, "tempo": 5.0, "pop": 1, "hp": 85, "armadura": "leve", "vel": 5.0, "visao": 11.0,
		"dano": 6, "tipo_dano": "magico", "recarga": 1.0, "alcance": 1.0, "lento": 0.25, "revela": true, "raio": 0.34,
	},
	"rastejador": {
		"nome": "Rastejador de Gelo", "slot": "cavalaria", "modelo": "rastejador_gelo", "escala": 0.6,
		"desc": "Investida gelada: o primeiro golpe depois de correr dá dano dobrado e deixa lento.",
		"custo": 170, "tempo": 12.0, "pop": 2, "hp": 270, "armadura": "pesada", "vel": 4.0, "visao": 8.0,
		"dano": 15, "tipo_dano": "corte", "recarga": 1.2, "alcance": 1.3, "lento": 0.3, "investida": true, "raio": 0.55,
	},
	"sentinela_voadora": {
		"nome": "Sentinela Voadora", "slot": "voador", "modelo": "drone_holofote", "escala": 0.6,
		"desc": "Voa por cima de muros e terreno disparando raios rúnicos.",
		"custo": 175, "tempo": 13.0, "pop": 2, "hp": 140, "armadura": "leve", "vel": 3.0, "visao": 11.0,
		"dano": 13, "tipo_dano": "magico", "recarga": 1.5, "alcance": 6.5, "projetil": "orbe", "voa": true, "raio": 0.5,
	},
	"vigia_escavador": {
		"nome": "Vigia Escavador", "slot": "sapador", "modelo": "vigia_congelado", "escala": 0.7,
		"desc": "Congela a base da muralha até ela rachar: em 6 s o trecho desaba.",
		"custo": 120, "tempo": 10.0, "pop": 1, "hp": 160, "armadura": "pesada", "vel": 2.7, "visao": 7.0,
		"dano": 6, "tipo_dano": "cerco", "recarga": 1.0, "alcance": 0.9, "sapa": true, "tempo_sapa": 6.0, "raio": 0.38,
	},
	"heroi_magico": {
		"nome": "Rainha de Cristal", "slot": "heroi", "modelo": "rainha_cristal", "escala": 0.5,
		"desc": "Herói (uma por vez). Sobe de nível com abates. Nevasca, Teleporte e Prisão de Gelo.",
		"custo": 420, "tempo": 25.0, "pop": 3, "hp": 780, "armadura": "pesada", "vel": 3.0, "visao": 11.0,
		"dano": 22, "tipo_dano": "magico", "recarga": 1.3, "alcance": 6.5, "projetil": "gelo", "lento": 0.3, "raio": 0.5,
		"heroi": true, "habilidades": ["nevasca", "teleporte", "prisao_gelo"],
	},
	"louva_deus": {
		"nome": "Louva-a-Deus Sombrio", "slot": "batedor", "modelo": "louva_deus_raiz", "escala": 0.55,
		"desc": "Rápido e de visão longa. Descobre armadilhas escondidas por perto.",
		"custo": 55, "tempo": 5.0, "pop": 1, "hp": 80, "armadura": "leve", "vel": 5.0, "visao": 11.0,
		"dano": 6, "tipo_dano": "corte", "recarga": 0.9, "alcance": 1.0, "revela": true, "raio": 0.34,
	},
	"besouro": {
		"nome": "Besouro Encouraçado", "slot": "cavalaria", "modelo": "besouro_cova", "escala": 0.6,
		"desc": "Investida: o primeiro golpe depois de correr dá dano dobrado.",
		"custo": 160, "tempo": 12.0, "pop": 2, "hp": 310, "armadura": "pesada", "vel": 3.8, "visao": 8.0,
		"dano": 15, "tipo_dano": "corte", "recarga": 1.2, "alcance": 1.3, "investida": true, "raio": 0.55,
	},
	"coisa_alada": {
		"nome": "Coisa Alada", "slot": "voador", "modelo": "coisa_abismo", "escala": 0.32,
		"desc": "Voa por cima de muros e terreno e cospe ácido.",
		"custo": 150, "tempo": 12.0, "pop": 2, "hp": 130, "armadura": "leve", "vel": 3.1, "visao": 10.0,
		"dano": 11, "tipo_dano": "magico", "recarga": 1.4, "alcance": 5.5, "projetil": "acido", "voa": true, "raio": 0.5,
	},
	"cavador_sombrio": {
		"nome": "Cavador Sombrio", "slot": "sapador", "modelo": "soldador_corrompido", "escala": 0.7,
		"desc": "Derrete a base da muralha: em 6 s o trecho desaba e abre passagem.",
		"custo": 110, "tempo": 10.0, "pop": 1, "hp": 150, "armadura": "pesada", "vel": 2.8, "visao": 7.0,
		"dano": 6, "tipo_dano": "cerco", "recarga": 1.0, "alcance": 0.9, "sapa": true, "tempo_sapa": 6.0, "raio": 0.38,
	},
	"heroi_corrompido": {
		"nome": "O Corrompido", "slot": "heroi", "modelo": "explorador_corrompido", "escala": 0.85,
		"desc": "Herói (um por vez). Sobe de nível com abates. Dreno, Levantar Mortos e Meteoro.",
		"custo": 400, "tempo": 25.0, "pop": 3, "hp": 850, "armadura": "pesada", "vel": 3.1, "visao": 10.0,
		"dano": 27, "tipo_dano": "magico", "recarga": 1.1, "alcance": 1.3, "raio": 0.48,
		"heroi": true, "habilidades": ["dreno", "levantar", "meteoro"],
	},
	"sanguessuga": {
		"nome": "Sanguessuga-Lanterna", "slot": "batedor", "modelo": "sanguessuga_lanterna", "escala": 0.5,
		"desc": "Rápida e de visão longa. Descobre armadilhas escondidas por perto.",
		"custo": 55, "tempo": 5.0, "pop": 1, "hp": 75, "armadura": "leve", "vel": 4.8, "visao": 12.0,
		"dano": 5, "tipo_dano": "magico", "recarga": 0.9, "alcance": 1.0, "roubo": 0.5, "revela": true, "raio": 0.32,
	},
	"besouro_lodo": {
		"nome": "Besouro do Lodo", "slot": "cavalaria", "modelo": "besouro_cova", "escala": 0.6,
		"desc": "Investida: o primeiro golpe depois de correr dá dano dobrado.",
		"custo": 160, "tempo": 12.0, "pop": 2, "hp": 300, "armadura": "pesada", "vel": 3.8, "visao": 8.0,
		"dano": 15, "tipo_dano": "corte", "recarga": 1.2, "alcance": 1.3, "investida": true, "raio": 0.55,
	},
	"cria_pantano": {
		"nome": "Cria do Pântano", "slot": "voador", "modelo": "bolha_cria", "escala": 0.55,
		"desc": "Voa por cima de muros e terreno e cospe lodo ácido.",
		"custo": 145, "tempo": 12.0, "pop": 2, "hp": 130, "armadura": "leve", "vel": 3.0, "visao": 10.0,
		"dano": 10, "tipo_dano": "magico", "recarga": 1.3, "alcance": 5.5, "projetil": "acido", "voa": true, "raio": 0.5,
	},
	"escavador_lodo": {
		"nome": "Escavador do Lodo", "slot": "sapador", "modelo": "fundidor_cego", "escala": 0.65,
		"desc": "Afoga a base da muralha em lodo: em 6 s o trecho desaba.",
		"custo": 110, "tempo": 10.0, "pop": 1, "hp": 160, "armadura": "pesada", "vel": 2.7, "visao": 7.0,
		"dano": 6, "tipo_dano": "cerco", "recarga": 1.0, "alcance": 0.9, "sapa": true, "tempo_sapa": 6.0, "raio": 0.38,
	},
	"heroi_afogado": {
		"nome": "O Carcereiro", "slot": "heroi", "modelo": "carcereiro", "escala": 0.45,
		"desc": "Herói (um por vez). Sobe de nível com abates. Âncora, Maré e Afogar.",
		"custo": 400, "tempo": 25.0, "pop": 3, "hp": 950, "armadura": "pesada", "vel": 2.8, "visao": 10.0,
		"dano": 30, "tipo_dano": "corte", "recarga": 1.3, "alcance": 1.4, "area": 1.0, "raio": 0.55,
		"heroi": true, "habilidades": ["ancora", "mare", "afogar"],
	},
	# --- Forjados --------------------------------------------------------------
	"minerador": {
		"nome": "Minerador", "slot": "coletor", "modelo": "anao_minerador", "escala": 0.85,
		"custo": 80, "tempo": 8.0, "pop": 1, "hp": 150, "armadura": "pesada", "vel": 3.3, "visao": 6.0,
		"carga": 12, "tempo_coleta": 2.4, "raio": 0.42,
	},
	"machadeiro": {
		"nome": "Machadeiro", "slot": "basico", "modelo": "anao_machado", "escala": 0.85,
		"custo": 65, "tempo": 6.5, "pop": 1, "hp": 120, "armadura": "pesada", "vel": 3.0, "visao": 7.0,
		"dano": 11, "tipo_dano": "corte", "recarga": 1.1, "alcance": 1.1, "raio": 0.36,
	},
	"besteiro": {
		"nome": "Besteiro", "slot": "distancia", "modelo": "anao_besteiro", "escala": 0.85,
		"custo": 90, "tempo": 7.5, "pop": 1, "hp": 85, "armadura": "leve", "vel": 2.9, "visao": 9.0,
		"dano": 15, "tipo_dano": "balistico", "recarga": 2.0, "alcance": 7.5, "projetil": "virote", "raio": 0.36,
	},
	"quebra_escudos": {
		"nome": "Quebra-Escudos", "slot": "pesado", "modelo": "anao_martelo", "escala": 0.95,
		"custo": 210, "tempo": 14.0, "pop": 3, "hp": 520, "armadura": "pesada", "vel": 2.3, "visao": 7.0,
		"dano": 28, "tipo_dano": "balistico", "recarga": 1.8, "alcance": 1.3, "area": 1.0, "raio": 0.55,
	},
	"runista": {
		"nome": "Runista", "slot": "especial", "modelo": "anao_runista", "escala": 0.85,
		"custo": 150, "tempo": 11.0, "pop": 2, "hp": 120, "armadura": "leve", "vel": 2.8, "visao": 8.0,
		"dano": 10, "tipo_dano": "magico", "recarga": 1.6, "alcance": 6.0, "projetil": "raio_runico",
		"cura": 8.0, "raio_cura": 5.0, "raio": 0.36,
	},
	"canhao_vapor": {
		"nome": "Canhão a Vapor", "slot": "cerco", "modelo": "canhao_vapor", "escala": 0.8,
		"custo": 240, "tempo": 16.0, "pop": 3, "hp": 300, "armadura": "pesada", "vel": 1.7, "visao": 9.0,
		"dano": 52, "tipo_dano": "cerco", "recarga": 4.5, "alcance": 11.0, "min_alcance": 3.0, "area": 1.4,
		"projetil": "bala", "raio": 0.7,
	},
	# --- Feras ------------------------------------------------------------------
	"catador": {
		"nome": "Catador", "slot": "coletor", "modelo": "fera_catador", "escala": 0.8,
		"custo": 65, "tempo": 6.5, "pop": 1, "hp": 130, "armadura": "leve", "vel": 3.6, "visao": 6.5,
		"carga": 12, "tempo_coleta": 2.0, "raio": 0.4,
	},
	"presa": {
		"nome": "Presa", "slot": "basico", "modelo": "fera_lobo", "escala": 0.8,
		"custo": 55, "tempo": 5.5, "pop": 1, "hp": 105, "armadura": "leve", "vel": 3.3, "visao": 7.5,
		"dano": 11, "tipo_dano": "corte", "recarga": 0.9, "alcance": 1.0, "raio": 0.35,
	},
	"lancador": {
		"nome": "Lançador de Dardos", "slot": "distancia", "modelo": "fera_dardos", "escala": 0.8,
		"custo": 75, "tempo": 6.5, "pop": 1, "hp": 75, "armadura": "leve", "vel": 3.2, "visao": 9.0,
		"dano": 10, "tipo_dano": "perfurante", "recarga": 1.3, "alcance": 6.0, "projetil": "flecha", "raio": 0.35,
	},
	"brutamontes": {
		"nome": "Brutamontes", "slot": "pesado", "modelo": "fera_urso", "escala": 1.05,
		"custo": 220, "tempo": 14.0, "pop": 3, "hp": 600, "armadura": "pesada", "vel": 2.6, "visao": 7.0,
		"dano": 25, "tipo_dano": "corte", "recarga": 1.5, "alcance": 1.4, "area": 1.2, "raio": 0.65,
	},
	"xama_ossos": {
		"nome": "Xamã dos Ossos", "slot": "especial", "modelo": "fera_xama", "escala": 0.8,
		"custo": 140, "tempo": 10.0, "pop": 2, "hp": 105, "armadura": "leve", "vel": 3.0, "visao": 8.0,
		"dano": 8, "tipo_dano": "magico", "recarga": 1.5, "alcance": 6.0, "projetil": "orbe",
		"cura": 9.0, "raio_cura": 5.0, "raio": 0.35,
	},
	"rinoceronte": {
		"nome": "Rinoceronte-Aríete", "slot": "cerco", "modelo": "rino_ariete", "escala": 0.75,
		"desc": "Cerco corpo a corpo: arrebenta muros e portões com os chifres.",
		"custo": 230, "tempo": 15.0, "pop": 3, "hp": 650, "armadura": "pesada", "vel": 2.4, "visao": 7.0,
		"dano": 46, "tipo_dano": "cerco", "recarga": 2.6, "alcance": 1.4, "raio": 0.75,
	},
	# --- Spec Ops ------------------------------------------------------------------
	"jipe_suprimento": {
		"nome": "Jipe de Suprimento", "slot": "coletor", "modelo": "jipe", "escala": 0.8,
		"custo": 75, "tempo": 7.5, "pop": 1, "hp": 150, "armadura": "pesada", "vel": 3.6, "visao": 7.0,
		"carga": 12, "tempo_coleta": 2.4, "raio": 0.5,
	},
	"fuzileiro": {
		"nome": "Fuzileiro", "slot": "basico", "modelo": "fuzileiro", "escala": 0.8,
		"desc": "Infantaria com fuzil: atira de perto em vez de lutar no braço.",
		"custo": 65, "tempo": 6.0, "pop": 1, "hp": 110, "armadura": "leve", "vel": 3.0, "visao": 8.0,
		"dano": 9, "tipo_dano": "perfurante", "recarga": 0.95, "alcance": 4.0, "projetil": "tiro", "raio": 0.35,
	},
	"atirador": {
		"nome": "Atirador de Elite", "slot": "distancia", "modelo": "atirador", "escala": 0.8,
		"desc": "Fuzil de mira: tiro lento, forte e de muito longe.",
		"custo": 90, "tempo": 7.5, "pop": 1, "hp": 75, "armadura": "leve", "vel": 2.9, "visao": 11.0,
		"dano": 24, "tipo_dano": "perfurante", "recarga": 2.6, "alcance": 8.5, "projetil": "tiro", "som": "tiro_mira", "raio": 0.35,
	},
	"tanque": {
		"nome": "Tanque", "slot": "pesado", "modelo": "tanque", "escala": 0.85,
		"desc": "Blindado clássico de esteiras: canhão com explosão pequena, aguenta muito.",
		"custo": 240, "tempo": 15.0, "pop": 3, "hp": 680, "armadura": "pesada", "vel": 2.4, "visao": 9.0,
		"dano": 32, "tipo_dano": "balistico", "recarga": 2.4, "alcance": 6.0, "area": 0.9, "projetil": "obus", "raio": 0.8,
	},
	"medico": {
		"nome": "Médico de Campanha", "slot": "especial", "modelo": "medico", "escala": 0.8,
		"custo": 130, "tempo": 10.0, "pop": 2, "hp": 110, "armadura": "leve", "vel": 3.1, "visao": 8.0,
		"dano": 6, "tipo_dano": "perfurante", "recarga": 1.2, "alcance": 4.0, "projetil": "tiro",
		"cura": 10.0, "raio_cura": 5.0, "raio": 0.35,
	},
	"lanca_misseis": {
		"nome": "Lança-Mísseis", "slot": "cerco", "modelo": "lanca_misseis", "escala": 0.8,
		"desc": "Caminhão com rampa de mísseis: arrasa prédios de muito longe, mas não acerta quem está colado.",
		"custo": 250, "tempo": 16.0, "pop": 3, "hp": 280, "armadura": "pesada", "vel": 2.3, "visao": 10.0,
		"dano": 58, "tipo_dano": "cerco", "recarga": 5.0, "alcance": 11.5, "min_alcance": 3.5, "area": 1.6,
		"projetil": "missil", "raio": 0.75,
	},
	"moto_batedor": {
		"nome": "Batedor de Moto", "slot": "batedor", "modelo": "moto", "escala": 0.8,
		"desc": "Moto com sidecar: muito rápida, de visão longa. Descobre armadilhas escondidas por perto.",
		"custo": 60, "tempo": 5.0, "pop": 1, "hp": 90, "armadura": "leve", "vel": 5.0, "visao": 12.0,
		"dano": 5, "tipo_dano": "perfurante", "recarga": 0.8, "alcance": 3.5, "projetil": "tiro", "revela": true, "raio": 0.45,
	},
	"meia_lagarta": {
		"nome": "Meia-Lagarta", "slot": "cavalaria", "modelo": "meia_lagarta", "escala": 0.8,
		"desc": "Blindado rápido com metralhadora: rajadas que varrem infantaria leve.",
		"custo": 180, "tempo": 12.0, "pop": 2, "hp": 360, "armadura": "pesada", "vel": 3.7, "visao": 8.0,
		"dano": 6, "tipo_dano": "perfurante", "recarga": 0.4, "alcance": 5.0, "projetil": "tiro", "som": "metralhadora", "raio": 0.65,
	},
	"helicoptero": {
		"nome": "Helicóptero", "slot": "voador", "modelo": "helicoptero", "escala": 0.8,
		"desc": "Voa por cima de muros e terreno disparando foguetes.",
		"custo": 200, "tempo": 14.0, "pop": 2, "hp": 220, "armadura": "pesada", "vel": 3.5, "visao": 11.0,
		"dano": 22, "tipo_dano": "balistico", "recarga": 2.2, "alcance": 5.5, "area": 1.0, "projetil": "missil", "voa": true, "raio": 0.6,
	},
	"engenheiro": {
		"nome": "Engenheiro de Demolição", "slot": "sapador", "modelo": "engenheiro", "escala": 0.8,
		"desc": "Cola uma carga na muralha: em 4 s o trecho vai pelos ares.",
		"custo": 110, "tempo": 10.0, "pop": 1, "hp": 120, "armadura": "leve", "vel": 3.2, "visao": 7.0,
		"dano": 6, "tipo_dano": "cerco", "recarga": 1.0, "alcance": 0.9, "sapa": true, "tempo_sapa": 4.0, "raio": 0.36,
	},
	"comandante": {
		"nome": "Comandante", "slot": "heroi", "modelo": "comandante", "escala": 0.85,
		"desc": "Herói (um por vez). Sobe de nível com abates. Granada, Ordem de Avanço e Apoio de Artilharia.",
		"custo": 400, "tempo": 25.0, "pop": 3, "hp": 820, "armadura": "pesada", "vel": 3.1, "visao": 11.0,
		"dano": 20, "tipo_dano": "perfurante", "recarga": 0.9, "alcance": 5.0, "projetil": "tiro", "raio": 0.45,
		"heroi": true, "habilidades": ["granada", "ordem_avanco", "artilharia"],
	},
	# --- Extras dos Forjados ------------------------------------------------------
	"batedor_tunel": {
		"nome": "Batedor do Túnel", "slot": "batedor", "modelo": "anao_batedor", "escala": 0.85,
		"desc": "Rápido para um anão e de visão longa. Descobre armadilhas escondidas por perto.",
		"custo": 55, "tempo": 5.0, "pop": 1, "hp": 85, "armadura": "leve", "vel": 4.3, "visao": 12.0,
		"dano": 6, "tipo_dano": "corte", "recarga": 0.9, "alcance": 1.0, "revela": true, "raio": 0.33,
	},
	"carneiro_guerra": {
		"nome": "Carneiro de Guerra", "slot": "cavalaria", "modelo": "carneiro_guerra", "escala": 0.8,
		"desc": "Investida: o primeiro golpe depois de correr dá dano dobrado.",
		"custo": 170, "tempo": 12.0, "pop": 2, "hp": 320, "armadura": "pesada", "vel": 3.9, "visao": 8.0,
		"dano": 16, "tipo_dano": "corte", "recarga": 1.2, "alcance": 1.3, "investida": true, "raio": 0.55,
	},
	"dirigivel": {
		"nome": "Dirigível", "slot": "voador", "modelo": "dirigivel", "escala": 0.8,
		"desc": "Voa por cima de muros e terreno e solta bombas pequenas.",
		"custo": 160, "tempo": 13.0, "pop": 2, "hp": 170, "armadura": "pesada", "vel": 2.6, "visao": 10.0,
		"dano": 14, "tipo_dano": "cerco", "recarga": 2.0, "alcance": 4.5, "area": 1.0, "projetil": "bomba", "voa": true, "raio": 0.55,
	},
	"minador": {
		"nome": "Minador", "slot": "sapador", "modelo": "anao_minador", "escala": 0.85,
		"desc": "Fura a base da muralha com a broca: em 5 s o trecho desaba.",
		"custo": 110, "tempo": 10.0, "pop": 1, "hp": 170, "armadura": "pesada", "vel": 2.8, "visao": 7.0,
		"dano": 6, "tipo_dano": "cerco", "recarga": 1.0, "alcance": 0.9, "sapa": true, "tempo_sapa": 5.0, "raio": 0.38,
	},
	"heroi_forjado": {
		"nome": "Rei da Bigorna", "slot": "heroi", "modelo": "rei_bigorna", "escala": 0.95,
		"desc": "Herói (um por vez). Sobe de nível com abates. Terremoto, Bastião e Chamado do Clã.",
		"custo": 400, "tempo": 25.0, "pop": 3, "hp": 1050, "armadura": "pesada", "vel": 2.7, "visao": 10.0,
		"dano": 30, "tipo_dano": "balistico", "recarga": 1.4, "alcance": 1.4, "area": 1.0, "raio": 0.55,
		"heroi": true, "habilidades": ["terremoto", "bastiao", "chamado_cla"],
	},
	# --- Extras das Feras ---------------------------------------------------------
	"corredor": {
		"nome": "Corredor das Estepes", "slot": "batedor", "modelo": "fera_corredor", "escala": 0.8,
		"desc": "O mais rápido de todos, de visão longa. Descobre armadilhas escondidas por perto.",
		"custo": 50, "tempo": 5.0, "pop": 1, "hp": 70, "armadura": "leve", "vel": 5.0, "visao": 12.0,
		"dano": 6, "tipo_dano": "corte", "recarga": 0.8, "alcance": 1.0, "revela": true, "raio": 0.32,
	},
	"montador_lobo": {
		"nome": "Montador de Lobo", "slot": "cavalaria", "modelo": "montador_lobo", "escala": 0.8,
		"desc": "Investida: o primeiro golpe depois de correr dá dano dobrado.",
		"custo": 150, "tempo": 11.0, "pop": 2, "hp": 270, "armadura": "leve", "vel": 4.4, "visao": 8.5,
		"dano": 15, "tipo_dano": "corte", "recarga": 1.0, "alcance": 1.2, "investida": true, "raio": 0.5,
	},
	"gaviao": {
		"nome": "Gavião de Guerra", "slot": "voador", "modelo": "gaviao", "escala": 0.8,
		"desc": "Voa por cima de muros e terreno e mergulha nas garras.",
		"custo": 140, "tempo": 11.0, "pop": 2, "hp": 140, "armadura": "leve", "vel": 3.6, "visao": 11.0,
		"dano": 13, "tipo_dano": "corte", "recarga": 1.1, "alcance": 1.3, "voa": true, "raio": 0.5,
	},
	"toupeira": {
		"nome": "Homem-Toupeira", "slot": "sapador", "modelo": "fera_toupeira", "escala": 0.8,
		"desc": "Cava por baixo da muralha: em 6 s o trecho desaba.",
		"custo": 100, "tempo": 9.0, "pop": 1, "hp": 150, "armadura": "leve", "vel": 3.0, "visao": 6.0,
		"dano": 6, "tipo_dano": "cerco", "recarga": 1.0, "alcance": 0.9, "sapa": true, "tempo_sapa": 6.0, "raio": 0.38,
	},
	"heroi_fera": {
		"nome": "O Alfa", "slot": "heroi", "modelo": "alfa", "escala": 1.0,
		"desc": "Herói (um por vez). Sobe de nível com abates. Salto, Uivo e Matilha.",
		"custo": 400, "tempo": 25.0, "pop": 3, "hp": 900, "armadura": "leve", "vel": 3.4, "visao": 10.0,
		"dano": 32, "tipo_dano": "corte", "recarga": 1.0, "alcance": 1.3, "area": 0.8, "raio": 0.55,
		"heroi": true, "habilidades": ["salto", "uivo", "matilha"],
	},
	# Invocado (poder e herói das Feras).
	"lobo": {
		"nome": "Lobo", "slot": "invocado", "modelo": "lobo", "escala": 0.75,
		"custo": 0, "tempo": 0.0, "pop": 0, "hp": 120, "armadura": "leve", "vel": 4.2, "visao": 8.0,
		"dano": 10, "tipo_dano": "corte", "recarga": 0.9, "alcance": 1.0, "raio": 0.4, "vida_util": 30.0,
	},
	# --- Fauna selvagem (neutra; a carne vira ouro para quem caça) ----------------
	"cervo": {
		"nome": "Cervo", "slot": "neutro", "modelo": "cervo", "escala": 0.8, "fauna": "presa",
		"desc": "Pasta em bando e foge de quem chega batendo. Caçar dá ouro.",
		"custo": 0, "tempo": 0.0, "pop": 0, "hp": 70, "armadura": "leve", "vel": 4.6, "visao": 7.0,
		"dano": 0, "tipo_dano": "corte", "recarga": 1.0, "alcance": 0.0, "raio": 0.42, "recompensa": 30,
	},
	"javali": {
		"nome": "Javali", "slot": "neutro", "modelo": "javali", "escala": 0.85, "fauna": "brava",
		"desc": "Bicho bravo: se apanhar, avança em quem bateu. Muita carne.",
		"custo": 0, "tempo": 0.0, "pop": 0, "hp": 230, "armadura": "media", "vel": 3.4, "visao": 6.0,
		"dano": 13, "tipo_dano": "perfurante", "recarga": 1.2, "alcance": 1.0, "raio": 0.5, "recompensa": 55,
	},
	"lobo_cinza": {
		"nome": "Lobo Cinzento", "slot": "neutro", "modelo": "lobo_cinza", "escala": 0.8, "fauna": "predador",
		"desc": "Anda em matilha e ataca coletores sozinhos. Mande uma escolta.",
		"custo": 0, "tempo": 0.0, "pop": 0, "hp": 140, "armadura": "leve", "vel": 4.4, "visao": 9.0,
		"dano": 11, "tipo_dano": "corte", "recarga": 0.9, "alcance": 1.0, "raio": 0.42, "recompensa": 40,
	},
	# --- Neutros dos acampamentos (não treinam; dão ouro a quem mata) ---------------
	"bandido": {
		"nome": "Bandido", "slot": "neutro", "modelo": "explorador_caido", "escala": 0.7,
		"custo": 0, "tempo": 0.0, "pop": 0, "hp": 170, "armadura": "leve", "vel": 2.8, "visao": 6.0,
		"dano": 12, "tipo_dano": "corte", "recarga": 1.1, "alcance": 1.2, "raio": 0.38, "recompensa": 35,
	},
	"atirador_sombra": {
		"nome": "Atirador das Sombras", "slot": "neutro", "modelo": "operario_sombra", "escala": 0.7,
		"custo": 0, "tempo": 0.0, "pop": 0, "hp": 110, "armadura": "leve", "vel": 2.8, "visao": 7.0,
		"dano": 10, "tipo_dano": "perfurante", "recarga": 1.4, "alcance": 5.5, "projetil": "flecha", "raio": 0.35, "recompensa": 40,
	},
	"guardiao_ruina": {
		"nome": "Guardião da Ruína", "slot": "neutro", "modelo": "sentinela_selada", "escala": 0.6,
		"custo": 0, "tempo": 0.0, "pop": 0, "hp": 560, "armadura": "pesada", "vel": 2.0, "visao": 6.0,
		"dano": 26, "tipo_dano": "corte", "recarga": 1.6, "alcance": 1.4, "area": 1.0, "raio": 0.6, "recompensa": 110,
	},
	"mimico": {
		"nome": "Mímico", "slot": "neutro", "modelo": "mimico", "escala": 0.7,
		"custo": 0, "tempo": 0.0, "pop": 0, "hp": 320, "armadura": "pesada", "vel": 2.6, "visao": 5.0,
		"dano": 22, "tipo_dano": "corte", "recarga": 1.2, "alcance": 1.2, "raio": 0.5, "recompensa": 160,
	},
	# Invocado (não treina): inimigo morto que levanta para os Corrompidos.
	"eco": {
		"nome": "Eco Perdido", "slot": "invocado", "modelo": "eco_perdido", "escala": 0.65,
		"custo": 0, "tempo": 0.0, "pop": 0, "hp": 60, "armadura": "leve", "vel": 3.2, "visao": 7.0,
		"dano": 7, "tipo_dano": "magico", "recarga": 1.0, "alcance": 1.1, "raio": 0.3, "vida_util": 30.0,
	},
}

# -----------------------------------------------------------------------------
# ESTRUTURAS
# -----------------------------------------------------------------------------
## categoria: base | barreira | torre. tam = pegada em células (x, z).
## pop_extra = quanto aumenta o limite de população.
## guarnicao = quantos soldados de longo alcance cabem em cima.
## Modos de torre ("modo"): projetil (padrão), cadeia, chamas, feixe, aura, nenhum.
const ESTRUTURAS := {
	"fortaleza": {
		"nome": "Fortaleza", "desc": "Centro da base. Treina coletores e recebe ouro. Dá para erguer outras para expandir (alcance de construção dobrado).",
		"categoria": "base", "custo": 600, "tempo": 60.0, "tam": Vector2i(4, 4), "hp": 3000, "armadura": "estrutura",
		"pop_extra": 10, "deposito": true, "guarnicao": 4, "requer": "quartel", "alcance_extra": true,
		"dano": 8, "tipo_dano": "perfurante", "recarga": 1.2, "alcance": 7.0, "projetil": "flecha",
	},
	"fazenda": {
		"nome": "Fazenda", "desc": "+8 de população.",
		"categoria": "base", "custo": 100, "tempo": 10.0, "tam": Vector2i(2, 2), "hp": 350, "armadura": "estrutura",
		"pop_extra": 8,
	},
	"quartel": {
		"nome": "Quartel", "desc": "Treina a infantaria. Mais quartéis = treino mais rápido.",
		"categoria": "base", "custo": 150, "tempo": 14.0, "tam": Vector2i(3, 3), "hp": 700, "armadura": "estrutura",
	},
	"deposito": {
		"nome": "Depósito", "desc": "Recebe ouro. Construa perto de minas longe da base.",
		"categoria": "base", "custo": 125, "tempo": 12.0, "tam": Vector2i(2, 2), "hp": 450, "armadura": "estrutura",
		"deposito": true,
	},
	"casa": {
		"nome": "Casa", "desc": "Moradores tomam café, leem, brincam e têm filhos. Cada adulto paga 0,2 de ouro por segundo.",
		"categoria": "base", "custo": 90, "tempo": 12.0, "tam": Vector2i(2, 2), "hp": 320, "armadura": "estrutura",
		"casa": true, "imposto": 0.2,
	},
	"extrator": {
		"nome": "Extrator de Ouro", "desc": "Vai colado numa mina. Ligado por canos a um Depósito ou à Fortaleza, puxa 4 de ouro por segundo.",
		"categoria": "base", "custo": 160, "tempo": 15.0, "tam": Vector2i(2, 2), "hp": 420, "armadura": "estrutura",
		"extrator": true, "taxa": 4.0, "requer": "deposito",
	},
	"doca": {
		"nome": "Doca", "desc": "Fica na beira da água e constrói Barcos para levar tropas pelo rio e desembarcar pelo flanco.",
		"categoria": "base", "custo": 140, "tempo": 14.0, "tam": Vector2i(2, 2), "hp": 480, "armadura": "estrutura",
		"doca": true, "requer": "quartel",
	},
	"ferraria": {
		"nome": "Ferraria", "desc": "Libera a unidade pesada, a Muralha e torres avançadas.",
		"categoria": "base", "custo": 160, "tempo": 16.0, "tam": Vector2i(2, 2), "hp": 500, "armadura": "estrutura",
		"requer": "quartel",
	},
	"oficina": {
		"nome": "Oficina", "desc": "Constrói a unidade de cerco.",
		"categoria": "base", "custo": 220, "tempo": 18.0, "tam": Vector2i(3, 3), "hp": 650, "armadura": "estrutura",
		"requer": "ferraria",
	},
	"santuario": {
		"nome": "Santuário", "desc": "Treina a unidade especial. Libera Raios e a torre da facção.",
		"categoria": "base", "custo": 250, "tempo": 20.0, "tam": Vector2i(2, 2), "hp": 550, "armadura": "estrutura",
		"requer": "ferraria",
	},
	"bomba_elixir": {
		"nome": "Bomba de Elixir", "desc": "Suga elixir do chão em qualquer lugar do mapa, sem precisar de base perto. O elixir melhora tropas (cards embaixo). Instável: destruída, explode e fere tudo em volta.",
		"categoria": "base", "custo": 175, "tempo": 16.0, "tam": Vector2i(2, 2), "hp": 380, "armadura": "estrutura",
		"elixir": 0.8, "requer": "quartel", "qualquer_lugar": true, "explode": {"raio": 4.2, "dano": 320.0},
	},
	# --- Barreiras --------------------------------------------------------------
	"palicada": {
		"nome": "Paliçada", "desc": "Muro de madeira barato. Arraste para fazer uma linha.",
		"categoria": "barreira", "custo": 8, "tempo": 2.0, "tam": Vector2i(1, 1), "hp": 220, "armadura": "muro",
		"arrastar": true, "evolui": "muralha",
	},
	"muralha": {
		"nome": "Muralha", "desc": "Pedra com passarela: um arqueiro pode subir em cada bloco.",
		"categoria": "barreira", "custo": 25, "tempo": 4.0, "tam": Vector2i(1, 1), "hp": 750, "armadura": "muro",
		"requer": "ferraria", "arrastar": true, "guarnicao": 1, "evolui": "muralha_reforcada", "caldeirao": true,
	},
	"muralha_reforcada": {
		"nome": "Muralha Reforçada", "desc": "Pedra dupla com cintas de ferro. Só por evolução da Muralha.",
		"categoria": "barreira", "custo": 55, "tempo": 5.0, "tam": Vector2i(1, 1), "hp": 1350, "armadura": "muro",
		"requer": "oficina", "guarnicao": 1, "caldeirao": true, "construivel": false,
	},
	"portao": {
		"nome": "Portão", "desc": "Seu time passa; o inimigo precisa quebrar.",
		"categoria": "barreira", "custo": 40, "tempo": 5.0, "tam": Vector2i(1, 1), "hp": 480, "armadura": "muro",
		"passavel": true,
	},
	"estacas": {
		"nome": "Estacas", "desc": "Inimigos passam devagar e se machucam.",
		"categoria": "barreira", "custo": 15, "tempo": 2.0, "tam": Vector2i(1, 1), "hp": 120, "armadura": "muro",
		"arrastar": true, "armadilha": true, "dano_armadilha": 8.0, "lento": 0.5,
	},
	"cano": {
		"nome": "Cano de Ouro", "desc": "Leva o ouro do Extrator até um Depósito ou à Fortaleza. Todos passam por cima; o inimigo pode quebrar. Arraste.",
		"categoria": "barreira", "custo": 4, "tempo": 1.0, "tam": Vector2i(1, 1), "hp": 90, "armadura": "muro",
		"arrastar": true, "cano": true, "passavel_todos": true, "requer": "deposito",
	},
	"fosso": {
		"nome": "Fosso", "desc": "Cava uma vala que se enche de água. Ninguém atravessa; arraste para fazer a linha.",
		"categoria": "barreira", "custo": 6, "tempo": 3.0, "tam": Vector2i(1, 1), "hp": 200, "armadura": "muro",
		"arrastar": true, "fosso": true, "requer": "quartel",
	},
	"ponte_levadica": {
		"nome": "Ponte Levadiça", "desc": "Vai sobre o fosso ou a água. Abaixada, todos passam; levantada (U), ninguém.",
		"categoria": "barreira", "custo": 60, "tempo": 6.0, "tam": Vector2i(1, 1), "hp": 650, "armadura": "muro",
		"sobre_agua": true, "requer": "quartel",
	},
	"fosso_estacas": {
		"nome": "Fosso com Estacas", "desc": "Armadilha escondida: o inimigo só vê quando cai. Fere e prende por 2 s.",
		"categoria": "barreira", "custo": 30, "tempo": 3.0, "tam": Vector2i(1, 1), "hp": 150, "armadura": "muro",
		"armadilha": true, "dano_armadilha": 0.0, "lento": 0.0, "oculta": true,
		"gatilho": {"dano": 55.0, "tipo": "corte", "prende": 2.0, "recarga": 7.0},
	},
	"mina_terrestre": {
		"nome": "Mina Explosiva", "desc": "Armadilha escondida: explode quando um inimigo pisa. Uso único.",
		"categoria": "barreira", "custo": 45, "tempo": 3.0, "tam": Vector2i(1, 1), "hp": 60, "armadura": "muro",
		"armadilha": true, "dano_armadilha": 0.0, "lento": 0.0, "oculta": true, "requer": "ferraria",
		"gatilho": {"dano": 150.0, "tipo": "fogo", "area": 2.3, "consumivel": true},
	},
	# --- Torres comuns ----------------------------------------------------------
	"torre_flechas": {
		"nome": "Torre de Flechas", "desc": "Defesa básica e rápida. 2 soldados sobem nela.",
		"categoria": "torre", "custo": 110, "tempo": 12.0, "tam": Vector2i(2, 2), "hp": 420, "armadura": "estrutura",
		"dano": 9, "tipo_dano": "perfurante", "recarga": 1.0, "alcance": 9.0, "projetil": "flecha", "guarnicao": 2,
	},
	"torre_balista": {
		"nome": "Torre Balista", "desc": "Virote enorme de longo alcance. Fura armadura pesada.",
		"categoria": "torre", "custo": 160, "tempo": 14.0, "tam": Vector2i(2, 2), "hp": 450, "armadura": "estrutura",
		"dano": 34, "tipo_dano": "balistico", "recarga": 2.6, "alcance": 12.0, "projetil": "virote", "requer": "quartel",
	},
	"torre_geada": {
		"nome": "Torre de Geada", "desc": "Deixa os inimigos lentos numa área.",
		"categoria": "torre", "custo": 160, "tempo": 14.0, "tam": Vector2i(2, 2), "hp": 400, "armadura": "estrutura",
		"dano": 6, "tipo_dano": "magico", "recarga": 1.8, "alcance": 8.0, "area": 1.8, "lento": 0.5,
		"projetil": "gelo", "requer": "quartel",
	},
	"torre_chamas": {
		"nome": "Torre de Chamas", "desc": "Cospe fogo perto: queima grupos que encostam no muro.",
		"categoria": "torre", "custo": 180, "tempo": 14.0, "tam": Vector2i(2, 2), "hp": 480, "armadura": "estrutura",
		"modo": "chamas", "dano": 7, "tipo_dano": "fogo", "recarga": 0.35, "alcance": 4.5, "area": 1.4,
		"requer": "ferraria",
	},
	"torre_canhao": {
		"nome": "Torre de Canhão", "desc": "Explosão em área. Lenta para recarregar.",
		"categoria": "torre", "custo": 230, "tempo": 16.0, "tam": Vector2i(2, 2), "hp": 520, "armadura": "estrutura",
		"dano": 32, "tipo_dano": "cerco", "recarga": 3.2, "alcance": 10.0, "min_alcance": 2.0, "area": 2.0,
		"projetil": "bala", "requer": "ferraria",
	},
	"torre_raios": {
		"nome": "Torre de Raios", "desc": "O raio salta entre até 4 inimigos.",
		"categoria": "torre", "custo": 280, "tempo": 18.0, "tam": Vector2i(2, 2), "hp": 460, "armadura": "estrutura",
		"modo": "cadeia", "dano": 20, "tipo_dano": "magico", "recarga": 2.0, "alcance": 9.0, "cadeia": 4,
		"requer": "santuario",
	},
	"posto_guarda": {
		"nome": "Posto de Guarda", "desc": "Não atira sozinho: 5 soldados sobem e ganham alcance e proteção.",
		"categoria": "torre", "custo": 140, "tempo": 12.0, "tam": Vector2i(2, 2), "hp": 900, "armadura": "estrutura",
		"modo": "nenhum", "guarnicao": 5, "requer": "quartel",
	},
	"torre_reparo": {
		"nome": "Torre de Reparo", "desc": "Conserta muros e torres e cura soldados por perto.",
		"categoria": "torre", "custo": 190, "tempo": 15.0, "tam": Vector2i(2, 2), "hp": 380, "armadura": "estrutura",
		"modo": "aura", "cura": 6.0, "repara": 10.0, "recarga": 1.0, "alcance": 6.0, "requer": "ferraria",
	},
	# --- Torres exclusivas de facção -------------------------------------------
	"torre_sino": {
		"nome": "Torre do Sino", "desc": "Humanos. O sino dá coragem: aliados por perto levam 30% menos dano.",
		"categoria": "torre", "faccao": "humanos", "custo": 220, "tempo": 16.0, "tam": Vector2i(2, 2), "hp": 650,
		"armadura": "estrutura", "modo": "aura", "protecao": 0.3, "recarga": 1.0, "alcance": 7.0,
		"dano": 9, "tipo_dano": "perfurante", "projetil": "flecha", "alcance_ataque": 8.0, "guarnicao": 2,
		"requer": "santuario",
	},
	"torre_bombas": {
		"nome": "Torre de Bombas", "desc": "Goblins. Arremessa 3 bombas de uma vez, meio sem mira.",
		"categoria": "torre", "faccao": "goblins", "custo": 200, "tempo": 14.0, "tam": Vector2i(2, 2), "hp": 420,
		"armadura": "estrutura", "dano": 18, "tipo_dano": "cerco", "recarga": 3.0, "alcance": 10.0, "area": 1.6,
		"projetil": "bomba", "rajada": 3, "espalha": 2.0, "requer": "santuario",
	},
	"obelisco": {
		"nome": "Obelisco Prismático", "desc": "Mágicos. Feixe contínuo que esquenta: quanto mais tempo no alvo, mais dano.",
		"categoria": "torre", "faccao": "magicos", "custo": 260, "tempo": 18.0, "tam": Vector2i(2, 2), "hp": 480,
		"armadura": "estrutura", "modo": "feixe", "dano": 4, "dano_max": 30, "tipo_dano": "magico", "recarga": 0.25,
		"alcance": 9.0, "requer": "santuario",
	},
	"poco_lodo": {
		"nome": "Poço de Lodo", "desc": "Afogados. Lodo em volta: inimigos ficam bem lentos e se machucam.",
		"categoria": "torre", "faccao": "afogados", "custo": 210, "tempo": 15.0, "tam": Vector2i(2, 2), "hp": 560,
		"armadura": "estrutura", "modo": "aura", "dano": 5, "tipo_dano": "magico", "lodo": 0.55, "recarga": 1.0,
		"alcance": 6.0, "requer": "santuario",
	},
	"totem_devorador": {
		"nome": "Totem Devorador", "desc": "Corrompidos. Suga a vida de todos os inimigos em volta e cura os aliados.",
		"categoria": "torre", "faccao": "corrompidos", "custo": 230, "tempo": 16.0, "tam": Vector2i(2, 2), "hp": 520,
		"armadura": "estrutura", "modo": "aura", "dano": 5, "tipo_dano": "magico", "dreno": true, "recarga": 1.0,
		"alcance": 5.5, "requer": "santuario",
	},
	"torre_vapor": {
		"nome": "Canhão Gêmeo", "desc": "Forjados. Dois canos a vapor: tiros pesados que arrebentam blindados.",
		"categoria": "torre", "faccao": "forjados", "custo": 230, "tempo": 16.0, "tam": Vector2i(2, 2), "hp": 600,
		"armadura": "estrutura", "dano": 30, "tipo_dano": "balistico", "recarga": 2.4, "alcance": 9.5, "area": 0.8,
		"projetil": "bala", "rajada": 2, "espalha": 0.6, "requer": "santuario",
	},
	"ninho_metralhadora": {
		"nome": "Ninho de Metralhadora", "desc": "Spec Ops. Bunker de sacos de areia com metralhadora: chuva de tiros em infantaria.",
		"categoria": "torre", "faccao": "specops", "custo": 220, "tempo": 15.0, "tam": Vector2i(2, 2), "hp": 580,
		"armadura": "estrutura", "dano": 6, "tipo_dano": "perfurante", "recarga": 0.6, "alcance": 8.0,
		"projetil": "tiro", "rajada": 3, "espalha": 0.0, "som": "metralhadora", "requer": "santuario",
	},
	"torre_espinhos": {
		"nome": "Árvore de Espinhos", "desc": "Feras. Dispara leques de espinhos: ótima contra multidões de armadura leve.",
		"categoria": "torre", "faccao": "feras", "custo": 200, "tempo": 14.0, "tam": Vector2i(2, 2), "hp": 460,
		"armadura": "estrutura", "dano": 7, "tipo_dano": "perfurante", "recarga": 1.1, "alcance": 8.0,
		"projetil": "flecha", "rajada": 4, "espalha": 2.2, "requer": "santuario",
	},
	# --- Construções gerais novas -----------------------------------------------------
	"torre_vigia": {
		"nome": "Torre de Vigia", "desc": "Não ataca. Enxerga muito longe e revela armadilhas escondidas em volta.",
		"categoria": "torre", "custo": 70, "tempo": 8.0, "tam": Vector2i(1, 1), "hp": 260, "armadura": "estrutura",
		"modo": "nenhum", "alcance": 15.0, "revela": 8.0, "guarnicao": 1,
	},
	"torre_morteiro": {
		"nome": "Morteiro", "desc": "Alcance enorme e dano em área, mas não acerta quem está perto.",
		"categoria": "torre", "custo": 240, "tempo": 16.0, "tam": Vector2i(2, 2), "hp": 420, "armadura": "estrutura",
		"dano": 34, "tipo_dano": "fogo", "recarga": 4.5, "alcance": 14.0, "min_alcance": 4.5, "area": 2.0,
		"projetil": "bomba", "requer": "oficina",
	},
	"estandarte_guerra": {
		"nome": "Estandarte de Guerra", "desc": "Soldados por perto causam 15% mais dano e atacam 10% mais rápido.",
		"categoria": "torre", "custo": 160, "tempo": 12.0, "tam": Vector2i(1, 1), "hp": 300, "armadura": "estrutura",
		"modo": "aura", "inspira": 0.15, "recarga": 1.0, "alcance": 7.0, "requer": "quartel",
	},
	"mercado": {
		"nome": "Mercado", "desc": "Rende 2 de ouro por segundo e as caravanas pagam 25% a mais.",
		"categoria": "base", "custo": 260, "tempo": 18.0, "tam": Vector2i(3, 3), "hp": 650, "armadura": "estrutura",
		"renda": 2.0, "requer": "deposito",
	},
}

## Abas da barra lateral. "#unidades" = unidades da facção do jogador;
## "#torre" = torre exclusiva da facção.
const ABAS := [
	{"nome": "Base", "itens": ["fortaleza", "fazenda", "quartel", "deposito", "ferraria", "oficina", "santuario", "casa", "mercado", "extrator", "cano", "doca", "caravana", "barco"]},
	{"nome": "Exército", "itens": ["#unidades", "bomba_elixir"]},
	{"nome": "Muralhas", "itens": ["palicada", "muralha", "portao", "estacas", "fosso", "ponte_levadica", "fosso_estacas", "mina_terrestre"]},
	{"nome": "Torres", "itens": ["torre_flechas", "torre_balista", "torre_geada", "torre_chamas", "torre_canhao", "torre_raios", "torre_morteiro", "posto_guarda", "torre_reparo", "torre_vigia", "estandarte_guerra", "#torre"]},
]


# -----------------------------------------------------------------------------
# MELHORIAS
# -----------------------------------------------------------------------------
## Caldeirão de óleo (muralhas): despeja óleo em quem encosta no muro.
const CALDEIRAO := {"custo": 40, "dano": 38.0, "tipo_dano": "fogo", "recarga": 4.0, "alcance": 1.3, "lento": 0.45}

## Ramos de nível 2 das torres: cada torre escolhe UM. Chaves especiais:
## *_mult multiplicam o valor original; *_mais somam; o resto substitui.
const RAMOS := {
	"torre_flechas": [
		{"id": "rajada", "nome": "Rajada", "desc": "Três flechas por disparo.", "rajada": 3, "espalha": 0.9},
		{"id": "perfurante", "nome": "Flecha Perfurante", "desc": "Dano x2,2 e fura armadura pesada.", "dano_mult": 2.2, "tipo_dano": "balistico"},
	],
	"torre_balista": [
		{"id": "repetidora", "nome": "Repetidora", "desc": "Recarrega duas vezes mais rápido.", "recarga_mult": 0.5},
		{"id": "arpao", "nome": "Arpão", "desc": "Dano x1,5 e deixa o alvo bem lento.", "dano_mult": 1.5, "lento": 0.6},
	],
	"torre_geada": [
		{"id": "nevasca", "nome": "Nevasca", "desc": "Área de gelo quase duas vezes maior.", "area_mult": 1.8},
		{"id": "congelar", "nome": "Congelar", "desc": "Quase para o inimigo e dá mais dano.", "lento": 0.85, "dano_mult": 1.8},
	],
	"torre_chamas": [
		{"id": "inferno", "nome": "Inferno", "desc": "Dano x1,6 em área maior.", "dano_mult": 1.6, "area_mult": 1.5},
		{"id": "lanca", "nome": "Lança-Chamas", "desc": "+2,5 de alcance.", "alcance_mais": 2.5},
	],
	"torre_canhao": [
		{"id": "morteiro", "nome": "Morteiro", "desc": "+4 de alcance, explosão maior.", "alcance_mais": 4.0, "area_mult": 1.3},
		{"id": "metralha", "nome": "Metralha", "desc": "Quatro balas espalhadas, recarga menor.", "rajada": 4, "espalha": 1.7, "dano_mult": 0.6, "recarga_mult": 0.8},
	],
	"torre_raios": [
		{"id": "tempestade", "nome": "Tempestade", "desc": "O raio salta em até 7 inimigos.", "cadeia": 7},
		{"id": "sobrecarga", "nome": "Sobrecarga", "desc": "Dano x1,8.", "dano_mult": 1.8},
	],
	"posto_guarda": [
		{"id": "ameias", "nome": "Ameias Largas", "desc": "Cabem 8 soldados.", "guarnicao": 8},
		{"id": "seteiras", "nome": "Seteiras", "desc": "Soldados lá em cima ganham +2 de alcance extra.", "bonus_guarnicao": 2.0},
	],
	"torre_reparo": [
		{"id": "engenheiros", "nome": "Engenheiros", "desc": "Conserta muros e torres duas vezes mais.", "repara_mult": 2.0},
		{"id": "enfermaria", "nome": "Enfermaria", "desc": "Cura soldados 2,5 vezes mais.", "cura_mult": 2.5},
	],
	"torre_sino": [
		{"id": "carrilhao", "nome": "Carrilhão", "desc": "Proteção de 45% e alcance maior.", "protecao": 0.45, "alcance_mais": 2.0},
		{"id": "sentinela", "nome": "Sentinela", "desc": "Flechas com dano x2 e +3 de alcance.", "dano_mult": 2.0, "alcance_ataque_mais": 3.0},
	],
	"torre_bombas": [
		{"id": "barris", "nome": "Barris de Pólvora", "desc": "Explosões 50% maiores.", "area_mult": 1.5},
		{"id": "saraivada", "nome": "Saraivada", "desc": "Cinco bombas por vez.", "rajada": 5},
	],
	"obelisco": [
		{"id": "prisma", "nome": "Prisma Puro", "desc": "Esquenta até 1,6 vez mais dano.", "dano_max_mult": 1.6},
		{"id": "refracao", "nome": "Refração", "desc": "+3 de alcance.", "alcance_mais": 3.0},
	],
	"poco_lodo": [
		{"id": "pantano", "nome": "Pântano", "desc": "+3 de alcance.", "alcance_mais": 3.0},
		{"id": "areia_movedica", "nome": "Areia Movediça", "desc": "Quase prende o inimigo.", "lodo": 0.85},
	],
	"totem_devorador": [
		{"id": "fome", "nome": "Fome", "desc": "Suga quase o dobro.", "dano_mult": 1.8},
		{"id": "comunhao", "nome": "Comunhão", "desc": "+3 de alcance.", "alcance_mais": 3.0},
	],
}


# -----------------------------------------------------------------------------
# HABILIDADES DE HERÓI E PODERES DE FACÇÃO
# -----------------------------------------------------------------------------
## "alvo": "ponto" (clica no chão) ou "" (na hora). "efeito" é lido pelo
## Efeito do jogo (scripts/partida/habilidades.gd).
const HABILIDADES := {
	"investida": {"nome": "Investida", "desc": "Avança até 8 células e atropela quem estiver no caminho.", "recarga": 16.0, "alvo": "ponto", "alcance": 8.0,
		"efeito": {"tipo": "investida", "dano": 45.0, "tipo_dano": "corte", "lento": 0.9, "duracao": 1.2}},
	"grito": {"nome": "Grito de Guerra", "desc": "Aliados por perto causam 35% mais dano por 10 s.", "recarga": 30.0, "alvo": "",
		"efeito": {"tipo": "buff", "buff": "furia", "valor": 0.35, "raio": 8.0, "duracao": 10.0}},
	"escudo_real": {"nome": "Escudo Real", "desc": "Aliados por perto levam metade do dano por 8 s.", "recarga": 35.0, "alvo": "",
		"efeito": {"tipo": "buff", "buff": "protecao", "valor": 0.5, "raio": 7.0, "duracao": 8.0}},
	"barril": {"nome": "Barril Explosivo", "desc": "Arremessa um barril de pólvora: grande explosão.", "recarga": 18.0, "alvo": "ponto", "alcance": 9.0,
		"efeito": {"tipo": "area", "dano": 120.0, "tipo_dano": "cerco", "raio": 2.5, "atraso": 0.6, "cor": Color("#ffb02e")}},
	"frenesi": {"nome": "Frenesi", "desc": "Aliados por perto atacam 60% mais rápido por 10 s.", "recarga": 30.0, "alvo": "",
		"efeito": {"tipo": "buff", "buff": "pressa", "valor": 0.6, "raio": 8.0, "duracao": 10.0}},
	"saque": {"nome": "Saque", "desc": "Arrebenta o prédio inimigo mais perto e rouba ouro.", "recarga": 40.0, "alvo": "",
		"efeito": {"tipo": "saque", "dano": 220.0, "raio": 4.0}},
	"nevasca": {"nome": "Nevasca", "desc": "Tempestade de gelo: inimigos na área ficam bem lentos e se machucam.", "recarga": 25.0, "alvo": "ponto", "alcance": 10.0,
		"efeito": {"tipo": "dot", "dps": 12.0, "tipo_dano": "magico", "raio": 4.0, "duracao": 6.0, "lento": 0.7, "cor": Color("#c9f4ff")}},
	"teleporte": {"nome": "Teleporte", "desc": "Some e reaparece no ponto escolhido.", "recarga": 20.0, "alvo": "ponto", "alcance": 12.0,
		"efeito": {"tipo": "teleporte"}},
	"prisao_gelo": {"nome": "Prisão de Gelo", "desc": "Congela os inimigos no ponto por 3 s.", "recarga": 18.0, "alvo": "ponto", "alcance": 8.0,
		"efeito": {"tipo": "area", "dano": 40.0, "tipo_dano": "magico", "raio": 1.8, "lento": 1.0, "duracao": 3.0, "cor": Color("#8fe3ff")}},
	"granada": {"nome": "Granada", "desc": "Arremessa uma granada: explode depois de um instante.", "recarga": 16.0, "alvo": "ponto", "alcance": 8.0,
		"efeito": {"tipo": "area", "dano": 95.0, "tipo_dano": "cerco", "raio": 2.2, "atraso": 0.8, "cor": Color("#ffb02e")}},
	"ordem_avanco": {"nome": "Ordem de Avanço", "desc": "Aliados por perto atacam 50% mais rápido por 10 s.", "recarga": 30.0, "alvo": "",
		"efeito": {"tipo": "buff", "buff": "pressa", "valor": 0.5, "raio": 8.0, "duracao": 10.0}},
	"artilharia": {"nome": "Apoio de Artilharia", "desc": "Seis obuses caem no ponto em 2,5 s.", "recarga": 40.0, "alvo": "ponto", "alcance": 12.0,
		"efeito": {"tipo": "chuva", "dano": 48.0, "tipo_dano": "cerco", "raio": 3.5, "n": 6, "duracao": 2.5, "cor": Color("#ffb02e")}},
	"dreno": {"nome": "Dreno", "desc": "Suga 25 de vida de cada inimigo em volta e se cura.", "recarga": 20.0, "alvo": "",
		"efeito": {"tipo": "dreno", "dano": 25.0, "raio": 5.0}},
	"levantar": {"nome": "Levantar Mortos", "desc": "Quatro Ecos saem do chão para lutar por 30 s.", "recarga": 40.0, "alvo": "",
		"efeito": {"tipo": "invocar", "unidade": "eco", "n": 4}},
	"meteoro": {"nome": "Meteoro", "desc": "Um meteoro cai no ponto depois de 1 s.", "recarga": 30.0, "alvo": "ponto", "alcance": 11.0,
		"efeito": {"tipo": "area", "dano": 150.0, "tipo_dano": "cerco", "raio": 2.5, "atraso": 1.0, "cor": Color("#c070ff")}},
	"ancora": {"nome": "Âncora", "desc": "Crava a âncora: dano e lentidão forte na área.", "recarga": 22.0, "alvo": "ponto", "alcance": 7.0,
		"efeito": {"tipo": "area", "dano": 60.0, "tipo_dano": "corte", "raio": 2.5, "lento": 0.6, "duracao": 4.0, "cor": Color("#5affc8")}},
	"mare": {"nome": "Maré", "desc": "Cura 70 de vida dos aliados por perto.", "recarga": 30.0, "alvo": "",
		"efeito": {"tipo": "cura", "valor": 70.0, "raio": 8.0}},
	"afogar": {"nome": "Afogar", "desc": "Água sobe na área: dano contínuo por 5 s.", "recarga": 25.0, "alvo": "ponto", "alcance": 9.0,
		"efeito": {"tipo": "dot", "dps": 16.0, "tipo_dano": "magico", "raio": 2.5, "duracao": 5.0, "lento": 0.4, "cor": Color("#3fe0b0")}},
	"terremoto": {"nome": "Terremoto", "desc": "Bate a bigorna no chão: dano em área (forte contra prédios) e atordoa por 1,5 s.", "recarga": 24.0, "alvo": "ponto", "alcance": 7.0,
		"efeito": {"tipo": "area", "dano": 80.0, "tipo_dano": "cerco", "raio": 3.0, "lento": 0.95, "duracao": 1.5, "cor": Color("#ff9a4a")}},
	"bastiao": {"nome": "Bastião", "desc": "Aliados por perto levam 40% menos dano por 10 s.", "recarga": 32.0, "alvo": "",
		"efeito": {"tipo": "buff", "buff": "protecao", "valor": 0.4, "raio": 8.0, "duracao": 10.0}},
	"chamado_cla": {"nome": "Chamado do Clã", "desc": "Três machadeiros saem do túnel para lutar por 30 s.", "recarga": 40.0, "alvo": "",
		"efeito": {"tipo": "invocar", "unidade": "machadeiro", "n": 3, "vida_util": 30.0}},
	"salto": {"nome": "Salto", "desc": "Pula até 8 células e esmaga quem estiver no caminho.", "recarga": 14.0, "alvo": "ponto", "alcance": 8.0,
		"efeito": {"tipo": "investida", "dano": 50.0, "tipo_dano": "corte", "lento": 0.6, "duracao": 1.5}},
	"uivo": {"nome": "Uivo", "desc": "Aliados por perto atacam 40% mais rápido e causam 20% mais dano por 10 s.", "recarga": 32.0, "alvo": "",
		"efeito": {"tipo": "buff", "buff": "pressa", "valor": 0.4, "furia": 0.2, "raio": 8.0, "duracao": 10.0}},
	"matilha": {"nome": "Matilha", "desc": "Quatro lobos chegam correndo para lutar por 30 s.", "recarga": 38.0, "alvo": "",
		"efeito": {"tipo": "invocar", "unidade": "lobo", "n": 4, "vida_util": 30.0}},
}

## Poder global de cada facção (T): recarga longa, mira em qualquer ponto visível.
const PODERES := {
	"humanos": {"nome": "Convocar Milícia", "desc": "Seis lanceiros aparecem no ponto e lutam por 40 s.", "recarga": 150.0,
		"efeito": {"tipo": "invocar", "unidade": "lanceiro", "n": 6, "vida_util": 40.0}},
	"goblins": {"nome": "Exército de Sucata", "desc": "Oito goblins saqueadores aparecem e lutam por 35 s.", "recarga": 150.0,
		"efeito": {"tipo": "invocar", "unidade": "goblin_saqueador", "n": 8, "vida_util": 35.0}},
	"magicos": {"nome": "Grande Nevasca", "desc": "Nevasca enorme por 8 s: inimigos lentos e feridos.", "recarga": 150.0,
		"efeito": {"tipo": "dot", "dps": 12.0, "tipo_dano": "magico", "raio": 6.0, "duracao": 8.0, "lento": 0.6, "cor": Color("#c9f4ff")}},
	"corrompidos": {"nome": "Chuva de Meteoros", "desc": "Dez meteoros caem na área em 4 s.", "recarga": 150.0,
		"efeito": {"tipo": "chuva", "dano": 70.0, "tipo_dano": "cerco", "raio": 5.0, "n": 10, "duracao": 4.0, "cor": Color("#c070ff")}},
	"afogados": {"nome": "Maré Alta", "desc": "A água sobe: inimigos quase param por 6 s e os aliados na área se curam.", "recarga": 150.0,
		"efeito": {"tipo": "area", "dano": 40.0, "tipo_dano": "magico", "raio": 6.0, "lento": 0.85, "duracao": 6.0, "cura": 60.0, "cor": Color("#3fe0b0")}},
	"forjados": {"nome": "Terremoto", "desc": "A terra treme na área por 3 s: dano pesado em prédios e inimigos quase parados.", "recarga": 150.0,
		"efeito": {"tipo": "chuva", "dano": 55.0, "tipo_dano": "cerco", "raio": 5.5, "n": 9, "duracao": 3.0, "lento": 0.8, "cor": Color("#ff9a4a")}},
	"specops": {"nome": "Ataque Aéreo", "desc": "Aviões passam e soltam dez bombas na área em 3 s.", "recarga": 150.0,
		"efeito": {"tipo": "chuva", "dano": 62.0, "tipo_dano": "cerco", "raio": 5.0, "n": 10, "duracao": 3.0, "cor": Color("#ffb02e")}},
	"feras": {"nome": "Debandada", "desc": "Oito lobos aparecem no ponto e caçam por 30 s.", "recarga": 150.0,
		"efeito": {"tipo": "invocar", "unidade": "lobo", "n": 8, "vida_util": 30.0}},
}

## Veteranos: abates para cada estrela (heróis vão até 5).
const ESTRELAS := [3, 8, 15, 24, 35]


static func custo_ramo(tipo: String) -> int:
	return int(round(float(ESTRUTURAS[tipo]["custo"]) * 0.6 / 5.0)) * 5


## Info da torre com o ramo aplicado (cópia).
static func aplicar_ramo(base: Dictionary, ramo: Dictionary) -> Dictionary:
	var r := base.duplicate()
	for k: String in ramo:
		if k in ["id", "nome", "desc"]:
			continue
		var v = ramo[k]
		if k.ends_with("_mult"):
			var chave := k.trim_suffix("_mult")
			if r.has(chave):
				r[chave] = float(r[chave]) * float(v)
		elif k.ends_with("_mais"):
			var chave := k.trim_suffix("_mais")
			if chave == "alcance_ataque" and not r.has(chave):
				continue
			r[chave] = float(r.get(chave, 0.0)) + float(v)
		else:
			r[k] = v
	return r


## Custo para evoluir uma barreira (a diferença de preço).
static func custo_evolucao(de: String) -> int:
	var para: String = ESTRUTURAS[de].get("evolui", "")
	if para == "":
		return 0
	return maxi(5, int(ESTRUTURAS[para]["custo"]) - int(ESTRUTURAS[de]["custo"]))


static func eh_unidade(tipo: String) -> bool:
	return UNIDADES.has(tipo)


static func info(tipo: String) -> Dictionary:
	if UNIDADES.has(tipo):
		return UNIDADES[tipo]
	return ESTRUTURAS.get(tipo, {})


static func multiplicador(tipo_dano: String, armadura: String) -> float:
	return DANO_X_ARMADURA.get(tipo_dano, {}).get(armadura, 1.0)


## Itens de uma aba, já resolvidos para a facção.
static func itens_aba(aba: int, faccao: String) -> Array:
	var lista: Array = []
	for it: String in ABAS[aba]["itens"]:
		if it == "#unidades":
			lista.append_array(FACCOES[faccao]["unidades"])
			lista.append_array(FACCOES[faccao].get("extras", []))
		elif it == "#torre":
			lista.append(FACCOES[faccao]["torre"])
		else:
			lista.append(it)
	return lista


## Nome de exibição (prédios mudam de nome por facção).
static func nome(tipo: String, faccao: String) -> String:
	var nomes: Dictionary = FACCOES.get(faccao, {}).get("predios", {})
	if nomes.has(tipo):
		return nomes[tipo]
	return info(tipo).get("nome", tipo)


## Prédio onde a unidade treina.
static func predio_da_unidade(tipo: String) -> String:
	return PREDIO_DO_SLOT.get(UNIDADES[tipo]["slot"], "")


## Prédio que precisa existir para liberar este item ("" = nenhum).
static func requisito(tipo: String) -> String:
	if UNIDADES.has(tipo):
		var slot: String = UNIDADES[tipo]["slot"]
		if REQUER_DO_SLOT.has(slot):
			return REQUER_DO_SLOT[slot]
		return predio_da_unidade(tipo)
	return ESTRUTURAS.get(tipo, {}).get("requer", "")
