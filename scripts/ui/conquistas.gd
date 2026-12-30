class_name Conquistas
extends RefCounted
## Conquistas do jogador, salvas em user://conquistas.cfg (nos testes
## automáticos, em conquistas_teste.cfg, para não mexer no perfil de verdade).

const LISTA := [
	["primeira_vitoria", "Primeira Vitória", "Vença uma partida."],
	["vitoria_humanos", "Coroa dos Homens", "Vença com os Humanos."],
	["vitoria_goblins", "Rei da Sucata", "Vença com os Goblins."],
	["vitoria_magicos", "Arquimago", "Vença com os Mágicos."],
	["vitoria_corrompidos", "Senhor da Fenda", "Vença com os Corrompidos."],
	["vitoria_afogados", "Maré Alta", "Vença com os Afogados do Pântano."],
	["vitoria_forjados", "Martelo da Montanha", "Vença com os Forjados."],
	["vitoria_feras", "Rei da Matilha", "Vença com as Feras."],
	["vitoria_specops", "Missão Cumprida", "Vença com a Spec Ops."],
	["cinco_faccoes", "Oito Bandeiras", "Vença com todas as oito facções."],
	["elixir_3", "Tropa de Elite", "Leve um tipo de tropa a 3 estrelas de elixir."],
	["relampago", "Guerra Relâmpago", "Vença em menos de 12 minutos."],
	["intacta", "Fortaleza Intacta", "Vença sem a sua Fortaleza cair abaixo da metade da vida."],
	["heroi_5", "Lenda Viva", "Leve um herói ao nível 5."],
	["exercito_60", "Grande Exército", "Tenha 60 de população em soldados ao mesmo tempo."],
	["construtor", "Mestre de Obras", "Construa 40 barreiras numa partida."],
	["saqueador", "Saqueador", "Saqueie uma caravana inimiga."],
	["almirante", "Almirante", "Desembarque tropas de um barco."],
	["gelo", "Travessia Gelada", "Ande com suas tropas sobre um rio congelado."],
	["mercador", "Bom Negócio", "Compre algo do mercador viajante."],
	["meteoro", "Caçador de Estrelas", "Colete ouro de uma mina de meteoro."],
	["ondas_10", "Resistência", "Sobreviva a 10 ondas da horda."],
	["ondas_25", "Inquebrável", "Sobreviva a 25 ondas da horda."],
	["chefe", "Mata-Chefe", "Derrote um chefe da horda."],
	["infinito_10", "Muralha Viva", "Aguente 10 minutos nas Hordas Infinitas."],
	["infinito_25", "Eterno", "Aguente 25 minutos nas Hordas Infinitas."],
	["resistencia", "Vinte Ondas", "Vença o modo Resistência."],
	["cacador", "Caçador de Chefes", "Derrote os oito chefes da Caçada aos Chefes."],
	["modo_fortaleza", "Aríete", "Vença um Cerco ao Castelo."],
	["modo_regicidio", "Regicida", "Vença uma partida de Regicídio."],
	["modo_colina", "Rei da Colina", "Vença segurando a colina por 3 minutos."],
	["modo_ouro", "Febre do Ouro", "Vença a Corrida do Ouro."],
	["modo_blitz", "Relâmpago de Guerra", "Vença uma Blitz."],
	["modo_caos", "Olho do Furacão", "Vença uma Guerra com Hordas."],
]

static var _cfg: ConfigFile


static func _arquivo() -> String:
	return "user://conquistas_teste.cfg" if not OS.get_cmdline_user_args().is_empty() else "user://conquistas.cfg"


static func _carregar() -> void:
	if _cfg != null:
		return
	_cfg = ConfigFile.new()
	_cfg.load(_arquivo())


static func tem(id: String) -> bool:
	_carregar()
	return _cfg.has_section_key("feitas", id)


## true se a conquista é nova (e já salva).
static func desbloquear(id: String) -> bool:
	_carregar()
	if tem(id) or _indice(id) < 0:
		return false
	_cfg.set_value("feitas", id, Time.get_date_string_from_system())
	_cfg.save(_arquivo())
	return true


static func _indice(id: String) -> int:
	for i in LISTA.size():
		if LISTA[i][0] == id:
			return i
	return -1


static func nome(id: String) -> String:
	var i := _indice(id)
	return LISTA[i][1] if i >= 0 else id


static func desc(id: String) -> String:
	var i := _indice(id)
	return LISTA[i][2] if i >= 0 else ""


static func data(id: String) -> String:
	_carregar()
	return str(_cfg.get_value("feitas", id, ""))


static func feitas() -> int:
	var n := 0
	for c in LISTA:
		if tem(c[0]):
			n += 1
	return n


static func recorde_ondas() -> int:
	return recorde("ondas")


## Recorde de um modo contra a horda: ondas (ondas, resistência), chefes
## derrotados (chefes) ou segundos aguentados (infinito).
static func recorde(chave: String) -> int:
	_carregar()
	return int(_cfg.get_value("recordes", chave, 0))


## Guarda o recorde; true se bateu o anterior.
static func registrar_recorde(chave: String, n: int) -> bool:
	_carregar()
	if n <= recorde(chave):
		return false
	_cfg.set_value("recordes", chave, n)
	_cfg.save(_arquivo())
	return true


static func registrar_ondas(n: int) -> bool:
	return registrar_recorde("ondas", n)


## Recorde para mostrar no menu (texto).
static func texto_recorde(variante: String) -> String:
	var r := recorde(variante)
	match variante:
		"infinito": return "Recorde: %d:%02d" % [r / 60, r % 60]
		"chefes": return "Recorde: %d de 8 chefes" % r
	return "Recorde: %d onda%s" % [r, "s" if r != 1 else ""]
