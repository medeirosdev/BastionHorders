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
	_carregar()
	return int(_cfg.get_value("recordes", "ondas", 0))


## Guarda o recorde de ondas; true se bateu o anterior.
static func registrar_ondas(n: int) -> bool:
	_carregar()
	if n <= recorde_ondas():
		return false
	_cfg.set_value("recordes", "ondas", n)
	_cfg.save(_arquivo())
	return true
