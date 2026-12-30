class_name Estatisticas
extends RefCounted
## Números da partida para a tela final (exército e ouro ao longo do tempo,
## unidade mais letal, herói da partida) e o acompanhamento das conquistas.
## Tudo roda no passo da simulação, mas só lê o estado: não mexe no jogo.

const PERIODO := 10.0

var partida: Partida
var historico: Dictionary = {}     # idx -> Array de [tempo, exército (pop), ouro coletado]
var abates_tipo: Dictionary = {}   # idx -> {tipo: abates}
var melhor: Dictionary = {}        # idx -> {tipo, abates, heroi, nivel, faccao}
var barreiras: Dictionary = {}     # idx -> barreiras construídas
var pico_exercito: Dictionary = {} # idx -> maior exército (pop)
var forte_min: Dictionary = {}     # idx -> menor vida da Fortaleza (fração)
var novas: Array = []              # conquistas desbloqueadas nesta partida
var _t := 0.0
var _t_seg := 0.0


func _init(p: Partida) -> void:
	partida = p
	for j in p.jogadores:
		historico[j.idx] = []
		abates_tipo[j.idx] = {}
		melhor[j.idx] = {}
		barreiras[j.idx] = 0
		pico_exercito[j.idx] = 0
		forte_min[j.idx] = 1.0


func processar(dt: float) -> void:
	_t -= dt
	if _t <= 0.0:
		_t = PERIODO
		_amostrar()
	_t_seg -= dt
	if _t_seg <= 0.0:
		_t_seg = 1.0
		for j in partida.jogadores:
			var f := j.fortaleza()
			if f:
				forte_min[j.idx] = minf(float(forte_min[j.idx]), f.hp / f.hp_max)
		if partida.mapa.congelado and int(partida.tempo) % 2 == 0:
			for j in partida.jogadores:
				if not j.humano:
					continue
				for u: Unidade in j.unidades:
					if u.vivo and u.a_bordo == null and partida.mapa.eh_gelo(Mapa.celula_de(u.global_position)):
						marcar(j, "gelo")
						break


func _amostrar() -> void:
	for j in partida.jogadores:
		var ex := exercito(j)
		(historico[j.idx] as Array).append([partida.tempo, ex, j.ouro_coletado])
		pico_exercito[j.idx] = maxi(int(pico_exercito[j.idx]), ex)
		if ex >= 60:
			marcar(j, "exercito_60")


static func exercito(j: Jogador) -> int:
	var n := 0
	for u: Unidade in j.unidades:
		if u.vivo and not u.eh_coletor() and not u.barco and not u.info.get("caravana", false):
			n += int(u.info.get("pop", 1))
	return n


## Alguém do jogador matou `morto`.
func abate(atacante: Unidade, morto: Entidade) -> void:
	var j := atacante.jogador
	if j == null or not abates_tipo.has(j.idx):
		return
	var por_tipo: Dictionary = abates_tipo[j.idx]
	por_tipo[atacante.tipo] = int(por_tipo.get(atacante.tipo, 0)) + 1
	var m: Dictionary = melhor[j.idx]
	if atacante.abates > int(m.get("abates", 0)):
		melhor[j.idx] = {"tipo": atacante.tipo, "abates": atacante.abates, "heroi": atacante.heroi,
			"nivel": atacante.nivel(), "faccao": j.faccao, "cor": j.cor, "nome_j": j.nome}
	if atacante.heroi and atacante.nivel() >= 5:
		marcar(j, "heroi_5")
	if morto.has_meta("chefe"):
		marcar(j, "chefe")


func construiu(j: Jogador, tipo: String) -> void:
	if not barreiras.has(j.idx):
		return
	if Dados.ESTRUTURAS[tipo]["categoria"] == "barreira" and not Dados.ESTRUTURAS[tipo].get("cano", false):
		barreiras[j.idx] = int(barreiras[j.idx]) + 1
		if int(barreiras[j.idx]) >= 40:
			marcar(j, "construtor")


func desembarque(j: Jogador) -> void:
	marcar(j, "almirante")


## Desbloqueia uma conquista para o jogador humano desta máquina.
func marcar(j: Jogador, id: String) -> void:
	if j == null or not j.humano or partida.tutorial != null:
		return
	if partida.rede and j.idx != partida.rede.local_idx:
		return
	if Conquistas.desbloquear(id):
		novas.append(id)
		j.avisar("★ Conquista desbloqueada: %s" % Conquistas.nome(id), Color("#ffd870"))
		Som.tocar("ui_ok", null, -2.0)


## Fim de jogo: conquistas de vitória para os humanos do time vencedor.
func fim(time_vencedor: int) -> void:
	if partida.sobrevivencia or partida.tutorial != null:
		return
	for j in partida.jogadores:
		if j.time != time_vencedor or not j.humano:
			continue
		marcar(j, "primeira_vitoria")
		marcar(j, "vitoria_" + j.faccao)
		if partida.regras and partida.regras.regra != "conquista":
			marcar(j, "modo_" + partida.regras.regra)
		if partida.tempo < 12.0 * 60.0:
			marcar(j, "relampago")
		if float(forte_min.get(j.idx, 0.0)) >= 0.5:
			marcar(j, "intacta")
		var todas := true
		for f in Dados.ORDEM_FACCOES:
			if not Conquistas.tem("vitoria_" + f):
				todas = false
		if todas:
			marcar(j, "cinco_faccoes")


## [tipo, abates] da unidade que mais matou no total, para o jogador.
func unidade_letal(j: Jogador) -> Array:
	var melhor_t := ""
	var n := 0
	for t: String in abates_tipo.get(j.idx, {}):
		if int(abates_tipo[j.idx][t]) > n:
			n = int(abates_tipo[j.idx][t])
			melhor_t = t
	return [melhor_t, n]


## A unidade (de qualquer jogador) com mais abates; heróis ganham empates.
func heroi_da_partida() -> Dictionary:
	var res: Dictionary = {}
	for k in melhor:
		var m: Dictionary = melhor[k]
		if m.is_empty():
			continue
		if res.is_empty() or int(m["abates"]) > int(res["abates"]) or (int(m["abates"]) == int(res["abates"]) and m["heroi"]):
			res = m
	return res
