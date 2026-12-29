class_name Unidade
extends Entidade
## Soldado, coletor ou máquina de cerco.
##
## Ordens: PARADO (defende o lugar), MOVER (ignora inimigos), ATACAR (alvo
## dado), ATACAR_MOVER (anda e briga com o que achar), COLETAR (coletores),
## ENTRAR (subir numa torre/muralha com vaga de guarnição).

enum Ordem { PARADO, MOVER, ATACAR, ATACAR_MOVER, COLETAR, ENTRAR, EMBARCAR, DERRUBAR }

const PENSAR := 0.25
const ALCANCE_PARAR := 0.45

var rig: RigVoxel
var disco: MeshInstance3D
var anel: MeshInstance3D
var saco: MeshInstance3D
var selecionado := false

var ordem := Ordem.PARADO
var alvo: Entidade = null
var alvo_ordem: Entidade = null
var destino := Vector3.ZERO
var casa := Vector3.ZERO
var caminho := PackedVector3Array()
var i_cam := 0
var _pos_alvo_caminho := Vector3.INF
var _t_repath := 0.0
var recarga := 0.0
var _t_pensar := 0.0
var _vel := Vector3.ZERO
var _t_preso := 0.0
var _ultima_pos := Vector3.ZERO
var guarnicao: Estrutura = null
var _golpe_t := -1.0
var _golpe_alvo: Entidade = null
var vida_util := 0.0

# Atributos (vêm de Dados.UNIDADES)
var velocidade := 3.0
var visao := 7.0
var dano := 0.0
var tipo_dano := "corte"
var recarga_base := 1.0
var alcance := 0.0
var area := 0.0
var min_alcance := 0.0
var projetil := ""
var voa := false
var _rota_car: Array = []   # caravana: [origem, destino] (Estrutura)
var _t_aviso_car := -100.0
var _t_sapa := 0.0         # sapador: tempo cavando sob o muro atual
var _alvo_sapa: Entidade = null
## Cavalaria: distância corrida desde o último golpe (investida dá dano dobrado).
var _corrida := 0.0
## Bônus temporários (habilidades): fúria = +dano, pressa = ataque mais rápido.
var furia := 0.0
var _t_furia := 0.0
var pressa := 0.0
var _t_pressa := 0.0
## Formação (0 livre, 1 linha, 2 cunha, 3 quadrado).
var formacao := 0
## Veteranos: abates e estrelas (heróis: nível = estrelas + 1).
var abates := 0
var estrelas := 0
var _estrelas_no: Node3D
var heroi := false
var recargas_hab: Array = [0.0, 0.0, 0.0]
## Avanço em linha reta (habilidade Investida): destino e quem já levou dano.
var _dash_ate := Vector3.INF
var _dash_info: Dictionary = {}
var _dash_atingidos: Array = []
const ALTURA_VOO := 2.4
## Barco: anda só na água e leva tropas (a bordo saem da simulação e somem).
var barco := false
var carga_barco: Array = []
var a_bordo: Unidade = null
var _desembarque := Vector3.INF
var _desembarque_atacar := true

# Coleta
var carga := 0
var mina: Mina = null
var _estado_coleta := 0  # 0 indo à mina, 1 coletando, 2 levando
var _t_coleta := 0.0
var agressor: Entidade = null          # fauna: quem bateu por último
var arvore_alvo := Vector2i(-1, -1)    # Ordem.DERRUBAR
var _arvore_origem := Vector2i(-1, -1)
var _deposito: Estrutura = null


func configurar(p: Partida, j: Jogador, t: String) -> void:
	partida = p
	jogador = j
	time = j.time
	tipo = t
	info = Dados.UNIDADES[t]
	hp_max = info["hp"]
	hp = hp_max
	armadura = info["armadura"]
	raio = info.get("raio", 0.4)
	velocidade = info["vel"]
	visao = info.get("visao", 7.0)
	dano = info.get("dano", 0)
	tipo_dano = info.get("tipo_dano", "corte")
	recarga_base = info.get("recarga", 1.0)
	alcance = info.get("alcance", 0.0)
	area = info.get("area", 0.0)
	min_alcance = info.get("min_alcance", 0.0)
	projetil = info.get("projetil", "")
	vida_util = info.get("vida_util", 0.0)
	voa = info.get("voa", false)
	heroi = info.get("heroi", false)
	# bônus de facção nos atributos
	match j.faccao:
		"forjados":
			hp_max *= 1.2
			hp = hp_max
			velocidade *= 0.9
		"feras":
			velocidade *= 1.15
		"specops":
			if alcance > 2.0:
				alcance *= 1.15
			if info.get("slot", "") == "coletor":
				velocidade *= 1.15
	# estrelas de elixir já compradas para este tipo
	var fe := j.fator_elixir(t)
	hp_max *= fe
	hp = hp_max
	dano *= fe
	barco = info.get("barco", false)
	var esc: float = info.get("escala", 1.0)
	altura_alvo = 0.75 * esc + (ALTURA_VOO if voa else 0.0)
	_t_pensar = p.rng.randf() * PENSAR

	rig = ModelosRTS.rig_unidade(info["modelo"], j.cor)
	rig.scale = Vector3.ONE * esc
	if voa:
		rig.position.y = ALTURA_VOO
	if barco:
		position.y = p.mapa.nivel_agua(Mapa.celula_de(position))
	add_child(rig)
	if OS.get_cmdline_user_args().has("--sem_rig"):
		rig.process_mode = Node.PROCESS_MODE_DISABLED
	disco = Efeitos.criar_anel(raio * 2.6, j.cor, 0.55, 1)
	add_child(disco)
	anel = Efeitos.criar_anel(raio * 3.0, Color(1, 1, 1), 0.9, Partida.camada_privada(j.idx))
	anel.visible = false
	add_child(anel)
	criar_barra(maxf(0.7, raio * 2.2), 1.55 * esc + 0.25 + (ALTURA_VOO if voa else 0.0))
	if heroi:
		var coroa := Efeitos.criar_anel(raio * 3.6, Color("#ffd870"), 0.7, 1)
		add_child(coroa)
	if info["slot"] == "coletor" or info.get("caravana", false):
		saco = MeshInstance3D.new()
		saco.mesh = ModelosRTS.malha("saco_ouro")
		saco.position = Vector3(0, 0.55, 0.7)
		saco.visible = false
		add_child(saco)


func eh_coletor() -> bool:
	return info.get("slot", "") == "coletor"


func pode_atacar() -> bool:
	return dano > 0 and alcance > 0.0


func pode_guarnecer() -> bool:
	return alcance >= 3.0 and info.get("slot", "") != "cerco"


# --- Ordens -----------------------------------------------------------------------

func mandar_mover(p: Vector3) -> void:
	_sair_guarnicao()
	ordem = Ordem.MOVER
	destino = p
	alvo = null
	alvo_ordem = null
	_caminhar(p)


func mandar_atacar_mover(p: Vector3) -> void:
	_sair_guarnicao()
	ordem = Ordem.ATACAR_MOVER if pode_atacar() else Ordem.MOVER
	destino = p
	alvo = null
	alvo_ordem = null
	_caminhar(p)


func mandar_atacar(e: Entidade) -> void:
	if not pode_atacar():
		mandar_mover(e.global_position)
		return
	_sair_guarnicao()
	ordem = Ordem.ATACAR
	alvo_ordem = e
	alvo = e
	_caminhar(e.global_position)


func mandar_coletar(m: Mina) -> void:
	if not eh_coletor():
		mandar_mover(m.global_position)
		return
	ordem = Ordem.COLETAR
	mina = m
	_estado_coleta = 2 if carga > 0 else 0
	_caminhar(m.global_position)


## Derrubar a árvore da célula `c` (e as vizinhas, uma depois da outra).
func mandar_derrubar(c: Vector2i) -> void:
	if voa or barco or info.get("caravana", false):
		mandar_mover(Mapa.centro_celula(c))
		return
	ordem = Ordem.DERRUBAR
	arvore_alvo = c
	_arvore_origem = c
	alvo = null
	_caminhar(Mapa.centro_celula(c))


func _perto_da_arvore() -> bool:
	var ct := Mapa.centro_celula(arvore_alvo)
	return Vector2(global_position.x - ct.x, global_position.z - ct.z).length() <= raio + 1.05


## Próxima árvore perto de onde o jogador mandou derrubar (até 3 células).
func _proxima_arvore() -> Vector2i:
	var melhor := Vector2i(-1, -1)
	var melhor_d := INF
	for x in range(_arvore_origem.x - 3, _arvore_origem.x + 4):
		for z in range(_arvore_origem.y - 3, _arvore_origem.y + 4):
			var c := Vector2i(x, z)
			if partida.mapa.tipo_terreno(c) != Mapa.Terreno.ARVORE or not partida.mapa.dentro(c):
				continue
			var d := Vector2(c.x + 0.5 - global_position.x, c.y + 0.5 - global_position.z).length()
			if d < melhor_d:
				melhor_d = d
				melhor = c
	return melhor


func _derrubar() -> void:
	if recarga > 0.0 or not _perto_da_arvore():
		return
	recarga = maxf(0.7, recarga_base) / (1.0 + pressa)
	var ct := Mapa.centro_celula(arvore_alvo)
	_girar_para(ct - global_position, 0.3)
	rig.tocar(RigVoxel.Estado.ATACAR)
	var golpe := maxf(8.0, dano * mult_dano()) * (2.0 if tipo_dano == "cerco" else 1.0)
	partida.golpear_arvore(arvore_alvo, golpe)


func mandar_entrar(e: Estrutura) -> void:
	if not pode_guarnecer():
		mandar_mover(e.global_position)
		return
	_sair_guarnicao()
	ordem = Ordem.ENTRAR
	alvo_ordem = e
	_caminhar(e.global_position)


func parar() -> void:
	ordem = Ordem.PARADO
	alvo = null
	alvo_ordem = null
	caminho = PackedVector3Array()
	casa = global_position


# --- Barcos -----------------------------------------------------------------------

func pode_embarcar() -> bool:
	return not barco and not info.get("caravana", false) and a_bordo == null and guarnicao == null


func mandar_embarcar(b: Unidade) -> void:
	if not pode_embarcar() or b == null or not b.barco:
		return
	_sair_guarnicao()
	ordem = Ordem.EMBARCAR
	alvo_ordem = b
	alvo = null
	_caminhar(b.global_position)


func capacidade_barco() -> int:
	return int(info.get("capacidade", 8))


func vaga_barco() -> bool:
	return barco and vivo and carga_barco.size() < capacidade_barco()


## A tropa entra: some do mapa e da simulação até desembarcar.
func embarcar(u: Unidade) -> bool:
	if not vaga_barco() or u.a_bordo != null or u in carga_barco:
		return false
	carga_barco.append(u)
	u.a_bordo = self
	u.ordem = Ordem.PARADO
	u.alvo = null
	u.alvo_ordem = null
	u.caminho = PackedVector3Array()
	u.global_position = global_position
	u.visible = false
	if u.selecionado:
		u.definir_selecao(false)
	partida.unidades.erase(u)
	partida.tocar_som("porta", global_position, -10.0)
	return true


## Vai até a margem mais perto de `p` e desembarca lá (atacando ou não ao redor).
func mandar_desembarcar(p: Vector3, atacar := true) -> void:
	var c := partida.mapa.margem_para_barco(Mapa.celula_de(p), 10)
	if c.x < 0:
		c = Mapa.celula_de(global_position)
	mandar_mover(Mapa.centro_celula(c))
	_desembarque = p
	_desembarque_atacar = atacar


## Põe todo mundo em terra firme ao lado. "" se deu certo; senão, o motivo.
func desembarcar(destino := Vector3.INF, atacar := true) -> String:
	if carga_barco.is_empty():
		return "O barco está vazio"
	var mapa := partida.mapa
	var cb := Mapa.celula_de(global_position)
	var terra := mapa.livre_mais_proxima(cb, time, 3)
	if mapa.bloqueado(terra, time):
		return "Chegue mais perto da margem"
	var i := 0
	for u: Unidade in carga_barco.duplicate():
		_soltar(u, terra, i)
		i += 1
		if destino != Vector3.INF:
			if atacar:
				u.mandar_atacar_mover(destino)
			else:
				u.mandar_mover(destino)
		else:
			u.parar()
	carga_barco.clear()
	if jogador:
		partida.estatisticas.desembarque(jogador)
	partida.tocar_som("porta", global_position, -6.0)
	return ""


func _soltar(u: Unidade, terra: Vector2i, i: int) -> void:
	u.a_bordo = null
	var ang := TAU * float(i) / 8.0
	var p := Mapa.centro_celula(terra) + Vector3(cos(ang), 0, sin(ang)) * 0.3
	u.global_position = Vector3(p.x, Mapa.altura_em(p), p.z)
	u.visible = u._mascara_visual != 0
	u.casa = u.global_position
	if not u in partida.unidades:
		partida.unidades.append(u)
	if partida.nevoa:
		partida.nevoa.aplicar(u)


## O barco afundou: quem estava a bordo nada até a margem (ferido) ou se afoga.
func _naufragar() -> void:
	var mapa := partida.mapa
	var terra := mapa.livre_mais_proxima(Mapa.celula_de(global_position), time, 4)
	var i := 0
	for u: Unidade in carga_barco.duplicate():
		if mapa.bloqueado(terra, time):
			u.a_bordo = null
			partida.unidades.append(u)
			u.morrer(null)
		else:
			_soltar(u, terra, i)
			u.parar()
			u.receber_dano(u.hp_max * 0.5, "magico", null)
		i += 1
	carga_barco.clear()


func _pensar_barco() -> void:
	for u: Unidade in carga_barco:
		u.global_position = global_position
	if _desembarque != Vector3.INF and (_chegou() or ordem == Ordem.PARADO):
		var d := _desembarque
		_desembarque = Vector3.INF
		var erro := desembarcar(d, _desembarque_atacar)
		if erro != "" and jogador and jogador.humano and not carga_barco.is_empty():
			jogador.avisar(erro, Color("#ffcf6a"), global_position)


func _caminhar(p: Vector3) -> void:
	if voa:
		caminho = PackedVector3Array([Vector3(p.x, 0, p.z)])
	elif barco:
		caminho = partida.nav.caminho_agua(global_position, p)
	else:
		caminho = partida.nav.caminho(time, global_position, p)
	i_cam = 0
	_pos_alvo_caminho = p
	_t_repath = 1.5
	_t_preso = 0.0


# --- Guarnição -----------------------------------------------------------------------

func entrar_em(e: Estrutura, pos: Vector3) -> void:
	guarnicao = e
	ordem = Ordem.PARADO
	caminho = PackedVector3Array()
	alvo = null
	global_position = pos
	disco.visible = false


func _sair_guarnicao() -> void:
	if guarnicao == null:
		return
	var e := guarnicao
	guarnicao = null
	e.remover_guarnicao(self)
	var c := partida.mapa.livre_mais_proxima(Mapa.celula_de(global_position), time)
	global_position = Mapa.centro_celula(c)
	disco.visible = true


## Chamado pela estrutura quando ela cai: a unidade pula para o chão ferida.
func expulsar() -> void:
	if guarnicao == null:
		return
	guarnicao = null
	var c := partida.mapa.livre_mais_proxima(Mapa.celula_de(global_position), time)
	global_position = Mapa.centro_celula(c)
	disco.visible = true
	receber_dano(hp_max * 0.35, "cerco")


# --- Ciclo ---------------------------------------------------------------------------

static var prof := 0.0
static var _acum := 0.0


func _ao_mudar_visibilidade(sim: bool) -> void:
	if rig and not OS.get_cmdline_user_args().has("--sem_rig"):
		rig.process_mode = Node.PROCESS_MODE_INHERIT if sim else Node.PROCESS_MODE_DISABLED


func passo(delta: float) -> void:
	var __t := Time.get_ticks_usec()
	_processo_u(delta)
	_acum += float(Time.get_ticks_usec() - __t)


func _processo_u(delta: float) -> void:
	if Partida.desligar.has("unidade"):
		return
	if not vivo or partida == null or partida.pausado:
		return
	atualizar_efeitos(delta)
	_atualizar_bonus(delta)
	recarga -= delta
	if _dash_ate != Vector3.INF:
		_processar_dash(delta)
		return
	if vida_util > 0.0:
		vida_util -= delta
		if vida_util <= 0.0:
			morrer(null)
			return
	if _golpe_t >= 0.0:
		_golpe_t -= delta
		if _golpe_t < 0.0:
			_resolver_golpe()
	_t_pensar -= delta
	if _t_pensar <= 0.0:
		_t_pensar = PENSAR
		_pensar()
	if guarnicao != null:
		_mirar_alvo(delta)
		_tentar_atacar()
		return
	_mover(delta)
	if ordem == Ordem.DERRUBAR:
		_derrubar()
	_tentar_atacar()


func _pensar() -> void:
	_t_repath -= PENSAR
	if barco:
		_pensar_barco()
		if ordem == Ordem.MOVER and _chegou():
			parar()
		return
	if not voa:
		_armadilha()
	if info.get("revela", false):
		_revelar_armadilhas()
	if formacao == 3:
		aplicar_protecao(0.25, PENSAR * 2.0)
	if guarnicao != null:
		if not _alvo_valido(alvo) or _dist_alvo(alvo) > _alcance_efetivo():
			alvo = _procurar_inimigo(_alcance_efetivo())
		return
	match ordem:
		Ordem.PARADO:
			if info.get("caravana", false):
				_pensar_caravana()
			elif info.has("fauna"):
				pass  # quem manda nos bichos é a Fauna
			elif pode_atacar():
				if _alvo_valido(alvo) and global_position.distance_to(casa) > visao * 1.6:
					alvo = null
					_caminhar(casa)
				elif not _alvo_valido(alvo):
					alvo = _procurar_inimigo(visao)
					if alvo == null and caminho.is_empty() and global_position.distance_to(casa) > 1.5:
						_caminhar(casa)
		Ordem.MOVER:
			if _chegou():
				parar()
		Ordem.ATACAR:
			if not _alvo_valido(alvo_ordem):
				parar()
			else:
				alvo = alvo_ordem
		Ordem.ATACAR_MOVER:
			if not _alvo_valido(alvo):
				alvo = _procurar_inimigo(visao)
				if alvo == null:
					if _t_repath <= 0.0 or caminho.is_empty():
						_caminhar(destino)
					if _chegou():
						parar()
		Ordem.COLETAR:
			_pensar_coleta()
		Ordem.DERRUBAR:
			if partida.mapa.tipo_terreno(arvore_alvo) != Mapa.Terreno.ARVORE:
				var prox := _proxima_arvore()
				if prox.x < 0:
					parar()
				else:
					arvore_alvo = prox
					_caminhar(Mapa.centro_celula(prox))
			elif _perto_da_arvore():
				caminho = PackedVector3Array()
			elif caminho.is_empty() or _t_repath <= 0.0:
				_caminhar(Mapa.centro_celula(arvore_alvo))
		Ordem.EMBARCAR:
			var b: Unidade = alvo_ordem as Unidade if is_instance_valid(alvo_ordem) else null
			if b == null or not b.vaga_barco():
				parar()
			elif global_position.distance_to(b.global_position) < raio + b.raio + 1.4:
				if not b.embarcar(self):
					parar()
				return
			elif caminho.is_empty() or _t_repath <= 0.0:
				_caminhar(b.global_position)
		Ordem.ENTRAR:
			var e: Estrutura = alvo_ordem as Estrutura if is_instance_valid(alvo_ordem) else null
			if e == null or not e.vivo or not e.vaga_guarnicao():
				parar()
			elif e.distancia_borda(global_position) < 0.9:
				e.guarnecer(self)
			elif caminho.is_empty():
				_caminhar(e.global_position)

	if _alvo_valido(alvo) and pode_atacar():
		var d := _dist_alvo(alvo)
		if d <= _alcance_efetivo():
			caminho = PackedVector3Array()
		elif _t_repath <= 0.0 or caminho.is_empty() or alvo.global_position.distance_to(_pos_alvo_caminho) > 1.5:
			_caminhar(alvo.global_position)
	_checar_bloqueio()


func _chegou() -> bool:
	return caminho.is_empty() or (i_cam >= caminho.size())


func _alvo_valido(o: Variant) -> bool:
	# sem tipo no argumento: o alvo pode já ter sido liberado da memória
	if o == null or not is_instance_valid(o):
		return false
	var e := o as Entidade
	return e != null and e.vivo and e.inimigo_de(time) \
		and not (e is Unidade and ((e as Unidade).guarnicao != null or not alcanca((e as Unidade))))


## Corpo a corpo não alcança quem voa.
func alcanca(u: Unidade) -> bool:
	return not u.voa or alcance >= 2.5 or voa


func _dist_alvo(e: Entidade) -> float:
	return e.distancia_borda(global_position) - raio


func _alcance_efetivo() -> float:
	var a := alcance
	if guarnicao != null:
		a += Dados.BONUS_ALCANCE_GUARNICAO + float(guarnicao.info.get("bonus_guarnicao", 0.0))
	return a


## Inimigo mais interessante dentro do raio.
func _procurar_inimigo(r: float) -> Entidade:
	var cerco := tipo_dano == "cerco"
	var prefere_est: bool = info.get("prefere_estruturas", false)
	var melhor: Entidade = null
	var melhor_nota := INF
	for e: Entidade in partida.inimigos_em(global_position, r + 2.0, time):
		if e is Unidade and ((e as Unidade).guarnicao != null or not alcanca(e as Unidade)):
			continue
		# bicho só vira alvo sozinho se estiver atacando (lobo/javali bravo)
		if e.info.has("fauna") and not ((e as Unidade).alvo != null and is_instance_valid((e as Unidade).alvo)):
			continue
		var d := e.distancia_borda(global_position)
		if d > r:
			continue
		if d < min_alcance and guarnicao == null:
			continue
		var nota := d
		if e.eh_estrutura:
			var barreira: bool = e.info.get("categoria", "") == "barreira"
			nota += 8.0 if barreira else 4.0
			if cerco or prefere_est:
				nota -= 10.0
			if barreira and info.get("sapa", false):
				nota -= 14.0
		elif prefere_est:
			nota += 6.0
		if nota < melhor_nota:
			melhor_nota = nota
			melhor = e
	return melhor


## Caminho passando por um muro/prédio inimigo: ataca o que está na frente.
func _checar_bloqueio() -> void:
	if voa or caminho.is_empty() or i_cam >= caminho.size():
		return
	var prox := Mapa.celula_de(caminho[i_cam])
	var e = partida.mapa.ocupante.get(prox)
	if e == null:
		return
	var ent := e as Entidade
	if ent.passavel_para(time):
		return
	if ent.inimigo_de(time) and global_position.distance_to(Mapa.centro_celula(prox)) < 2.2:
		if pode_atacar() and not _alvo_valido(alvo):
			alvo = ent
	elif ent.time == time or ent.time < 0:
		if _t_repath <= 0.0:
			_caminhar(_pos_alvo_caminho)


func _armadilha() -> void:
	var e = partida.mapa.ocupante.get(Mapa.celula_de(global_position))
	if e != null and (e as Entidade).info.get("armadilha", false) and (e as Entidade).inimigo_de(time):
		var est := e as Entidade
		aplicar_lento(est.info.get("lento", 0.5), 0.6)
		receber_dano(est.info.get("dano_armadilha", 6.0) * PENSAR, "corte", est)


# --- Movimento -------------------------------------------------------------------------

func _mover(delta: float) -> void:
	var desejo := Vector3.ZERO
	var vel_max := velocidade * (1.0 - lento) * (jogador.mult_vel if jogador else 1.0) * mult_vel() * (partida.ambiente.mult_vel() if partida.ambiente else 1.0)
	if not caminho.is_empty() and i_cam < caminho.size():
		var p := caminho[i_cam]
		var dir := Vector3(p.x - global_position.x, 0, p.z - global_position.z)
		var ultimo := i_cam == caminho.size() - 1
		if dir.length() < (ALCANCE_PARAR if ultimo else 0.6):
			i_cam += 1
		else:
			desejo = dir.normalized() * vel_max
	var sep := partida.separacao(self) if not barco else Vector3.ZERO
	var v := desejo + sep * (1.0 if desejo != Vector3.ZERO else 0.6)
	if v.length() > vel_max * 1.2:
		v = v.normalized() * vel_max * 1.2
	_vel = _vel.lerp(v, minf(1.0, delta * 10.0))
	var nova := global_position + _vel * delta
	var mapa := partida.mapa
	_corrida = minf(10.0, _corrida + (nova - global_position).length()) if desejo != Vector3.ZERO else maxf(0.0, _corrida - delta * 4.0)
	if barco:
		_mover_barco(nova, delta)
		return
	if voa:
		# voa por cima de tudo: só não sai do mapa
		nova.x = clampf(nova.x, 0.5, mapa.largura - 0.5)
		nova.z = clampf(nova.z, 0.5, mapa.altura - 0.5)
		nova.y = Mapa.altura_em(nova)
		global_position = nova
		_ultima_pos = global_position
		var anda_v := _vel.length() > 0.4
		rig.andando = anda_v
		if _alvo_valido(alvo) and not anda_v:
			_mirar_alvo(delta)
		elif anda_v:
			_girar_para(_vel, delta)
		return
	if mapa.bloqueado(Mapa.celula_de(nova), time):
		var so_x := Vector3(nova.x, 0, global_position.z)
		var so_z := Vector3(global_position.x, 0, nova.z)
		if not mapa.bloqueado(Mapa.celula_de(so_x), time):
			nova = so_x
		elif not mapa.bloqueado(Mapa.celula_de(so_z), time):
			nova = so_z
		else:
			nova = global_position
			_vel = Vector3.ZERO
	# saiu de célula bloqueada (prédio novo em cima): empurra para fora
	if mapa.bloqueado(Mapa.celula_de(global_position), time):
		var c := mapa.livre_mais_proxima(Mapa.celula_de(global_position), time)
		nova = global_position.move_toward(Mapa.centro_celula(c), delta * 3.0)
	nova.y = Mapa.altura_em(nova)
	global_position = nova

	# preso (multidão/esquina): refaz o caminho
	if desejo != Vector3.ZERO:
		if global_position.distance_to(_ultima_pos) < 0.02:
			_t_preso += delta
			if _t_preso > 1.2:
				_t_preso = 0.0
				if ordem == Ordem.MOVER and caminho.size() - i_cam <= 2:
					parar()
				else:
					_caminhar(_pos_alvo_caminho)
		else:
			_t_preso = 0.0
	_ultima_pos = global_position

	var anda := _vel.length() > 0.4
	rig.andando = anda
	rig.cadencia = clampf(_vel.length() / 2.6, 0.6, 1.6)
	if _alvo_valido(alvo) and not anda:
		_mirar_alvo(delta)
	elif anda:
		_girar_para(_vel, delta)


## Barco: só entra em célula navegável (desliza pela margem); sem empurrões.
func _mover_barco(nova: Vector3, delta: float) -> void:
	var mapa := partida.mapa
	if not mapa.navegavel(Mapa.celula_de(nova)):
		var so_x := Vector3(nova.x, 0, global_position.z)
		var so_z := Vector3(global_position.x, 0, nova.z)
		if mapa.navegavel(Mapa.celula_de(so_x)):
			nova = so_x
		elif mapa.navegavel(Mapa.celula_de(so_z)):
			nova = so_z
		else:
			nova = global_position
			_vel = Vector3.ZERO
	nova.y = mapa.nivel_agua(Mapa.celula_de(nova))
	global_position = nova
	var anda := _vel.length() > 0.3
	rig.andando = anda
	if anda:
		_girar_para(_vel, delta * 0.5)
	if not caminho.is_empty() and i_cam < caminho.size() and global_position.distance_to(_ultima_pos) < 0.005:
		_t_preso += delta
		if _t_preso > 2.0:
			_t_preso = 0.0
			parar()
	else:
		_t_preso = 0.0
	_ultima_pos = global_position


func _mirar_alvo(delta: float) -> void:
	if _alvo_valido(alvo):
		_girar_para(alvo.global_position - global_position, delta)


func _girar_para(dir: Vector3, delta: float) -> void:
	if Vector2(dir.x, dir.z).length() < 0.01:
		return
	var yaw := atan2(dir.x, dir.z)
	rig.rotation.y = lerp_angle(rig.rotation.y, yaw, minf(1.0, delta * 10.0))


# --- Ataque -----------------------------------------------------------------------------

func _tentar_atacar() -> void:
	if recarga > 0.0 or not pode_atacar():
		if info.has("cura") and recarga <= 0.0:
			_tentar_curar()
		return
	if info.has("cura") and _tentar_curar():
		return
	if not _alvo_valido(alvo):
		return
	var d := _dist_alvo(alvo)
	if d > _alcance_efetivo() or (d < min_alcance and guarnicao == null):
		return
	if info.get("sapa", false) and alvo.eh_estrutura:
		_cavar_sapa()
		return
	recarga = recarga_base / (1.0 + pressa)
	if info.get("kamikaze", false):
		partida.causar_dano(self, alvo, dano, tipo_dano, area, global_position)
		Efeitos.explosao(partida, global_position + Vector3(0, 0.4, 0), area, Color("#ffb02e"))
		partida.tocar_som("explosao_bolsa", global_position, 2.0)
		rig.super_morte = true
		morrer(null)
		return
	if projetil != "":
		var anim := RigVoxel.Estado.MAGIA if projetil in ["orbe", "gelo", "fogo", "meteoro", "feixe_dreno"] else RigVoxel.Estado.ATACAR
		if projetil in ["flecha", "pedrinha", "tiro"]:
			anim = RigVoxel.Estado.DISPARO
		if rig.locomocao == RigVoxel.Locomocao.BIPEDE or anim != RigVoxel.Estado.MAGIA:
			rig.tocar(anim)
		Projetil.disparar(partida, self, alvo, projetil, dano * mult_dano(), tipo_dano, area, info)
	else:
		rig.tocar(_anim_golpe())
		_golpe_t = 0.32 / maxf(0.3, rig.velocidade)
		_golpe_alvo = alvo


## Golpes variados (só visual): lanceiros estocam, os pesados descem com
## força, os outros alternam talho e estocada.
var _n_golpe := 0


func _anim_golpe() -> RigVoxel.Estado:
	if rig.locomocao != RigVoxel.Locomocao.BIPEDE:
		return RigVoxel.Estado.ATACAR
	_n_golpe += 1
	var nome_t := tipo
	if "lanc" in nome_t or "pique" in nome_t or "presa" in nome_t:
		return RigVoxel.Estado.ESTOCADA if _n_golpe % 3 != 0 else RigVoxel.Estado.ATACAR
	if dano >= 20 and _n_golpe % 2 == 0:
		return RigVoxel.Estado.FORTE
	return RigVoxel.Estado.ESTOCADA if _n_golpe % 3 == 2 else RigVoxel.Estado.ATACAR


## Sapador encostado num muro: cava por baixo; ao terminar, o trecho desaba.
func _cavar_sapa() -> void:
	if alvo != _alvo_sapa:
		_alvo_sapa = alvo
		_t_sapa = 0.0
	recarga = 0.8
	_t_sapa += 0.8
	rig.tocar(RigVoxel.Estado.ATACAR)
	Efeitos.poeira(partida, global_position + (alvo.global_position - global_position) * 0.5, 0.6)
	if _t_sapa < float(info.get("tempo_sapa", 6.0)):
		return
	_t_sapa = 0.0
	var centro_sapa := alvo.global_position
	for e: Entidade in partida.inimigos_em(centro_sapa, 1.9, time):
		if not e.eh_estrutura:
			continue
		if e.info.get("categoria", "") == "barreira":
			e.receber_dano(e.hp_max * 3.0, "cerco", self)
		else:
			e.receber_dano(260.0, "cerco", self)
	Efeitos.poeira(partida, centro_sapa, 2.5)
	partida.tocar_som("morte_desmoronar", centro_sapa, 0.0)
	_alvo_sapa = null


func _resolver_golpe() -> void:
	if not vivo or not _alvo_valido(_golpe_alvo):
		return
	if _dist_alvo(_golpe_alvo) > alcance + 0.7:
		return
	var d := dano * mult_dano()
	if info.get("investida", false) and _corrida >= 4.0:
		d *= 2.0
		Efeitos.poeira(partida, _golpe_alvo.global_position, 0.8)
	_corrida = 0.0
	partida.causar_dano(self, _golpe_alvo, d, tipo_dano, area, _golpe_alvo.global_position, info)
	var som := "golpe_pesado" if dano >= 20 else "golpe"
	if info.has("fauna") or (rig.locomocao == RigVoxel.Locomocao.QUADRUPEDE and tipo_dano != "cerco"):
		som = "javali" if tipo == "javali" else "lobo_rosna"
	elif tipo_dano == "corte" and not _golpe_alvo.eh_estrutura:
		som = "espada"
	partida.tocar_som(som, global_position, -7.0)


## Clérigo/Oráculo: cura até 3 aliados feridos por perto. true se curou.
func _tentar_curar() -> bool:
	var r: float = info.get("raio_cura", 4.0)
	var feridos: Array = []
	for u: Unidade in partida.aliados_em(global_position, r, time):
		if u.vivo and u.hp < u.hp_max - 1.0 and u != self or (u == self and hp < hp_max * 0.7):
			feridos.append(u)
	if feridos.is_empty():
		return false
	feridos.sort_custom(func(a: Unidade, b: Unidade) -> bool: return a.hp / a.hp_max < b.hp / b.hp_max)
	for i in mini(3, feridos.size()):
		var u: Unidade = feridos[i]
		u.curar(info["cura"])
		Efeitos.brilho_cura(partida, u.global_position, Color("#9aff8a"))
	rig.tocar(RigVoxel.Estado.MAGIA)
	recarga = recarga_base * 1.2
	partida.tocar_som("cura", global_position, -10.0)
	return true


# --- Caravana ------------------------------------------------------------------------------

## Visão com o bônus das relíquias.
# --- Bônus, formações, veteranos e heróis ----------------------------------------------

func mult_dano() -> float:
	return (1.0 + furia) * (1.15 if formacao == 1 else 1.0)


func mult_vel() -> float:
	match formacao:
		2: return 1.15
		3: return 0.9
	return 1.0


func aplicar_bonus(qual: String, valor: float, duracao: float) -> void:
	match qual:
		"furia":
			furia = maxf(furia, valor)
			_t_furia = maxf(_t_furia, duracao)
		"pressa":
			pressa = maxf(pressa, valor)
			_t_pressa = maxf(_t_pressa, duracao)
		"protecao":
			aplicar_protecao(valor, duracao)


func _atualizar_bonus(delta: float) -> void:
	if _t_furia > 0.0:
		_t_furia -= delta
		if _t_furia <= 0.0:
			furia = 0.0
	if _t_pressa > 0.0:
		_t_pressa -= delta
		if _t_pressa <= 0.0:
			pressa = 0.0
	for i in recargas_hab.size():
		recargas_hab[i] = maxf(0.0, recargas_hab[i] - delta)
	# Afogados e heróis se curam fora de combate
	if (heroi or (jogador and jogador.faccao == "afogados")) and hp < hp_max and partida.tempo - t_ultimo_dano > 5.0:
		curar(hp_max * 0.015 * delta)


## Batedores descobrem armadilhas escondidas do inimigo por perto.
func _revelar_armadilhas() -> void:
	for e: Estrutura in partida.estruturas:
		if e.escondida() and e.inimigo_de(time) and e.global_position.distance_to(global_position) < 4.5:
			e.revelar()
			if jogador.humano:
				jogador.avisar("Armadilha descoberta!", Color("#ffd870"))


func max_estrelas() -> int:
	return Dados.ESTRELAS.size() if heroi else 3


func nivel() -> int:
	return estrelas + 1


func ganhar_abate() -> void:
	abates += 1
	while estrelas < max_estrelas() and abates >= int(Dados.ESTRELAS[estrelas]):
		estrelas += 1
		var ganho := 1.12 if heroi else 1.1
		var antes := hp_max
		hp_max *= ganho
		hp += hp_max - antes
		dano *= ganho
		Efeitos.brilho_cura(partida, global_position, Color("#ffd870"))
		if jogador.humano:
			Efeitos.texto(partida, global_position, ("Nível %d!" % nivel()) if heroi else "★ Veterano", Color("#ffe6a0"), 48)
		_mostrar_estrelas()
		if heroi and jogador.humano:
			jogador.avisar("%s chegou ao nível %d!" % [info["nome"], nivel()], Color("#ffd870"))


## O tipo subiu uma estrela de elixir: reforça quem já existe.
func aplicar_elixir(antes: float, depois: float) -> void:
	var k := depois / antes
	hp_max *= k
	hp *= k
	dano *= k
	Efeitos.brilho_cura(partida, global_position, Color("#ff5ad8"))
	_mostrar_estrelas()


func _mostrar_estrelas() -> void:
	if _estrelas_no:
		_estrelas_no.queue_free()
	_estrelas_no = Node3D.new()
	var esc: float = info.get("escala", 1.0)
	_estrelas_no.position = Vector3(0, 1.55 * esc + 0.55 + (ALTURA_VOO if voa else 0.0), 0)
	add_child(_estrelas_no)
	var m := ModelosRTS.malha("estrela")
	for i in estrelas:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3((i - (estrelas - 1) * 0.5) * 0.28, 0, 0)
		_estrelas_no.add_child(mi)
	# estrelas de elixir (rosa), numa fileira logo abaixo
	var ne := jogador.nivel_elixir(tipo) if jogador else 0
	var me := ModelosRTS.malha("estrela_elixir")
	for i in ne:
		var mi := MeshInstance3D.new()
		mi.mesh = me
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3((i - (ne - 1) * 0.5) * 0.24, -0.26 if estrelas > 0 else 0.0, 0)
		mi.scale = Vector3.ONE * 0.85
		_estrelas_no.add_child(mi)
	if _mascara_visual != 1:
		_mascara_visual = -1  # força reaplicar a máscara da névoa nos nós novos
		if partida.nevoa:
			partida.nevoa.aplicar(self)


## Força das habilidades cresce com o nível do herói.
func poder_hab() -> float:
	return 1.0 + 0.15 * estrelas


func comecar_dash(ate: Vector3, ef: Dictionary) -> void:
	_dash_ate = ate
	_dash_info = ef
	_dash_atingidos.clear()
	caminho = PackedVector3Array()
	rig.tocar(RigVoxel.Estado.ATACAR)


func _processar_dash(delta: float) -> void:
	var alvo_xz := Vector3(_dash_ate.x, global_position.y, _dash_ate.z)
	var nova := global_position.move_toward(alvo_xz, 16.0 * delta)
	if partida.mapa.bloqueado(Mapa.celula_de(nova), time) or nova.distance_to(alvo_xz) < 0.05:
		_dash_ate = Vector3.INF
		_t_preso = 0.0
		return
	nova.y = Mapa.altura_em(nova)
	_girar_para(nova - global_position, 1.0)
	global_position = nova
	for e: Entidade in partida.inimigos_em(global_position, 1.3, time):
		if e in _dash_atingidos or e.eh_estrutura:
			continue
		_dash_atingidos.append(e)
		partida.causar_dano(self, e, float(_dash_info.get("dano", 40.0)) * poder_hab(), _dash_info.get("tipo_dano", "corte"), 0.0, e.global_position)
		e.aplicar_lento(_dash_info.get("lento", 0.9), _dash_info.get("duracao", 1.0))


func visao_efetiva() -> float:
	return visao * (jogador.mult_visao if jogador else 1.0) * (partida.ambiente.mult_visao() if partida.ambiente else 1.0)


## Vai e volta entre os dois pontos de entrega mais distantes do dono; cada
## viagem rende mais quanto maior a distância.
func _pensar_caravana() -> void:
	var valida := func(e) -> bool: return e != null and is_instance_valid(e) and e.vivo and e.construida
	if _rota_car.size() != 2 or not valida.call(_rota_car[0]) or not valida.call(_rota_car[1]):
		var pontos: Array = jogador.estruturas.filter(func(e: Estrutura) -> bool: return e.vivo and e.construida and e.info.get("deposito", false))
		if pontos.size() < 2:
			if partida.tempo - _t_aviso_car > 20.0:
				_t_aviso_car = partida.tempo
				jogador.avisar("A caravana precisa de dois depósitos (a Fortaleza conta).", Color("#ffcf6a"))
			return
		var melhor := 0.0
		for a: Estrutura in pontos:
			for b: Estrutura in pontos:
				var d := a.global_position.distance_to(b.global_position)
				if d > melhor:
					melhor = d
					_rota_car = [a, b]
		carga = 0
	var destino_car: Estrutura = _rota_car[1]
	if destino_car.distancia_borda(global_position) < 1.0:
		if carga > 0:
			jogador.receber_ouro(int(carga * (1.25 if jogador.tem_predio("mercado") else 1.0)))
			partida.tocar_som("moeda", global_position, -10.0)
		var origem: Estrutura = _rota_car[0]
		_rota_car = [destino_car, origem]
		carga = int(25.0 + origem.global_position.distance_to(destino_car.global_position) * 1.6)
		saco.visible = true
		_caminhar(origem.global_position)
	elif caminho.is_empty() or _t_repath <= 0.0:
		if carga == 0:
			var origem: Estrutura = _rota_car[0]
			carga = int(25.0 + origem.global_position.distance_to(destino_car.global_position) * 1.6)
			saco.visible = true
		_caminhar(destino_car.global_position)


# --- Coleta ---------------------------------------------------------------------------------

func _pensar_coleta() -> void:
	match _estado_coleta:
		0:
			if mina == null or not is_instance_valid(mina) or mina.ouro <= 0:
				mina = partida.mina_mais_proxima(global_position, 22.0)
				if mina == null:
					parar()
					return
				_caminhar(mina.global_position)
			if mina.distancia_borda(global_position) < 0.8:
				_estado_coleta = 1
				_t_coleta = info.get("tempo_coleta", 2.0)
				caminho = PackedVector3Array()
				rig.tocar(RigVoxel.Estado.ATACAR)
			elif caminho.is_empty() or _t_repath <= 0.0:
				_caminhar(mina.global_position)
		1:
			_t_coleta -= PENSAR
			if _t_coleta <= 0.0:
				carga = mina.extrair(int(info.get("carga", 10) * (1.25 if jogador.faccao == "forjados" else 1.0))) if is_instance_valid(mina) else 0
				saco.visible = carga > 0
				_estado_coleta = 2 if carga > 0 else 0
				_deposito = null
		2:
			if _deposito == null or not is_instance_valid(_deposito) or not _deposito.vivo:
				_deposito = partida.deposito_mais_proximo(jogador, global_position)
				if _deposito == null:
					return
				_caminhar(_deposito.global_position)
			if _deposito.distancia_borda(global_position) < 0.9:
				var ganho := roundi(carga * (partida.ambiente.mult_coleta() if partida.ambiente else 1.0))
				jogador.receber_ouro(ganho)
				if jogador.humano and ganho > 0:
					Efeitos.texto(partida, global_position, "+%d" % ganho, Color("#ffd870"), 34)
				if mina != null and is_instance_valid(mina) and mina.meteoro:
					partida.estatisticas.marcar(jogador, "meteoro")
				if jogador.humano and partida.visivel_para_humanos(global_position):
					partida.tocar_som("moeda", global_position, -16.0)
				carga = 0
				saco.visible = false
				_estado_coleta = 0
				if mina != null and is_instance_valid(mina):
					_caminhar(mina.global_position)
			elif caminho.is_empty() or _t_repath <= 0.0:
				_caminhar(_deposito.global_position)


# --- Vida e morte -------------------------------------------------------------------------

func receber_dano(qtd: float, tipo_d: String, atacante: Entidade = null) -> float:
	if guarnicao != null:
		return 0.0
	var d := super.receber_dano(qtd, tipo_d, atacante)
	if d > 0.0 and atacante != null and info.has("fauna"):
		agressor = atacante
	if d > 0.0 and vivo:
		if not rig.em_acao():
			rig.tocar(RigVoxel.Estado.DANO)
		# revida se estiver parado sem alvo
		if ordem == Ordem.PARADO and atacante != null and is_instance_valid(atacante) and not _alvo_valido(alvo) and pode_atacar():
			alvo = atacante
	return d


func morrer(atacante: Entidade = null) -> void:
	if not vivo:
		return
	if barco and not carga_barco.is_empty():
		_naufragar()
	if a_bordo != null:
		if is_instance_valid(a_bordo):
			a_bordo.carga_barco.erase(self)
		a_bordo = null
		visible = true
	super.morrer(atacante)
	if guarnicao != null:
		guarnicao.remover_guarnicao(self)
		guarnicao = null
	rig.tocar(RigVoxel.Estado.MORRER)
	disco.visible = false
	anel.visible = false
	if barra:
		barra.visible = false
	if saco:
		saco.visible = false
	partida.ao_morrer(self, atacante)
	var t := get_tree().create_timer(4.5)
	t.timeout.connect(queue_free)


func definir_selecao(sim: bool) -> void:
	selecionado = sim
	anel.visible = sim and vivo
