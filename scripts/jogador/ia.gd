class_name IA
extends Node
## Oponente controlado pelo computador.
##
## A cada meio segundo: mantém os coletores trabalhando, constrói fazendas
## antes de travar a população, segue uma ordem de construção, levanta
## torres e uma linha de muralha virada para o inimigo, treina um exército
## misto e ataca em ondas cada vez maiores. Se a base apanha, todo mundo volta.

var partida: Partida
var j: Jogador
var _t := 0.0
var _t_onda := 0.0
var _tamanho_onda := 10
var _atacando := false
var _ordem_construcao: Array = []
var _muralha_feita := false
var _ritmo := 1.0
## true quando está juntando ouro para o próximo prédio da lista.
var _guardando := false
var _armadilhas_feitas := false
var _t_extrator := 240.0
var _t_reliquia := 200.0
var _t_acampamento := 0.0
var _t_caca := 0.0
## Desembarque pelo rio: 0 preparando, 1 embarcando, 2 navegando.
var _t_barco := 330.0
var _estado_barco := 0
var _t_estado_barco := 0.0
var _alvo_barco := Vector3.INF


func configurar(p: Partida, jog: Jogador) -> void:
	partida = p
	j = jog
	_ritmo = [1.6, 1.0, 0.7][clampi(j.dificuldade, 0, 2)]
	_tamanho_onda = [14, 10, 8][clampi(j.dificuldade, 0, 2)]
	_t_onda = [260.0, 200.0, 160.0][clampi(j.dificuldade, 0, 2)]
	_ordem_construcao = ["fazenda", "quartel", "fazenda", "torre_flechas", "casa", "quartel", "fazenda", "ferraria",
		"torre_flechas", "deposito", "torre_vigia", "fazenda", "casa", "santuario", "torre_geada", "oficina", "fazenda",
		"quartel", "estandarte_guerra", "torre_balista", "mercado", "fazenda", Dados.FACCOES[j.faccao]["torre"],
		"torre_canhao", "fazenda", "posto_guarda", "torre_morteiro", "torre_reparo", "fazenda", "quartel", "fazenda",
		"torre_raios", "estandarte_guerra", "fazenda"]
	if j.dificuldade == 2:
		j.ouro += 150


func _process(delta: float) -> void:
	if j.eliminado or partida.terminou or get_tree().paused:
		return
	_t -= delta
	_t_onda -= delta
	if _t > 0.0:
		return
	_t = 0.5 * _ritmo
	_economia()
	_guardando = false
	_construir()
	if not _guardando or _ameaca() != null or _pop_exercito() < 4:
		_treinar()
	if not _guardando or j.ouro >= 260:
		_melhorias()
	_exercito()
	_herois_e_poderes()
	_barcos()


# --- Barcos ----------------------------------------------------------------------------

func _meu_barco() -> Unidade:
	for u: Unidade in j.unidades:
		if u.vivo and u.barco:
			return u
	return null


func _barcos() -> void:
	if partida.tempo < _t_barco or partida.sobrevivencia or partida.mapa.congelado:
		return
	var b := _meu_barco()
	match _estado_barco:
		0:
			if j.contar("doca") == 0:
				if j.ouro < 180:
					return
				var c := _lugar_doca()
				if c.x < 0 or partida.cmd(j, ["construir", "doca", c]) != "":
					_t_barco = partida.tempo + 150.0  # sem água por perto: tenta bem depois
				return
			if not j.tem_predio("doca"):
				return
			if b == null:
				if partida.na_fila(j, "barco") == 0 and j.ouro >= 160:
					partida.cmd(j, ["treinar", "barco"])
				return
			var alvo := _alvo_ataque()
			if alvo == null:
				return
			var cm := _margem_alcancavel(Mapa.celula_de(b.global_position), Mapa.celula_de(alvo.global_position))
			if cm.x < 0:
				_t_barco = partida.tempo + 300.0  # não dá para chegar no inimigo pela água
				return
			var tropa: Array = []
			for u: Unidade in j.unidades:
				if u.vivo and u.pode_embarcar() and not u.eh_coletor() and u.ordem == Unidade.Ordem.PARADO and u.global_position.distance_to(b.global_position) < 40.0:
					tropa.append(u)
				if tropa.size() >= 7:
					break
			if tropa.size() < 5:
				return
			partida.cmd(j, ["embarcar", partida.nids(tropa), b.nid])
			_estado_barco = 1
			_t_estado_barco = partida.tempo
			_alvo_barco = alvo.global_position
		1:
			if b == null:
				_estado_barco = 0
				return
			var espera := partida.tempo - _t_estado_barco
			if b.carga_barco.size() >= 5 or (espera > 35.0 and b.carga_barco.size() >= 2):
				partida.cmd(j, ["desembarcar", [b.nid], _alvo_barco, false, true])
				_estado_barco = 2
				_t_estado_barco = partida.tempo
			elif espera > 55.0:
				_estado_barco = 0
				_t_barco = partida.tempo + 60.0
		2:
			if b == null or b.carga_barco.is_empty() or partida.tempo - _t_estado_barco > 140.0:
				_estado_barco = 0
				_t_barco = partida.tempo + 200.0


## Lugar para a doca: a beira da água mais perto da fortaleza (até 60 células)
## de onde um barco chega perto do inimigo (o mapa pode ter lagos e fossos soltos).
func _lugar_doca() -> Vector2i:
	var f := j.fortaleza()
	var alvo := _alvo_ataque()
	if f == null or alvo == null:
		return Vector2i(-1, -1)
	var fc := f.celula + f.tam / 2
	var candidatas: Array = []  # [distância, célula]
	for x in range(maxi(0, fc.x - 60), mini(partida.mapa.largura, fc.x + 61)):
		for z in range(maxi(0, fc.y - 60), mini(partida.mapa.altura, fc.y + 61)):
			var c := Vector2i(x, z)
			var d := Vector2(c - fc).length()
			if d <= 60.0 and partida.mapa.agua_vizinha(c, Vector2i(2, 2)) and partida.motivo_nao_construir(j, "doca", c) == "":
				candidatas.append([d, c])
	candidatas.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var vistas := {}  # células de água já cobertas por uma inundação
	for cand: Array in candidatas:
		var agua := partida.mapa.margem_para_barco(cand[1], 3, true)
		if agua.x < 0 or vistas.has(agua):
			continue
		if _margem_alcancavel(agua, Mapa.celula_de(alvo.global_position), vistas).x >= 0:
			return cand[1]
	return Vector2i(-1, -1)


## A margem mais perto de `perto` (até 30 células) que um barco alcança saindo
## de `de` pela água. `vistas` recebe a água inundada (para não repetir).
func _margem_alcancavel(de: Vector2i, perto: Vector2i, vistas := {}) -> Vector2i:
	var m := partida.mapa
	var fila: Array[Vector2i] = [de]
	var visto := {de: true}
	var melhor := Vector2i(-1, -1)
	var melhor_d := 30.0 * 30.0
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var i := 0
	while i < fila.size():
		var c: Vector2i = fila[i]
		i += 1
		vistas[c] = true
		var d := float(Vector2(c - perto).length_squared())
		for v: Vector2i in dirs:
			var p: Vector2i = c + v
			if not m.dentro(p) or visto.has(p):
				continue
			if m.navegavel(p):
				visto[p] = true
				fila.append(p)
			elif d < melhor_d and m.tipo_terreno(p) != Mapa.Terreno.PONTE and m.terreno_livre(p):
				melhor_d = d
				melhor = c
	return melhor


# --- Herói, poderes e formação ------------------------------------------------------------

func _herois_e_poderes() -> void:
	var h := partida.heroi_de(j)
	if h and h.guarnicao == null:
		var habs: Array = h.info.get("habilidades", [])
		var perto := partida.inimigos_em(h.global_position, 7.0, j.time).filter(func(e: Entidade) -> bool: return not e.eh_estrutura)
		for i in habs.size():
			if h.recargas_hab[i] > 0.0:
				continue
			var hab: Dictionary = Dados.HABILIDADES[habs[i]]
			var tipo_ef: String = hab["efeito"]["tipo"]
			var usar := false
			var alvo := h.global_position
			match tipo_ef:
				"area", "dot", "investida":
					var c := _aglomerado(h.global_position, float(hab.get("alcance", 8.0)))
					if c.size() >= 2 or (c.size() == 1 and tipo_ef == "investida"):
						usar = true
						alvo = c[0]
				"teleporte":
					# foge quando está quase morrendo
					if h.hp < h.hp_max * 0.3 and not perto.is_empty() and j.fortaleza():
						usar = true
						alvo = j.fortaleza().global_position + _dir_inimigo() * 4.0
				"cura":
					var feridos := partida.aliados_em(h.global_position, 8.0, j.time).filter(func(u: Unidade) -> bool: return u.hp < u.hp_max * 0.6)
					usar = feridos.size() >= 2
				"saque":
					usar = partida.inimigos_em(h.global_position, 4.0, j.time).any(func(e: Entidade) -> bool: return e.eh_estrutura)
				_:
					usar = perto.size() >= 3
			if usar:
				partida.cmd(j, ["hab", h.nid, i, alvo])
				break
	# poder da facção: no maior bolo de inimigos perto das nossas coisas
	if j.t_poder <= 0.0:
		var ref: Array = []
		for u: Unidade in j.unidades:
			if u.vivo and not u.eh_coletor():
				ref.append(u.global_position)
		var f := j.fortaleza()
		if f:
			ref.append(f.global_position)
		var melhor := Vector3.INF
		var melhor_n := 4
		for p: Vector3 in ref:
			var inim := partida.inimigos_em(p, 6.0, j.time).filter(func(e: Entidade) -> bool: return e is Unidade)
			if inim.size() > melhor_n:
				melhor_n = inim.size()
				melhor = (inim[0] as Entidade).global_position
		if melhor != Vector3.INF:
			partida.cmd(j, ["poder", melhor])


## Posição do inimigo com mais vizinhos no alcance. [pos] ou [] se nada.
func _aglomerado(de: Vector3, alcance: float) -> Array:
	var inim := partida.inimigos_em(de, alcance, j.time).filter(func(e: Entidade) -> bool: return e is Unidade)
	var melhor: Array = []
	var melhor_n := 0
	for e: Entidade in inim:
		var n := 0
		for o: Entidade in inim:
			if o.global_position.distance_to(e.global_position) < 2.5:
				n += 1
		if n > melhor_n:
			melhor_n = n
			melhor = [e.global_position]
	if melhor.is_empty():
		return []
	var res: Array = [melhor[0]]
	for k in melhor_n - 1:
		res.append(melhor[0])
	return res


# --- Melhorias ------------------------------------------------------------------------

## Uma melhoria por vez: ramos de torre, muralhas que evoluem, caldeirões e
## armadilhas na frente do portão.
func _melhorias() -> void:
	_gastar_elixir()
	if j.ouro < 150:
		return
	if partida.tempo > 200.0 and j.tem_predio("quartel") and j.ouro >= 280 \
			and j.contar("bomba_elixir") < (1 if partida.tempo < 520.0 else 2 + mini(j.dificuldade, 1)):
		_bomba_elixir()
		return
	if partida.tempo > 840.0 and j.ouro >= 950 and j.contar("fortaleza") < 2:
		_nova_fortaleza()
		return
	if partida.tempo > _t_extrator and j.tem_predio("deposito") and j.contar("extrator") < 2 and j.ouro >= 230:
		_t_extrator = partida.tempo + 150.0
		_extrator()
		return
	if j.contar("deposito") >= 1 and j.contar("caravana") + partida.na_fila(j, "caravana") < 1 and j.ouro >= 260:
		partida.cmd(j, ["treinar", "caravana"])
		return
	for e: Estrutura in j.estruturas:
		if e.vivo and e.pode_ramo() and j.ouro >= Dados.custo_ramo(e.tipo) + 40:
			partida.cmd(j, ["ramo", [e.nid], randi() % 2])
			return
	if _muralha_feita and not _armadilhas_feitas and j.ouro >= 150:
		_armadilhas()
		return
	for e: Estrutura in j.estruturas:
		if not e.vivo or not e.construida:
			continue
		var para: String = e.info.get("evolui", "")
		if para != "" and j.requisito_ok(para) and j.ouro >= Dados.custo_evolucao(e.tipo) + 90:
			partida.cmd(j, ["evoluir", [e.nid]])
			return
		if e.info.get("caldeirao", false) and not e.caldeirao and j.ouro >= 200:
			partida.cmd(j, ["caldeirao", [e.nid]])
			return


## Extrator colado na mina mais perto da base, com uma linha de canos até a Fortaleza.
func _extrator() -> void:
	var f := j.fortaleza()
	if f == null:
		return
	var m := partida.mina_mais_proxima(f.global_position, 18.0)
	if m == null or m.ouro < 800:
		return
	var melhor := Vector2i(-1, -1)
	var melhor_d := INF
	for x in range(m.celula.x - 3, m.celula.x + Mina.TAM.x + 2):
		for z in range(m.celula.y - 3, m.celula.y + Mina.TAM.y + 2):
			var c := Vector2i(x, z)
			if partida.motivo_nao_construir(j, "extrator", c) != "":
				continue
			var d := Vector3(c.x + 1, 0, c.y + 1).distance_to(f.global_position)
			if d < melhor_d:
				melhor_d = d
				melhor = c
	if melhor.x < 0 or partida.cmd(j, ["construir", "extrator", melhor]) != "":
		return
	# canos: da borda do extrator (lado da Fortaleza) até a borda da Fortaleza
	var ce := Vector2(melhor) + Vector2.ONE
	var cf := Vector2(f.celula) + Vector2(f.tam) * 0.5
	var a := Vector2i(clampi(roundi(cf.x - 0.5), melhor.x - 1, melhor.x + 2), clampi(roundi(cf.y - 0.5), melhor.y - 1, melhor.y + 2))
	if a.x >= melhor.x and a.x <= melhor.x + 1 and a.y >= melhor.y and a.y <= melhor.y + 1:
		a.y = melhor.y + 2 if cf.y > ce.y else melhor.y - 1
	var b := Vector2i(clampi(roundi(ce.x - 0.5), f.celula.x - 1, f.celula.x + f.tam.x), clampi(roundi(ce.y - 0.5), f.celula.y - 1, f.celula.y + f.tam.y))
	partida.cmd(j, ["linha", "cano", a, b])


## Bomba de elixir atrás da base, longe dos outros prédios (ela explode).
func _bomba_elixir() -> void:
	var f := j.fortaleza()
	if f == null:
		return
	var c := _lugar_perto("bomba_elixir", f.global_position - _dir_inimigo() * 9.0, 0, 5)
	if c.x >= 0:
		partida.cmd(j, ["construir", "bomba_elixir", c])


## Estrela de elixir para o tipo de soldado mais numeroso.
func _gastar_elixir() -> void:
	var conta := {}
	for u: Unidade in j.unidades:
		if u.vivo and not u.eh_coletor() and not u.barco:
			conta[u.tipo] = int(conta.get(u.tipo, 0)) + 1
	var melhor := ""
	for t: String in conta:
		if j.nivel_elixir(t) < Dados.ELIXIR_MAX_NIVEL and (melhor == "" or int(conta[t]) > int(conta[melhor])):
			melhor = t
	if melhor != "" and int(conta[melhor]) >= 3 and j.elixir >= Dados.custo_elixir(melhor, j.nivel_elixir(melhor)):
		partida.cmd(j, ["elixir", melhor])


## Segunda fortaleza perto de uma mina boa, para expandir.
func _nova_fortaleza() -> void:
	var f := j.fortaleza()
	if f == null:
		return
	var m := partida.mina_mais_proxima(f.global_position + _dir_inimigo() * 14.0, 30.0)
	if m == null or m.ouro < 2000 or m.global_position.distance_to(f.global_position) < 14.0:
		return
	var c := _lugar_perto("fortaleza", m.global_position, 4, 7)
	if c.x >= 0:
		partida.cmd(j, ["construir", "fortaleza", c])


func _armadilhas() -> void:
	_armadilhas_feitas = true
	var f := j.fortaleza()
	if f == null:
		return
	var d := _dir_inimigo()
	var lado := Vector3(-d.z, 0, d.x)
	var meio := f.global_position + d * 11.5
	var tipos := ["fosso_estacas", "mina_terrestre" if j.requisito_ok("mina_terrestre") else "fosso_estacas", "fosso_estacas"]
	for i in 3:
		partida.cmd(j, ["construir", tipos[i], Mapa.celula_de(meio + lado * float(i - 1) * 1.6)])


# --- Economia ----------------------------------------------------------------------

func _economia() -> void:
	var coletores: Array = []
	for u: Unidade in j.unidades:
		if u.vivo and u.eh_coletor():
			coletores.append(u)
			if u.ordem != Unidade.Ordem.COLETAR:
				var m := partida.mina_mais_proxima(u.global_position, 40.0)
				if m:
					partida.cmd(j, ["coletar", [u.nid], m.nid, m.global_position])
	var alvo_coletores := 9 if partida.tempo < 300 else 13
	var coletor: String = Dados.FACCOES[j.faccao]["unidades"][0]
	if coletores.size() + partida.na_fila(j, coletor) < alvo_coletores and partida.na_fila(j, coletor) < 2:
		partida.cmd(j, ["treinar", coletor])
	# minas da base acabando: depósito perto da próxima mina
	var f := j.fortaleza()
	if f and partida.mina_mais_proxima(f.global_position, 14.0) == null and j.contar("deposito") < 2:
		var m := partida.mina_mais_proxima(f.global_position, 60.0)
		if m and j.pode_pagar(125):
			var c := _lugar_perto("deposito", m.global_position, 3, 7)
			if c.x >= 0:
				partida.cmd(j, ["construir", "deposito", c])


# --- Construção ----------------------------------------------------------------------

func _construir() -> void:
	# fazenda de emergência
	var em_obra := 0
	for e: Estrutura in j.estruturas:
		if not e.construida and e.vivo:
			em_obra += 1
			if e.tipo == "fazenda":
				return
	if j.pop_max < Dados.POP_MAXIMA and j.pop_max - j.pop <= 3 + j.pop / 12 and em_obra < 3:
		_tentar("fazenda")
		return
	if em_obra >= 2:
		return
	if _muralha_se_puder():
		return
	var feitos := {}
	for t: String in _ordem_construcao:
		feitos[t] = feitos.get(t, 0) + 1
		if j.contar(t) < feitos[t]:
			if not j.requisito_ok(t):
				continue
			_tentar(t)
			return
	if j.ouro > 600:
		_tentar("quartel" if j.contar("quartel") < 4 else "torre_flechas")


func _muralha_se_puder() -> bool:
	if not _muralha_feita and j.tem_predio("ferraria") and j.ouro >= 200:
		_muralha()
		return true
	return false


func _tentar(t: String) -> void:
	var custo: int = Dados.ESTRUTURAS[t]["custo"]
	if not j.pode_pagar(custo):
		_guardando = true
		return
	var f := j.fortaleza()
	if f == null:
		return
	var c: Vector2i
	if Dados.ESTRUTURAS[t]["categoria"] == "torre":
		c = _lugar_perto(t, f.global_position + _dir_inimigo() * 6.0, 0, 6)
	else:
		c = _lugar_perto(t, f.global_position - _dir_inimigo() * 2.0, 3, 9)
	if c.x >= 0:
		partida.cmd(j, ["construir", t, c])


func _dir_inimigo() -> Vector3:
	var f := j.fortaleza()
	var alvo := Vector3(partida.mapa.largura * 0.5, 0, partida.mapa.altura * 0.5)
	for o in partida.jogadores:
		if o.time != j.time and not o.eliminado and o.fortaleza():
			alvo = o.fortaleza().global_position
			break
	return (alvo - f.global_position).normalized() if f else Vector3.FORWARD


## Procura uma célula onde a pegada caiba com 1 célula de folga em volta.
func _lugar_perto(t: String, centro: Vector3, r_min: int, r_max: int) -> Vector2i:
	var tam: Vector2i = Dados.ESTRUTURAS[t]["tam"]
	var c0 := Mapa.celula_de(centro) - tam / 2
	var opcoes: Array = []
	for r in range(r_min, r_max + 1):
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				if maxi(absi(x), absi(z)) != r:
					continue
				opcoes.append(c0 + Vector2i(x, z))
		if opcoes.size() > 0:
			opcoes.shuffle()
			for c: Vector2i in opcoes:
				if partida.mapa.area_livre(c - Vector2i.ONE, tam + Vector2i(2, 2)) and not _perto_de_mina(c, tam) \
						and partida.motivo_nao_construir(j, t, c) == "":
					return c
			opcoes.clear()
	return Vector2i(-1, -1)


func _perto_de_mina(c: Vector2i, tam: Vector2i) -> bool:
	var centro := Vector3(c.x + tam.x * 0.5, 0, c.y + tam.y * 0.5)
	for m: Mina in partida.minas:
		if m.distancia_borda(centro) < 2.5:
			return true
	return false


## Linha de muralha (com portão no meio) atravessada na direção do inimigo.
func _muralha() -> void:
	_muralha_feita = true
	var f := j.fortaleza()
	if f == null:
		return
	var d := _dir_inimigo()
	var lado := Vector3(-d.z, 0, d.x)
	var meio := f.global_position + d * 9.0
	var a := Mapa.celula_de(meio - lado * 5.0)
	var b := Mapa.celula_de(meio + lado * 5.0)
	var celulas := Partida.linha_celulas(a, b)
	var tipo_muro := "muralha" if j.tem_predio("ferraria") else "palicada"
	for i in celulas.size():
		var t := "portao" if i == celulas.size() / 2 else tipo_muro
		partida.cmd(j, ["construir", t, celulas[i]])


# --- Exército ------------------------------------------------------------------------

func _treinar() -> void:
	var roster: Array = Dados.FACCOES[j.faccao]["unidades"]
	# pesos: básico, distância, pesado, especial, cerco
	var pesos := [4, 4, 2, 2, 1]
	var reserva := 120 if partida.tempo < 240 else 60
	if j.ouro < reserva:
		return
	var escolhas: Array = []
	for i in range(1, roster.size()):
		var t: String = roster[i]
		if j.requisito_ok(t):
			for k in pesos[i - 1]:
				escolhas.append(t)
	if escolhas.is_empty():
		return
	# extras: batedor, cavalaria, voador, sapador (se o inimigo tem muro) e o herói
	var extras: Array = Dados.FACCOES[j.faccao].get("extras", [])
	if extras.size() >= 5:
		if j.contar(extras[0]) + partida.na_fila(j, extras[0]) < 1 and partida.tempo > 90.0 and j.requisito_ok(extras[0]):
			escolhas.append(extras[0])
			escolhas.append(extras[0])
		if j.requisito_ok(extras[1]):
			for k in 2:
				escolhas.append(extras[1])
		if j.requisito_ok(extras[2]):
			escolhas.append(extras[2])
		if j.requisito_ok(extras[3]) and j.contar(extras[3]) < 2 and _inimigo_tem_muro():
			escolhas.append(extras[3])
		var heroi: String = extras[4]
		if j.requisito_ok(heroi) and not partida.tem_heroi(j):
			if j.ouro >= int(Dados.UNIDADES[heroi]["custo"]) + 20:
				partida.cmd(j, ["treinar", heroi])
				return
			if partida.tempo > 300.0 and _ameaca() == null and _pop_exercito() >= 8:
				return  # junta ouro para o herói
	var t: String = escolhas.pick_random()
	if partida.na_fila(j, t) < 3:
		partida.cmd(j, ["treinar", t])


func _inimigo_tem_muro() -> bool:
	for e: Estrutura in partida.estruturas:
		if e.inimigo_de(j.time) and e.info.get("categoria", "") == "barreira" and not e.info.get("armadilha", false):
			return true
	return false


func _exercito() -> void:
	var soldados: Array = []
	var pop_exercito := 0
	for u: Unidade in j.unidades:
		if u.vivo and not u.eh_coletor() and u.guarnicao == null and u.a_bordo == null and not u.barco \
				and u.ordem != Unidade.Ordem.EMBARCAR and not u.has_meta("rei"):
			soldados.append(u)
			pop_exercito += int(u.info["pop"])
	# arqueiros sobem nas torres/muralhas vazias
	for e: Estrutura in j.estruturas:
		if e.vivo and e.vaga_guarnicao() and e.info["categoria"] != "base":
			for u: Unidade in soldados:
				if u.pode_guarnecer() and u.ordem == Unidade.Ordem.PARADO and u.global_position.distance_to(e.global_position) < 18.0:
					partida.cmd(j, ["entrar", [u.nid], e.nid])
					soldados.erase(u)
					break
	# defesa: inimigo perto da base
	var ameaca := _ameaca()
	if ameaca != null:
		for u: Unidade in soldados:
			if u.ordem != Unidade.Ordem.ATACAR_MOVER or u.destino.distance_to(ameaca.global_position) > 10.0:
				if u.global_position.distance_to(ameaca.global_position) < 40.0:
					partida.cmd(j, ["ir", [u.nid], ameaca.global_position, true])
		return
	# relíquias: um grupinho vai capturar a mais perto que não é nossa
	if partida.tempo > _t_reliquia and soldados.size() >= 8 and not _atacando:
		_t_reliquia = partida.tempo + 45.0
		var f0 := j.fortaleza()
		var alvo_r: Reliquia = null
		for r: Reliquia in partida.reliquias:
			if r.dono != j.time and f0 and (alvo_r == null or r.global_position.distance_to(f0.global_position) < alvo_r.global_position.distance_to(f0.global_position)):
				alvo_r = r
		if alvo_r:
			var n := 0
			for u: Unidade in soldados:
				if u.ordem == Unidade.Ordem.PARADO and n < 4:
					partida.cmd(j, ["ir", [u.nid], alvo_r.global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), true])
					n += 1
	# caça: no começo, dois soldados parados vão atrás de um bicho manso perto
	if partida.fauna and partida.tempo > 45.0 and partida.tempo < 600.0 and soldados.size() >= 3 \
			and not _atacando and partida.tempo > _t_caca:
		_t_caca = partida.tempo + 50.0
		var f2 := j.fortaleza()
		var presa: Unidade = null
		for b: Dictionary in partida.fauna.bandos:
			if b["tipo"] == "lobo_cinza" or not f2:
				continue
			for u: Unidade in b["membros"]:
				if is_instance_valid(u) and u.vivo and u.global_position.distance_to(f2.global_position) < 34.0 \
						and (presa == null or u.global_position.distance_to(f2.global_position) < presa.global_position.distance_to(f2.global_position)):
					presa = u
		if presa:
			var cacadores: Array = []
			for u: Unidade in soldados:
				if u.ordem == Unidade.Ordem.PARADO and cacadores.size() < (3 if presa.tipo == "javali" else 2):
					cacadores.append(u)
			if not cacadores.is_empty():
				partida.cmd(j, ["atacar", partida.nids(cacadores), presa.nid])
	# acampamentos neutros: limpa um de vez em quando (ouro e mina livre)
	if partida.tempo > 280.0 and soldados.size() >= 10 and not _atacando and partida.tempo > _t_acampamento:
		_t_acampamento = partida.tempo + 70.0
		var f1 := j.fortaleza()
		var alvo_a: Vector3 = Vector3.INF
		for a: Dictionary in partida.acampamentos:
			if not a["limpo"] and f1 and (alvo_a == Vector3.INF or (a["centro"] as Vector3).distance_to(f1.global_position) < alvo_a.distance_to(f1.global_position)):
				alvo_a = a["centro"]
		if alvo_a != Vector3.INF:
			var n2 := 0
			for u: Unidade in soldados:
				if u.ordem == Unidade.Ordem.PARADO and n2 < 7:
					partida.cmd(j, ["ir", [u.nid], alvo_a, true])
					n2 += 1
	if _atacando:
		var vivos := 0
		for u: Unidade in soldados:
			if u.ordem == Unidade.Ordem.ATACAR_MOVER or u.ordem == Unidade.Ordem.ATACAR:
				vivos += 1
			elif u.ordem == Unidade.Ordem.PARADO:
				var alvo := _alvo_ataque()
				if alvo:
					partida.cmd(j, ["ir", [u.nid], alvo.global_position, true])
		if vivos < 3:
			_atacando = false
		return
	var colina := partida.regras.ponto_ia() if partida.regras else Vector3.INF
	var limiar := _tamanho_onda if colina == Vector3.INF else maxi(_tamanho_onda, 40)
	if pop_exercito >= limiar or (_t_onda <= 0.0 and pop_exercito >= 6 and colina == Vector3.INF):
		var alvo := _alvo_ataque()
		if alvo == null:
			return
		_atacando = true
		_tamanho_onda = mini(_tamanho_onda + 6, 60)
		_t_onda = 150.0
		partida.cmd(j, ["formacao", partida.nids(soldados), 1 if randf() < 0.6 else 3])
		for u: Unidade in soldados:
			partida.cmd(j, ["ir", [u.nid], alvo.global_position, true])
	elif colina != Vector3.INF:
		# Rei da Colina: o exército fica na colina (e briga por ela)
		for u: Unidade in soldados:
			if u.ordem == Unidade.Ordem.PARADO and Vector2(u.global_position.x - colina.x, u.global_position.z - colina.z).length() > Regras.RAIO_COLINA * 0.7:
				partida.cmd(j, ["ir", [u.nid], colina + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), true])
	else:
		# junta o exército na frente da base
		var f := j.fortaleza()
		if f:
			var ponto := f.global_position + _dir_inimigo() * 6.5
			for u: Unidade in soldados:
				if u.ordem == Unidade.Ordem.PARADO and u.global_position.distance_to(ponto) > 6.0:
					partida.cmd(j, ["ir", [u.nid], ponto + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), false])


func _pop_exercito() -> int:
	var n := 0
	for u: Unidade in j.unidades:
		if u.vivo and not u.eh_coletor():
			n += int(u.info["pop"])
	return n


func _ameaca() -> Entidade:
	for e: Estrutura in j.estruturas:
		if not e.vivo:
			continue
		for x: Entidade in partida.inimigos_em(e.global_position, 9.0, j.time):
			if x is Unidade:
				# bicho pastando não é ameaça; só se estiver atacando alguém nosso
				if x.info.has("fauna"):
					var a = (x as Unidade).alvo
					if a == null or not is_instance_valid(a) or (a as Entidade).time != j.time:
						continue
				return x
	return null


func _alvo_ataque() -> Entidade:
	var f := j.fortaleza()
	var de := f.global_position if f else Vector3.ZERO
	var melhor: Entidade = null
	var melhor_d := INF
	var regra := partida.regras.regra if partida.regras else ""
	if regra == "regicidio":
		# o rei inimigo, se der para chegar perto dele
		for k in partida.regras.reis:
			var rei = partida.regras.reis[k]
			if is_instance_valid(rei) and (rei as Unidade).vivo and (rei as Unidade).inimigo_de(j.time) and not (rei as Unidade).escondida():
				var d0 := (rei as Unidade).global_position.distance_to(de)
				if d0 < melhor_d:
					melhor_d = d0
					melhor = rei
		if melhor:
			return melhor
	for e: Estrutura in partida.estruturas:
		if e.vivo and e.inimigo_de(j.time) and e.info["categoria"] != "barreira" \
				and (regra != "fortaleza" or e.tipo == "fortaleza"):
			var d := e.global_position.distance_to(de)
			if d < melhor_d:
				melhor_d = d
				melhor = e
	if melhor == null and regra == "fortaleza":
		# sem fortaleza inimiga à vista: qualquer prédio
		for e: Estrutura in partida.estruturas:
			if e.vivo and e.inimigo_de(j.time) and e.info["categoria"] != "barreira":
				var d2 := e.global_position.distance_to(de)
				if d2 < melhor_d:
					melhor_d = d2
					melhor = e
	return melhor
