class_name Fauna
extends RefCounted
## Bichos selvagens do mapa, donos: os neutros (time 9).
##   cervo   (presa)    pasta em bando e foge quando apanha. Dá ouro (carne).
##   javali  (brava)    pasta sozinho; se apanhar, avança em quem bateu.
##   lobo    (predador) anda em matilha e ataca coletores sozinhos, longe de
##                      soldados. Larga a presa se aparecer escolta.
## Tudo sorteado pelo partida.rng e rodando no passo da simulação (igual nas
## duas máquinas da rede). Os bandos voltam a aparecer um tempo depois de
## caçados, para a carne não acabar.

const PENSAR := 0.5
const RAIO_PASTO := 4.5
const COLEIRA := 20.0           # o lobo desiste de perseguir longe da toca
const RENASCER := 150.0
const DIST_BASES := 22.0

var partida: Partida
var bandos: Array = []          # [{"tipo", "casa": Vector3, "n", "membros": Array, "t_renascer": float}]
var _t := 0.0
var _estado: Dictionary = {}    # Unidade -> {"t": float}


func _init(p: Partida) -> void:
	partida = p
	_espalhar()


## Um bando de cada tipo por quadrante (o mapa é espelhado: todos têm o mesmo).
func _espalhar() -> void:
	var mapa := partida.mapa
	var bases: Array = []
	for j in partida.jogadores:
		var f := j.fortaleza()
		if f:
			bases.append(f.global_position)
	var meia := Vector2i(mapa.largura / 2, mapa.altura / 2)
	var planos := [["cervo", 3], ["cervo", 2], ["javali", 1], ["lobo_cinza", 2]]
	for plano: Array in planos:
		# sorteia o ponto no quadrante de cima à esquerda e espelha nos outros
		var escolhido := Vector2i(-1, -1)
		for k in 60:
			var c := Vector2i(partida.rng.randi_range(6, meia.x - 3), partida.rng.randi_range(6, meia.y - 3))
			var ok := true
			for cc in mapa._espelhos(c):
				if not _bom_lugar(cc, bases):
					ok = false
					break
			if ok:
				escolhido = c
				break
		if escolhido.x < 0:
			continue
		var vistos: Dictionary = {}
		for cc in mapa._espelhos(escolhido):
			if vistos.has(cc):
				continue
			vistos[cc] = true
			var b := {"tipo": plano[0], "casa": Mapa.centro_celula(cc), "n": plano[1], "membros": [], "t_renascer": 0.0}
			bandos.append(b)
			_povoar(b)
	print("fauna: %d bandos" % bandos.size())


func _bom_lugar(c: Vector2i, bases: Array) -> bool:
	var mapa := partida.mapa
	if not mapa.dentro(c) or not mapa.terreno_livre(c) or mapa.ocupante.has(c):
		return false
	var p := Mapa.centro_celula(c)
	for b: Vector3 in bases:
		if Vector2(p.x - b.x, p.z - b.z).length() < DIST_BASES:
			return false
	for m: Mina in partida.minas:
		if m.distancia_borda(p) < 4.0:
			return false
	for a: Dictionary in partida.acampamentos:
		var ca: Vector3 = a["centro"]
		if Vector2(p.x - ca.x, p.z - ca.z).length() < 8.0:
			return false
	return true


func _povoar(b: Dictionary) -> void:
	var casa: Vector3 = b["casa"]
	var lista: Array = []
	for k in int(b["n"]):
		var ang := TAU * k / maxf(1.0, float(b["n"]))
		var c := partida.mapa.livre_mais_proxima(Mapa.celula_de(casa + Vector3(cos(ang), 0, sin(ang)) * 1.3), 9, 5)
		var u := partida.criar_unidade(b["tipo"], partida.neutros, Mapa.centro_celula(c))
		u.rotation.y = partida.rng.randf() * TAU
		lista.append(u)
		_estado[u] = {"t": partida.rng.randf_range(1.0, 6.0), "fuga": 0.0}
	b["membros"] = lista


func processar(dt: float) -> void:
	if partida.terminou:
		return
	_t -= dt
	if _t > 0.0:
		return
	_t = PENSAR
	for b: Dictionary in bandos:
		var vivos: Array = (b["membros"] as Array).filter(func(u) -> bool: return is_instance_valid(u) and (u as Unidade).vivo)
		b["membros"] = vivos
		if vivos.is_empty():
			b["t_renascer"] = float(b["t_renascer"]) + PENSAR
			if float(b["t_renascer"]) >= RENASCER and _ninguem_perto(b["casa"]):
				b["t_renascer"] = 0.0
				_povoar(b)
			continue
		match String(b["tipo"]):
			"lobo_cinza":
				_matilha(b, vivos)
			_:
				for u: Unidade in vivos:
					_pastar(b, u)


## Ninguém dos jogadores por perto (o bando não brota na cara de alguém).
func _ninguem_perto(p: Vector3) -> bool:
	for e: Entidade in partida.inimigos_em(p, 9.0, 9):
		if e is Unidade:
			return false
	return true


func _pastar(b: Dictionary, u: Unidade) -> void:
	var est: Dictionary = _estado.get(u, {"t": 0.0, "fuga": 0.0})
	_estado[u] = est
	var agressor: Entidade = u.agressor if is_instance_valid(u.agressor) and (u.agressor as Entidade).vivo else null
	if agressor != null and u.global_position.distance_to(agressor.global_position) < 12.0:
		if u.tipo == "javali":
			if u.ordem != Unidade.Ordem.ATACAR or u.alvo_ordem != agressor:
				u.mandar_atacar(agressor)
				Efeitos.texto(partida, u.global_position + Vector3(0, 0.6, 0), "!", Color("#ff6a4a"), 64)
				partida.tocar_som("javali", u.global_position, -4.0)
			return
		if u.tipo == "cervo":
			# corre para longe de quem bateu, e repensa a cada 2 s
			est["fuga"] = float(est.get("fuga", 0.0)) - PENSAR
			if float(est["fuga"]) <= 0.0:
				est["fuga"] = 2.0
				var fuga := u.global_position - agressor.global_position
				fuga.y = 0
				fuga = fuga.normalized() if fuga.length() > 0.1 else Vector3(1, 0, 0)
				var cf := partida.mapa.livre_mais_proxima(Mapa.celula_de(u.global_position + fuga * 9.0), 9, 6)
				u.mandar_mover(Mapa.centro_celula(cf))
				partida.tocar_som("cervo", u.global_position, -8.0)
			return
	u.agressor = null
	est["fuga"] = 0.0
	if u.ordem == Unidade.Ordem.ATACAR and u.tipo != "lobo_cinza":
		u.parar()
	est["t"] = float(est["t"]) - PENSAR
	if est["t"] > 0.0:
		return
	est["t"] = partida.rng.randf_range(4.0, 10.0)
	var casa: Vector3 = b["casa"]
	var off := Vector3(partida.rng.randf_range(-RAIO_PASTO, RAIO_PASTO), 0, partida.rng.randf_range(-RAIO_PASTO, RAIO_PASTO))
	var c := Mapa.celula_de(casa + off)
	if partida.mapa.dentro(c) and partida.mapa.terreno_livre(c) and not partida.mapa.ocupante.has(c):
		u.mandar_mover(Mapa.centro_celula(c))
	if u.hp < u.hp_max:
		u.curar(u.hp_max * 0.05)


func _matilha(b: Dictionary, lobos: Array) -> void:
	var casa: Vector3 = b["casa"]
	var centro := Vector3.ZERO
	for u: Unidade in lobos:
		centro += u.global_position
	centro /= lobos.size()
	var alvo: Unidade = b.get("alvo") if is_instance_valid(b.get("alvo")) else null
	if alvo != null and (not alvo.vivo or _escoltado(alvo) or alvo.global_position.distance_to(casa) > COLEIRA):
		alvo = null
		for u: Unidade in lobos:
			u.mandar_mover(casa)
	# quem apanha revida (mesmo sem presa)
	for u: Unidade in lobos:
		if alvo == null and is_instance_valid(u.agressor) and (u.agressor as Entidade).vivo \
				and u.agressor is Unidade and u.global_position.distance_to(casa) < COLEIRA:
			alvo = u.agressor as Unidade
	if alvo == null:
		alvo = _presa_sozinha(centro, 10.0, casa)
		if alvo != null:
			Efeitos.texto(partida, centro + Vector3(0, 0.8, 0), "Auuu!", Color("#c8c8d0"), 52)
			partida.tocar_som("lobo_uivo", centro, -4.0)
	b["alvo"] = alvo
	if alvo != null:
		for u: Unidade in lobos:
			if u.ordem != Unidade.Ordem.ATACAR or u.alvo_ordem != alvo:
				u.mandar_atacar(alvo)
		return
	for u: Unidade in lobos:
		u.agressor = null
		if u.ordem == Unidade.Ordem.ATACAR:
			u.mandar_mover(casa)
		_pastar(b, u)


## Coletor (ou caravana) inimigo sem nenhum soldado do dono por perto.
func _presa_sozinha(p: Vector3, r: float, casa: Vector3) -> Unidade:
	var melhor: Unidade = null
	var melhor_d := INF
	for e: Entidade in partida.inimigos_em(p, r, 9):
		var u := e as Unidade
		if u == null or not u.vivo or u.voa or u.barco or u.guarnicao != null:
			continue
		if not (u.eh_coletor() or u.info.get("caravana", false)):
			continue
		if u.global_position.distance_to(casa) > COLEIRA - 2.0 or _escoltado(u):
			continue
		var d := u.global_position.distance_to(p)
		if d < melhor_d:
			melhor_d = d
			melhor = u
	return melhor


func _escoltado(u: Unidade) -> bool:
	for e: Entidade in partida._entidades_em(u.global_position, 6.0):
		if not e.vivo or e.time != u.time or e == u:
			continue
		if e is Unidade and (e as Unidade).pode_atacar() and not (e as Unidade).eh_coletor() \
				and e.global_position.distance_to(u.global_position) <= 6.0:
			return true
		if e is Estrutura and (e as Estrutura).info.get("categoria", "") == "torre" and (e as Estrutura).construida \
				and e.distancia_borda(u.global_position) <= 6.0:
			return true
	return false
