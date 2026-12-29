class_name Sobrevivencia
extends RefCounted
## Modo Sobrevivência: dois jogadores (humanos ou IA) defendem juntos contra
## ondas de uma horda cada vez maior, vindas do norte. A cada 10 ondas vem um
## chefe. Matar dá ouro; vencer uma onda dá um bônus. Acaba quando as duas
## bases caem: o placar é a última onda vencida.

const PREPARO := 100.0
const INTERVALO := 55.0
const ONDA_CHEFE := 10

var partida: Partida
var horda: Jogador
var onda := 0              # onda atual (já chamada)
var vencidas := 0          # ondas com todos os inimigos mortos
var t_proxima := PREPARO
var _vivos_da_onda: Dictionary = {}  # onda -> Array de Unidade
var _t_ordens := 0.0
var spawns: Array[Vector2i] = []
var recorde := false


func _init(p: Partida) -> void:
	partida = p
	horda = Jogador.new(0, 1, "humanos")
	horda.idx = 8
	horda.nome = "Horda"
	horda.cor = Color("#8a2a4a")
	horda.humano = false
	# teste: --onda=N começa já na onda N (com 10 s de preparo)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--onda="):
			onda = maxi(0, int(a.split("=")[1]) - 1)
			vencidas = onda
			t_proxima = 10.0


func configurar_spawns(pontos: Array) -> void:
	spawns.clear()
	for c in pontos:
		spawns.append(c)


func processar(dt: float) -> void:
	if partida.terminou:
		return
	t_proxima -= dt
	if t_proxima <= 0.0:
		t_proxima = INTERVALO + minf(float(onda), 20.0)
		_chamar_onda()
	_t_ordens -= dt
	if _t_ordens <= 0.0:
		_t_ordens = 2.0
		_dar_ordens()
		_checar_ondas()


func _defensores() -> Array:
	return partida.jogadores.filter(func(j: Jogador) -> bool: return not j.eliminado)


## Facção da onda (gira entre as cinco).
func faccao_da_onda(n: int) -> String:
	return Dados.ORDEM_FACCOES[(n - 1) % Dados.ORDEM_FACCOES.size()]


func _chamar_onda() -> void:
	onda += 1
	var fac := faccao_da_onda(onda)
	var roster: Array = Dados.FACCOES[fac]["unidades"]
	var extras: Array = Dados.FACCOES[fac].get("extras", [])
	# pool por fase: [tipo, peso]
	var pool: Array = [[roster[1], 5], [roster[2], 4]]
	if onda >= 4:
		pool.append([roster[3], 3])
	if onda >= 5:
		pool.append([roster[4], 2])
	if onda >= 6 and extras.size() >= 4:
		pool.append([extras[1], 2])
		pool.append([extras[2], 2])
	if onda >= 8:
		pool.append([roster[5], 1])
		if extras.size() >= 4:
			pool.append([extras[3], 1])
	var orcamento := 6 + onda * 3
	var lista: Array = []
	var peso_total := 0
	for par: Array in pool:
		peso_total += int(par[1])
	while orcamento > 0 and lista.size() < 45:
		var r := partida.rng.randi() % peso_total
		var t: String = pool[0][0]
		for par: Array in pool:
			r -= int(par[1])
			if r < 0:
				t = par[0]
				break
		lista.append(t)
		orcamento -= int(Dados.UNIDADES[t]["pop"])
	var criados: Array = []
	var chefe := onda % ONDA_CHEFE == 0
	var sp: Vector2i = spawns[partida.rng.randi() % maxi(1, spawns.size())] if not spawns.is_empty() else Vector2i(partida.mapa.largura / 2, 6)
	var mult_hp := 1.0 + 0.06 * float(onda - 1)
	var mult_dano := 1.0 + 0.035 * float(onda - 1)
	for i in lista.size():
		var ang := TAU * float(i) / 9.0
		var anel := 1.0 + float(i / 9) * 1.2
		var c := partida.mapa.livre_mais_proxima(sp + Vector2i(roundi(cos(ang) * anel), roundi(sin(ang) * anel)), 1, 8)
		var u := partida.criar_unidade(lista[i], horda, Mapa.centro_celula(c))
		_reforcar(u, mult_hp, mult_dano)
		u.set_meta("premio", 3 + int(u.info.get("pop", 1)) * 3)
		criados.append(u)
	if chefe and extras.size() >= 5:
		var c2 := partida.mapa.livre_mais_proxima(sp, 1, 8)
		var b := partida.criar_unidade(extras[4], horda, Mapa.centro_celula(c2))
		_reforcar(b, 6.0 + float(onda / ONDA_CHEFE) * 2.0, 2.0 + float(onda / ONDA_CHEFE) * 0.3)
		b.rig.scale *= 1.6
		b.set_meta("chefe", true)
		b.set_meta("premio", 300 + onda * 10)
		criados.append(b)
	_vivos_da_onda[onda] = criados
	for u: Unidade in criados:
		_atacar(u)
	var pos := Mapa.centro_celula(sp)
	var nome_fac: String = Dados.FACCOES[fac]["nome"]
	for j in partida.jogadores:
		if j.humano:
			if chefe:
				j.avisar("Onda %d: um CHEFE %s vem com a horda!" % [onda, nome_fac.to_upper()], Color("#ff5a7a"), pos)
			else:
				j.avisar("Onda %d chegando: %d inimigos (%s)." % [onda, criados.size(), nome_fac], Color("#ff8a6a"), pos)
	if partida.humanos_veem():
		Som.tocar("alerta", null, -2.0)


func _reforcar(u: Unidade, mult_hp: float, mult_dano: float) -> void:
	u.hp_max *= mult_hp
	u.hp = u.hp_max
	u.dano *= mult_dano


## Alvo mais perto entre as estruturas dos defensores (prédios antes de muros).
func _alvo_para(u: Unidade) -> Vector3:
	var melhor := Vector3.INF
	var melhor_d := INF
	for j in _defensores():
		for e: Estrutura in j.estruturas:
			if not e.vivo:
				continue
			var d := e.global_position.distance_squared_to(u.global_position)
			if e.info["categoria"] == "barreira":
				d *= 4.0
			if d < melhor_d:
				melhor_d = d
				melhor = e.global_position
	return melhor


func _atacar(u: Unidade) -> void:
	var alvo := _alvo_para(u)
	if alvo != Vector3.INF:
		u.mandar_atacar_mover(alvo)


## Quem ficou parado (chegou ao destino ou perdeu o alvo) segue para outra estrutura.
func _dar_ordens() -> void:
	for u: Unidade in horda.unidades:
		if u.vivo and u.ordem == Unidade.Ordem.PARADO:
			_atacar(u)


func _checar_ondas() -> void:
	for n in _vivos_da_onda.keys():
		var vivos: Array = (_vivos_da_onda[n] as Array).filter(func(u) -> bool: return is_instance_valid(u) and (u as Unidade).vivo)
		_vivos_da_onda[n] = vivos
		if vivos.is_empty():
			_vivos_da_onda.erase(n)
			vencidas = maxi(vencidas, int(n))
			var bonus := 60 + int(n) * 12
			for j in _defensores():
				j.receber_ouro(bonus)
				if j.humano:
					j.avisar("Onda %d vencida! +%d de ouro." % [int(n), bonus], Color("#ffd870"))
			if vencidas >= 10:
				for j in partida.jogadores:
					partida.estatisticas.marcar(j, "ondas_10")
			if vencidas >= 25:
				for j in partida.jogadores:
					partida.estatisticas.marcar(j, "ondas_25")


func texto_hud() -> String:
	if onda == 0:
		return "Preparem-se · 1ª onda em %d s" % ceili(t_proxima)
	var vivos := 0
	for u: Unidade in horda.unidades:
		if u.vivo:
			vivos += 1
	return "Onda %d · %d inimigos · próxima em %d s" % [onda, vivos, ceili(t_proxima)]
