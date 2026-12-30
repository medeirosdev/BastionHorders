class_name Sobrevivencia
extends RefCounted
## A horda (time próprio, controlada aqui). Variantes:
##   ondas        Sobrevivência: ondas cada vez maiores vindas do norte, um
##                chefe a cada 10. Acaba quando as bases caem; o placar é a
##                última onda vencida.
##   resistencia  Resistência: como as ondas, mais duras; vencer a 20ª é vitória.
##   chefes       Caçada aos Chefes: toda onda traz um chefe (uma facção por
##                vez); derrotar os oito é vitória.
##   infinito     Hordas Infinitas: grupos chegando sem parar, cada vez mais
##                rápido. Marés a cada 2:30, chefe a cada 5 min e um mutador
##                novo a cada 3:30. O placar é o tempo aguentado.
##   caos         Guerra com Hordas (partida entre jogadores): a cada 2 min uma
##                horda sem dono sai do centro e ataca quem estiver mais perto.
## Matar dá ouro; vencer uma onda dá bônus (menos no caos).

const PREPARO := 100.0
const INTERVALO := 55.0
const ONDA_CHEFE := 10
const META_RESISTENCIA := 20
const META_CHEFES := 8
const LIMITE_VIVOS := 170       # infinito: segura a horda para o jogo não engasgar
const MARE := 150.0
const CHEFE_INFINITO := 300.0
const MUTADOR := 210.0
const CAOS_INICIO := 240.0
const CAOS_INTERVALO := 120.0

const MUTADORES := {
	"velozes": {"nome": "Velozes", "desc": "a horda anda 25% mais rápido"},
	"blindados": {"nome": "Blindados", "desc": "a horda tem +40% de vida"},
	"furiosos": {"nome": "Furiosos", "desc": "a horda causa +30% de dano"},
	"enxame": {"nome": "Enxame", "desc": "grupos 60% maiores, com menos vida"},
	"alados": {"nome": "Alados", "desc": "voadores vêm junto"},
	"pesados": {"nome": "Pesados", "desc": "mais tropas pesadas e de cerco"},
	"vampiros": {"nome": "Vampiros", "desc": "a horda se cura ao bater"},
}
const ORDEM_MUTADORES := ["velozes", "blindados", "alados", "furiosos", "enxame", "pesados", "vampiros"]

var partida: Partida
var horda: Jogador
var variante := "ondas"
var onda := 0              # onda atual (já chamada); no infinito, marés chamadas
var vencidas := 0          # ondas com todos os inimigos mortos
var chefes_mortos := 0
var abates := 0            # inimigos da horda mortos
var t_proxima := PREPARO
var mutadores: Array[String] = []
var _vivos_da_onda: Dictionary = {}  # onda -> Array de Unidade
var _chefes: Array = []
var _t_ordens := 0.0
var _t_pacote := 0.0
var _t_mare := 0.0
var _t_chefe := 0.0
var _t_mutador := 0.0
var _t_bonus := 60.0
var _inicio := 0.0         # tempo da partida em que a horda começou (infinito)
var _fim := 0.0
var spawns: Array[Vector2i] = []
var recorde := false
var venceu := false


func _init(p: Partida, v := "ondas") -> void:
	partida = p
	variante = v
	horda = Jogador.new(0, 8 if v == "caos" else 1, "humanos")
	horda.idx = 8
	horda.nome = "Horda"
	horda.cor = Color("#8a2a4a")
	horda.humano = false
	match variante:
		"chefes":
			t_proxima = 120.0
		"infinito":
			t_proxima = 75.0
		"caos":
			t_proxima = CAOS_INICIO
	# teste: --onda=N começa já na onda N (com 10 s de preparo); --preparo=s
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--onda="):
			onda = maxi(0, int(a.split("=")[1]) - 1)
			vencidas = onda
			t_proxima = 10.0
		elif a.begins_with("--preparo="):
			t_proxima = float(a.split("=")[1])


## Partida contra a horda (as variantes de caos não contam).
func pve() -> bool:
	return variante != "caos"


func configurar_spawns(pontos: Array) -> void:
	spawns.clear()
	for c in pontos:
		spawns.append(c)


func processar(dt: float) -> void:
	if partida.terminou:
		if _fim <= 0.0:
			_fim = partida.tempo
		return
	if variante == "infinito":
		_processar_infinito(dt)
	else:
		t_proxima -= dt
		if t_proxima <= 0.0:
			match variante:
				"chefes": t_proxima = 95.0
				"resistencia": t_proxima = 50.0 + minf(float(onda), 20.0)
				"caos": t_proxima = CAOS_INTERVALO
				_: t_proxima = INTERVALO + minf(float(onda), 20.0)
			_chamar_onda()
	_t_ordens -= dt
	if _t_ordens <= 0.0:
		_t_ordens = 2.0
		_dar_ordens()
		_checar_ondas()
		_checar_chefes()


func _defensores() -> Array:
	return partida.jogadores.filter(func(j: Jogador) -> bool: return not j.eliminado)


## Facção da onda (gira entre as oito).
func faccao_da_onda(n: int) -> String:
	return Dados.ORDEM_FACCOES[(n - 1) % Dados.ORDEM_FACCOES.size()]


## Sorteia `orcamento` de população em tropas da facção (pool cresce com a fase).
func _sortear(fac: String, fase: int, orcamento: int, maximo: int) -> Array:
	var roster: Array = Dados.FACCOES[fac]["unidades"]
	var extras: Array = Dados.FACCOES[fac].get("extras", [])
	# pool por fase: [tipo, peso]
	var pool: Array = [[roster[1], 5], [roster[2], 4]]
	if fase >= 4:
		pool.append([roster[3], 3])
	if fase >= 5:
		pool.append([roster[4], 2])
	if fase >= 6 and extras.size() >= 4:
		pool.append([extras[1], 2])
		pool.append([extras[2], 2])
	if fase >= 8:
		pool.append([roster[5], 1])
		if extras.size() >= 4:
			pool.append([extras[3], 1])
	if mutadores.has("alados") and extras.size() >= 3:
		pool.append([extras[2], 4])
	if mutadores.has("pesados"):
		pool.append([roster[3], 3])
		pool.append([roster[5], 2])
	var lista: Array = []
	var peso_total := 0
	for par: Array in pool:
		peso_total += int(par[1])
	while orcamento > 0 and lista.size() < maximo:
		var r := partida.rng.randi() % peso_total
		var t: String = pool[0][0]
		for par: Array in pool:
			r -= int(par[1])
			if r < 0:
				t = par[0]
				break
		lista.append(t)
		orcamento -= int(Dados.UNIDADES[t]["pop"])
	return lista


func _ponto_spawn() -> Vector2i:
	if spawns.is_empty():
		return Vector2i(partida.mapa.largura / 2, 6)
	return spawns[partida.rng.randi() % spawns.size()]


## Cria a lista em anéis em volta de `sp`, reforçada pela fase.
func _criar_grupo(lista: Array, sp: Vector2i, mult_hp: float, mult_dano: float) -> Array:
	var criados: Array = []
	for i in lista.size():
		var ang := TAU * float(i) / 9.0
		var anel := 1.0 + float(i / 9) * 1.2
		var c := partida.mapa.livre_mais_proxima(sp + Vector2i(roundi(cos(ang) * anel), roundi(sin(ang) * anel)), 1, 8)
		var u := partida.criar_unidade(lista[i], horda, Mapa.centro_celula(c))
		_reforcar(u, mult_hp, mult_dano)
		u.set_meta("premio", 3 + int(u.info.get("pop", 1)) * 3)
		criados.append(u)
	return criados


func _criar_chefe(fac: String, sp: Vector2i, mult_hp: float, mult_dano: float) -> Unidade:
	var extras: Array = Dados.FACCOES[fac].get("extras", [])
	if extras.size() < 5:
		return null
	var c2 := partida.mapa.livre_mais_proxima(sp, 1, 8)
	var b := partida.criar_unidade(extras[4], horda, Mapa.centro_celula(c2))
	_reforcar(b, mult_hp, mult_dano)
	b.rig.scale *= 1.6
	b.set_meta("chefe", true)
	b.set_meta("premio", 300 + onda * 10)
	_chefes.append(b)
	return b


func _chamar_onda() -> void:
	onda += 1
	var fac := faccao_da_onda(onda)
	var extras: Array = Dados.FACCOES[fac].get("extras", [])
	var orcamento := 6 + onda * 3
	var fase := onda
	match variante:
		"resistencia":
			orcamento = 8 + onda * 4
		"chefes":
			orcamento = 6 + onda * 3
			fase = onda + 3
		"caos":
			orcamento = 5 + onda * 3
			fase = onda + 2
			fac = Dados.ORDEM_FACCOES[partida.rng.randi() % Dados.ORDEM_FACCOES.size()]
			extras = Dados.FACCOES[fac].get("extras", [])
	if variante != "caos":
		orcamento = maxi(2, roundi(float(orcamento) * _fator_solo()))
	var lista := _sortear(fac, fase, orcamento, 45)
	var sp := _ponto_spawn()
	var mult_hp := 1.0 + 0.06 * float(onda - 1)
	var mult_dano := 1.0 + 0.035 * float(onda - 1)
	if variante == "resistencia":
		mult_hp = 1.0 + 0.09 * float(onda - 1)
		mult_dano = 1.0 + 0.05 * float(onda - 1)
	var criados := _criar_grupo(lista, sp, mult_hp, mult_dano)
	var chefe := false
	match variante:
		"chefes":
			chefe = true
		"caos":
			chefe = onda % 4 == 0
		_:
			chefe = onda % ONDA_CHEFE == 0
	if chefe and extras.size() >= 5:
		var k := float(onda / ONDA_CHEFE)
		var hp_c := 6.0 + k * 2.0
		var dano_c := 2.0 + k * 0.3
		if variante == "chefes":
			hp_c = 6.0 + float(onda) * 1.8
			dano_c = 2.0 + float(onda) * 0.18
		elif variante == "caos":
			hp_c = 4.0 + float(onda) * 0.5
			dano_c = 1.6
		var b := _criar_chefe(fac, sp, hp_c, dano_c)
		if b:
			criados.append(b)
	_vivos_da_onda[onda] = criados
	for u: Unidade in criados:
		_atacar(u)
	var pos := Mapa.centro_celula(sp)
	var nome_fac: String = Dados.FACCOES[fac]["nome"]
	for j in partida.jogadores:
		if variante == "caos":
			j.avisar("Uma horda %s saiu do centro do mapa: %d inimigos!" % [nome_fac, criados.size()], Color("#ff8a6a"), pos)
		elif chefe:
			j.avisar("Onda %d: um CHEFE %s vem com a horda!" % [onda, nome_fac.to_upper()], Color("#ff5a7a"), pos)
		else:
			j.avisar("Onda %d chegando: %d inimigos (%s)." % [onda, criados.size(), nome_fac], Color("#ff8a6a"), pos)
	if partida.humanos_veem():
		Som.tocar("alerta", null, -2.0)


# --- Hordas Infinitas ----------------------------------------------------------------------------

## Um defensor só: a horda vem menor.
func _fator_solo() -> float:
	return 0.7 if partida.jogadores.size() == 1 else 1.0


func minutos() -> float:
	return maxf(0.0, partida.tempo - _inicio) / 60.0


func tempo_aguentado() -> float:
	var agora := _fim if _fim > 0.0 else partida.tempo
	return maxf(0.0, agora - _inicio) if _inicio > 0.0 else 0.0


func _processar_infinito(dt: float) -> void:
	if _inicio <= 0.0:
		t_proxima -= dt
		if t_proxima > 0.0:
			return
		_inicio = partida.tempo
		_t_pacote = 0.0
		_t_mare = MARE + 90.0
		_t_chefe = CHEFE_INFINITO
		_t_mutador = MUTADOR
		for j in partida.jogadores:
			j.avisar("A horda chegou. Ela não vai parar.", Color("#ff5a7a"))
		if partida.humanos_veem():
			Som.tocar("alerta", null, -2.0)
	var m := minutos()
	_t_pacote -= dt
	if _t_pacote <= 0.0:
		_t_pacote = maxf(4.0, 14.0 - m * 0.45)
		_pacote(2 + int(m * 1.0), false)
	_t_mare -= dt
	if _t_mare <= 0.0:
		_t_mare = MARE
		onda += 1
		for k in 2:
			_pacote(5 + int(m * 2.5), true)
		for j in partida.jogadores:
			j.avisar("MARÉ %d! A horda vem com tudo." % onda, Color("#ff5a7a"))
		if partida.humanos_veem():
			Som.tocar("alerta", null, -2.0)
	_t_chefe -= dt
	if _t_chefe <= 0.0:
		_t_chefe = CHEFE_INFINITO
		var fac: String = Dados.ORDEM_FACCOES[partida.rng.randi() % Dados.ORDEM_FACCOES.size()]
		var sp := _ponto_spawn()
		var b := _criar_chefe(fac, sp, 6.0 + m * 0.8, 1.8 + m * 0.08)
		if b:
			_aplicar_mutadores(b)
			_atacar(b)
			for j in partida.jogadores:
				j.avisar("Um CHEFE %s entrou na horda!" % String(Dados.FACCOES[fac]["nome"]).to_upper(), Color("#ff5a7a"), Mapa.centro_celula(sp))
	_t_mutador -= dt
	if _t_mutador <= 0.0:
		_t_mutador = MUTADOR
		_novo_mutador()
	_t_bonus -= dt
	if _t_bonus <= 0.0:
		_t_bonus = 60.0
		var bonus := 40 + int(m * 10.0)
		for j in _defensores():
			j.receber_ouro(bonus)
			if j.humano:
				j.avisar("Mais um minuto de pé: +%d de ouro." % bonus, Color("#ffd870"))
		if m >= 10.0:
			for j in partida.jogadores:
				partida.estatisticas.marcar(j, "infinito_10")
		if m >= 25.0:
			for j in partida.jogadores:
				partida.estatisticas.marcar(j, "infinito_25")


func _vivos() -> int:
	var n := 0
	for u: Unidade in horda.unidades:
		if u.vivo:
			n += 1
	return n


func _pacote(orcamento: int, mare: bool) -> void:
	if _vivos() >= LIMITE_VIVOS:
		return
	if mutadores.has("enxame"):
		orcamento = roundi(float(orcamento) * 1.6)
	orcamento = maxi(1, roundi(float(orcamento) * _fator_solo()))
	var m := minutos()
	var fac: String = Dados.ORDEM_FACCOES[partida.rng.randi() % Dados.ORDEM_FACCOES.size()]
	var fase := 2 + int(m * 0.9)
	var lista := _sortear(fac, fase, orcamento, 40 if mare else 16)
	var mult_hp := 1.0 + 0.05 * m
	var mult_dano := 1.0 + 0.03 * m
	var criados := _criar_grupo(lista, _ponto_spawn(), mult_hp, mult_dano)
	for u: Unidade in criados:
		_aplicar_mutadores(u)
		_atacar(u)


func _novo_mutador() -> void:
	var livres: Array = ORDEM_MUTADORES.filter(func(x: String) -> bool: return not mutadores.has(x))
	if livres.is_empty():
		return
	# os três primeiros na ordem (para aprender), os outros sorteados
	var mt: String = livres[0] if mutadores.size() < 3 else livres[partida.rng.randi() % livres.size()]
	mutadores.append(mt)
	for j in partida.jogadores:
		j.avisar("Mutador da horda: %s (%s)." % [MUTADORES[mt]["nome"], MUTADORES[mt]["desc"]], Color("#e08aff"))
	# os vivos também mudam
	for u: Unidade in horda.unidades:
		if u.vivo:
			_aplicar_um(u, mt)


func _aplicar_mutadores(u: Unidade) -> void:
	for mt in mutadores:
		_aplicar_um(u, mt)


func _aplicar_um(u: Unidade, mt: String) -> void:
	match mt:
		"velozes": u.velocidade *= 1.25
		"blindados":
			u.hp_max *= 1.4
			u.hp *= 1.4
		"furiosos": u.dano *= 1.3
		"enxame":
			u.hp_max *= 0.7
			u.hp = minf(u.hp, u.hp_max)
		"vampiros": u.set_meta("vampiro", 0.25)


func nomes_mutadores() -> String:
	var n: Array[String] = []
	for mt in mutadores:
		n.append(MUTADORES[mt]["nome"])
	return ", ".join(n)


# --- Comum ----------------------------------------------------------------------------------------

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


## Morreu alguém da horda (a partida avisa).
func ao_morrer(u: Unidade) -> void:
	if u.jogador == horda:
		abates += 1


func _checar_chefes() -> void:
	for b in _chefes.duplicate():
		if not is_instance_valid(b) or not (b as Unidade).vivo:
			_chefes.erase(b)
			chefes_mortos += 1
			if variante == "chefes":
				for j in partida.jogadores:
					j.avisar("Chefe derrotado! %d de %d." % [chefes_mortos, META_CHEFES], Color("#ffd870"))
				if chefes_mortos >= META_CHEFES:
					_vitoria("cacador")


func _checar_ondas() -> void:
	for n in _vivos_da_onda.keys():
		var vivos: Array = (_vivos_da_onda[n] as Array).filter(func(u) -> bool: return is_instance_valid(u) and (u as Unidade).vivo)
		_vivos_da_onda[n] = vivos
		if vivos.is_empty():
			_vivos_da_onda.erase(n)
			if variante == "caos":
				continue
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
			if variante == "resistencia" and vencidas >= META_RESISTENCIA:
				_vitoria("resistencia")


func _vitoria(conquista: String) -> void:
	if partida.terminou:
		return
	venceu = true
	for j in partida.jogadores:
		partida.estatisticas.marcar(j, conquista)
	partida.encerrar(0)


## Recorde desta variante (ondas vencidas ou segundos aguentados).
func valor_recorde() -> int:
	match variante:
		"infinito": return int(tempo_aguentado())
		"chefes": return chefes_mortos
	return vencidas


static func _relogio(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


func texto_hud() -> String:
	var vivos := _vivos()
	match variante:
		"infinito":
			if _inicio <= 0.0:
				return "Hordas Infinitas · preparem-se · a horda chega em %d s" % ceili(t_proxima)
			var txt := "Hordas Infinitas · %s · %d inimigos · %d abates · maré em %d s" % [_relogio(tempo_aguentado()), vivos, abates, ceili(_t_mare)]
			if not mutadores.is_empty():
				txt += " · " + nomes_mutadores()
			return txt
		"caos":
			return "Guerra com Hordas · próxima horda em %d s%s" % [ceili(t_proxima), (" · %d da horda em campo" % vivos) if vivos > 0 else ""]
		"chefes":
			if onda == 0:
				return "Caçada aos Chefes · 1º chefe em %d s" % ceili(t_proxima)
			return "Caçada aos Chefes · chefes %d/%d · %d inimigos · próximo em %d s" % [chefes_mortos, META_CHEFES, vivos, ceili(t_proxima)]
		"resistencia":
			if onda == 0:
				return "Resistência · preparem-se · 1ª onda em %d s" % ceili(t_proxima)
			return "Resistência · onda %d/%d · %d inimigos · próxima em %d s" % [onda, META_RESISTENCIA, vivos, ceili(t_proxima)]
	if onda == 0:
		return "Preparem-se · 1ª onda em %d s" % ceili(t_proxima)
	return "Onda %d · %d inimigos · próxima em %d s" % [onda, vivos, ceili(t_proxima)]
