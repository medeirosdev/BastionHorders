class_name Estrutura
extends Entidade
## Prédio, torre ou barreira. Nasce como canteiro de obras e sobe sozinho.
##
## Torres têm modos: projetil (com rajada/espalhamento), cadeia (raio que
## salta), chamas (cone curto), feixe (contínuo, esquenta), aura (cura,
## conserto, proteção ou dreno) e nenhum (só guarnição).

const DIRECOES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

var celula := Vector2i.ZERO
var tam := Vector2i.ONE
var construida := false
var progresso := 0.0
var tempo_construcao := 10.0
var fila: Array[String] = []
var t_fila := 0.0
var ponto_encontro := Vector3.INF
var guarnicao: Array = []  # Array[Unidade]
var selecionado := false

var malha: MeshInstance3D
var topo: MeshInstance3D
var _andaimes: Array[MeshInstance3D] = []
var _bracos: Dictionary = {}  # Vector2i -> MeshInstance3D
var _folha: MeshInstance3D
var _anel: MeshInstance3D
var _bandeira_encontro: MeshInstance3D
var _altura_modelo := 3.0
var _altura_topo_base := 0.0
var demolida := false  # derrubada pelo dono (não explode)
var _voxels_destrocos: Array = []

# Torre
var recarga := 0.0
var _t_pensar := 0.0
var alvo: Entidade = null
var _t_feixe := 0.0
var _feixe: MeshInstance3D
var _alvo_feixe: Entidade = null
var _t_regen := 0.0

# Melhorias
var ramo := ""            # ramo de nível 2 escolhido (torres)
var caldeirao := false    # muralha com óleo fervente
var _t_oleo := 0.0
var abaixada := true      # ponte levadiça
var _pivo_ponte: Node3D
var revelada := false     # armadilha escondida já vista pelo inimigo
var _t_gatilho := 0.0

# Casa
var _t_filho := 0.0
var _acum_imposto := 0.0
var _acum_renda := 0.0
var _t_revela := 0.0
var _variante := 0

# Extrator de ouro
var conectado := false
var rota_canos := PackedVector3Array()  # do extrator até quem recebe o ouro
var _mina_ext: Mina = null
var _acum_ouro := 0.0
var _t_pepita := 0.0
var _pepitas: Array = []  # [MeshInstance3D, distância percorrida]


func configurar(p: Partida, j: Jogador, t: String, c: Vector2i, ja_pronta := false) -> void:
	partida = p
	jogador = j
	time = j.time
	tipo = t
	info = Dados.ESTRUTURAS[t]
	eh_estrutura = true
	celula = c
	tam = info["tam"]
	armadura = info["armadura"]
	hp_max = info["hp"]
	if j.faccao == "humanos" and info["categoria"] in ["barreira", "torre"]:
		hp_max *= 1.35
	raio = maxf(tam.x, tam.y) * 0.5
	tempo_construcao = info["tempo"] * j.fator_construcao()
	var y_chao := Mapa.topo_celula(c) if info.get("cano", false) else Mapa.altura_celula(c)
	position = Vector3(c.x + tam.x * 0.5, y_chao, c.y + tam.y * 0.5)
	_t_pensar = p.rng.randf() * 0.3

	if info["categoria"] == "barreira":
		_montar_barreira()
	else:
		_montar_predio()
	if info.get("sobre_agua", false):
		_montar_ponte()
	_anel = Efeitos.criar_anel(maxf(tam.x, tam.y) * 1.35, Color(1, 1, 1), 0.8, Partida.camada_privada(j.idx))
	_anel.visible = false
	add_child(_anel)
	criar_barra(maxf(1.0, tam.x * 0.8), _altura_modelo + 0.6)
	if ja_pronta:
		progresso = 1.0
		hp = hp_max
		_concluir(false)
	else:
		hp = hp_max * 0.1
		_atualizar_obra()


func _montar_predio() -> void:
	var m := ModelosRTS.estrutura(tipo, jogador.faccao, jogador.cor)
	malha = MeshInstance3D.new()
	malha.mesh = m["base"]
	malha.position = Vector3(-tam.x * 0.5, 0, -tam.y * 0.5)
	add_child(malha)
	_voxels_destrocos = m["voxels"]
	var aabb: AABB = (m["base"] as ArrayMesh).get_aabb()
	_altura_modelo = aabb.end.y
	if m["topo"] != null:
		topo = MeshInstance3D.new()
		topo.mesh = m["topo"]
		topo.position = Vector3(0, m["altura_topo"], 0)
		_altura_topo_base = m["altura_topo"]
		add_child(topo)
		_altura_modelo = m["altura_topo"] + (m["topo"] as ArrayMesh).get_aabb().end.y
	altura_alvo = minf(_altura_modelo * 0.5, 1.5)
	if tipo == "fortaleza" and jogador.estandarte:
		_pendurar_estandarte()


static var _shader_estandarte: Shader


## Estandarte do dono pendurado na frente da Fortaleza.
func _pendurar_estandarte() -> void:
	if _shader_estandarte == null:
		_shader_estandarte = load("res://assets/shaders/estandarte.gdshader")
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 1.2)
	var mat := ShaderMaterial.new()
	mat.shader = _shader_estandarte
	mat.set_shader_parameter("tex", jogador.estandarte)
	for lado in [1.0, -1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0, _altura_modelo * 0.5, tam.y * 0.5 * lado + 0.06 * lado)
		if lado < 0:
			mi.rotation.y = PI
		add_child(mi)


func _montar_barreira() -> void:
	var m := ModelosRTS.barreira(tipo, jogador.faccao, jogador.cor)
	malha = MeshInstance3D.new()
	malha.mesh = m["poste"]
	add_child(malha)
	_voxels_destrocos = m["voxels"]
	_altura_modelo = (m["poste"] as ArrayMesh).get_aabb().end.y
	altura_alvo = minf(_altura_modelo * 0.5, 0.8)
	if m["folha"] != null and tipo == "portao":
		_folha = MeshInstance3D.new()
		_folha.mesh = m["folha"]
		_folha.position = Vector3(0, 0, 0)
		add_child(_folha)
	if m["braco"] != null:
		for d in DIRECOES:
			var b := MeshInstance3D.new()
			b.mesh = m["braco"]
			b.rotation.y = -atan2(float(d.y), float(d.x))
			b.visible = false
			add_child(b)
			_bracos[d] = b


## Ponte levadiça: o tabuleiro gira numa dobradiça na ponta; corre na direção
## em que há chão dos dois lados.
func _montar_ponte() -> void:
	var m := ModelosRTS.barreira(tipo, jogador.faccao, jogador.cor)
	var ao_longo_x := partida.mapa.terreno_livre(celula + Vector2i(1, 0)) and partida.mapa.terreno_livre(celula + Vector2i(-1, 0))
	malha.rotation.y = PI * 0.5 if ao_longo_x else 0.0
	_pivo_ponte = Node3D.new()
	_pivo_ponte.rotation.y = malha.rotation.y
	add_child(_pivo_ponte)
	var dobradica := Node3D.new()
	dobradica.position = Vector3(0, 0, -0.5)
	_pivo_ponte.add_child(dobradica)
	_folha = MeshInstance3D.new()
	_folha.mesh = m["folha"]
	_folha.position = Vector3(0, 0, 0.5)
	dobradica.add_child(_folha)
	_folha.set_meta("dobradica", dobradica)


## Liga os braços da barreira aos vizinhos do mesmo dono (muros, portões, torres).
func conectar_vizinhos() -> void:
	if _bracos.is_empty() and tipo != "portao":
		return
	for d in DIRECOES:
		var e = partida.mapa.ocupante.get(celula + d)
		var liga: bool = e != null and is_instance_valid(e) and e != self and (e as Entidade).jogador == jogador \
			and (e as Entidade).info.get("categoria", "") in ["barreira", "torre"] and (e as Entidade).tipo != "estacas" \
			and not (e as Entidade).info.get("cano", false) and not (e as Entidade).info.has("gatilho") and not (e as Entidade).info.get("fosso", false)
		if info.get("cano", false):
			# cano liga em outro cano, no extrator e em quem recebe ouro
			liga = e != null and is_instance_valid(e) and e != self and (e as Entidade).jogador == jogador \
				and ((e as Entidade).info.get("cano", false) or (e as Entidade).info.get("extrator", false) or (e as Entidade).info.get("deposito", false))
		elif info.has("gatilho") or info.get("fosso", false) or info.get("sobre_agua", false):
			liga = false
		if _bracos.has(d):
			_bracos[d].visible = liga and tipo != "estacas"
			if liga and info.get("cano", false):
				_inclinar_braco(_bracos[d], d, e as Node3D)
	# o portão fica alinhado com os muros ao lado
	if _folha != null and tipo == "portao":
		var horiz := _tem_vizinho(Vector2i(1, 0)) or _tem_vizinho(Vector2i(-1, 0))
		var vert := _tem_vizinho(Vector2i(0, 1)) or _tem_vizinho(Vector2i(0, -1))
		var giro := PI * 0.5 if vert and not horiz else 0.0
		malha.rotation.y = giro
		_folha.rotation.y = giro


## Cano: o braço sobe ou desce até o meio do caminho para o vizinho (o vizinho
## faz a outra metade), assim a linha acompanha morros e penhascos.
func _inclinar_braco(b: MeshInstance3D, d: Vector2i, viz: Node3D) -> void:
	var h_viz := Mapa.topo_celula(celula + d) if (viz as Entidade).info.get("cano", false) else viz.global_position.y
	var meio := (h_viz - global_position.y) * 0.5
	b.rotation = Vector3(0, -atan2(float(d.y), float(d.x)), atan2(meio, 0.5))
	b.scale = Vector3(sqrt(0.25 + meio * meio) / 0.5, 1, 1)


func _tem_vizinho(d: Vector2i) -> bool:
	var e = partida.mapa.ocupante.get(celula + d)
	return e != null and is_instance_valid(e) and (e as Entidade).jogador == jogador and (e as Entidade).info.get("categoria", "") == "barreira"


func passavel_para(t: int) -> bool:
	if info.get("armadilha", false) or info.get("passavel_todos", false):
		return true
	# prédios comuns (casas, quartéis, fortaleza…) não travam ninguém: só
	# muros, portões e torres seguram as tropas
	if info["categoria"] == "base":
		return true
	if info.get("sobre_agua", false):
		return construida and abaixada
	return info.get("passavel", false) and t == time and construida


func distancia_borda(p: Vector3) -> float:
	var minx := float(celula.x)
	var minz := float(celula.y)
	var dx := maxf(maxf(minx - p.x, 0.0), p.x - (minx + tam.x))
	var dz := maxf(maxf(minz - p.z, 0.0), p.z - (minz + tam.y))
	return Vector2(dx, dz).length()


func centro() -> Vector3:
	return global_position + Vector3(0, altura_alvo, 0)


## Armadilha que o inimigo ainda não descobriu.
func escondida() -> bool:
	return info.get("oculta", false) and not revelada


# --- Obra --------------------------------------------------------------------------

func _atualizar_obra() -> void:
	var corte := lerpf(0.05, _altura_modelo + 0.5, progresso)
	for mi in _malhas():
		mi.set_instance_shader_parameter("corte_y", corte)
	if _andaimes.is_empty() and not construida and info["categoria"] != "barreira":
		for x in tam.x:
			for z in tam.y:
				var a := MeshInstance3D.new()
				a.mesh = ModelosRTS.malha("andaime")
				a.position = Vector3(x - tam.x * 0.5, 0, z - tam.y * 0.5)
				add_child(a)
				_andaimes.append(a)


func _malhas() -> Array:
	var lista: Array = [malha]
	if topo:
		lista.append(topo)
	if _folha:
		lista.append(_folha)
	for b in _bracos.values():
		lista.append(b)
	return lista


func _concluir(avisar := true) -> void:
	construida = true
	progresso = 1.0
	for mi in _malhas():
		mi.set_instance_shader_parameter("corte_y", 1000.0)
	for a in _andaimes:
		a.queue_free()
	_andaimes.clear()
	jogador.recalcular_pop_max()
	_atualizar_nav()
	if info.get("fosso", false):
		partida.no_proximo_passo(partida.encher_fosso.bind(self))
		return
	if info.get("cano", false) or info.get("extrator", false) or info.get("deposito", false):
		partida.rede_suja = true
	if info.get("casa", false):
		for i in 2:
			_novo_morador(false)
		_t_filho = partida.rng.randf_range(60.0, 100.0)
	if avisar and info["categoria"] != "barreira":
		jogador.avisar("%s pronto(a)." % Dados.nome(tipo, jogador.faccao))
		if jogador.humano:
			partida.tocar_som("obra_pronta", global_position, -8.0)
		Efeitos.poeira(partida, global_position, maxf(tam.x, tam.y) * 0.5)
		_pulo_pronto()


## Animação: o prédio "assenta" quando a obra termina (só visual).
func _pulo_pronto() -> void:
	var raiz := malha.get_parent() as Node3D if malha else null
	if raiz == null or raiz == self:
		raiz = malha
	if raiz == null:
		return
	var tw := raiz.create_tween()
	tw.tween_property(raiz, "scale", Vector3(1.06, 0.9, 1.06), 0.09)
	tw.tween_property(raiz, "scale", Vector3(0.97, 1.06, 0.97), 0.12)
	tw.tween_property(raiz, "scale", Vector3.ONE, 0.16)


func _atualizar_nav() -> void:
	for x in tam.x:
		for z in tam.y:
			partida.nav.atualizar(celula + Vector2i(x, z))


# --- Ciclo -------------------------------------------------------------------------

func passo(delta: float) -> void:
	if Partida.desligar.has("estrutura"):
		return
	if not vivo or partida == null or partida.pausado:
		return
	atualizar_efeitos(delta)
	if not construida:
		var antes := progresso
		progresso = minf(1.0, progresso + delta / tempo_construcao)
		hp = minf(hp_max, hp + hp_max * 0.9 * (progresso - antes))
		_atualizar_obra()
		# marteladas da obra (só som; prédios grandes, de vez em quando)
		if info["categoria"] != "barreira" and floori(antes * tempo_construcao / 0.85) != floori(progresso * tempo_construcao / 0.85):
			partida.tocar_som("martelo", global_position, -14.0)
		if progresso >= 1.0:
			_concluir()
		return
	_processar_fila(delta)
	if jogador.faccao == "magicos" and hp < hp_max and partida.tempo - t_ultimo_dano > 3.0:
		curar(maxf(2.0, hp_max * 0.006) * delta)
	if _folha != null:
		if tipo == "portao":
			_animar_portao(delta)
		elif _pivo_ponte:
			var d: Node3D = _folha.get_meta("dobradica")
			d.rotation.x = move_toward(d.rotation.x, 0.0 if abaixada else -1.35, delta * 2.2)
	if info.has("gatilho"):
		_processar_gatilho(delta)
		return
	if info.get("casa", false):
		_processar_casa(delta)
	elif info.get("extrator", false):
		_processar_extrator(delta)
	elif info.has("elixir"):
		_processar_bomba_elixir(delta)
	if caldeirao:
		_processar_oleo(delta)
	if info.has("renda"):
		_acum_renda += float(info["renda"]) * delta
		if _acum_renda >= 5.0:
			jogador.receber_ouro(int(_acum_renda))
			_acum_renda -= int(_acum_renda)
	if info.has("revela"):
		_t_revela -= delta
		if _t_revela <= 0.0:
			_t_revela = 1.0
			for e: Estrutura in partida.estruturas:
				if e.escondida() and e.inimigo_de(time) and e.global_position.distance_to(global_position) < float(info["revela"]):
					e.revelar()
					if jogador.humano:
						jogador.avisar("A Torre de Vigia achou uma armadilha!", Color("#ffd870"), e.global_position)
	_processar_torre(delta)


# --- Produção ----------------------------------------------------------------------

func produz() -> bool:
	return tipo in Dados.PREDIO_DO_SLOT.values()


func enfileirar(t: String) -> void:
	fila.append(t)
	if fila.size() == 1:
		t_fila = 0.0


func cancelar_ultimo() -> String:
	if fila.is_empty():
		return ""
	return fila.pop_back()


func tempo_treino(t: String) -> float:
	var iguais := maxi(1, jogador.contar(tipo, true))
	return Dados.UNIDADES[t]["tempo"] * jogador.fator_treino() / (1.0 + 0.35 * float(iguais - 1))


func progresso_fila() -> float:
	if fila.is_empty():
		return 0.0
	return clampf(t_fila / tempo_treino(fila[0]), 0.0, 1.0)


func _processar_fila(delta: float) -> void:
	if fila.is_empty():
		return
	t_fila += delta
	if t_fila >= tempo_treino(fila[0]):
		var t: String = fila.pop_front()
		t_fila = 0.0
		var saida := _ponto_saida()
		if Dados.UNIDADES[t].get("barco", false):
			var ca := partida.mapa.margem_para_barco(celula + tam / 2, 4, true)
			if ca.x < 0:
				ca = partida.mapa.margem_para_barco(celula + tam / 2, 8, true)
			if ca.x >= 0:
				saida = Vector3(ca.x + 0.5, 0, ca.y + 0.5)
		var u := partida.criar_unidade(t, jogador, saida)
		if jogador.humano and not u.eh_coletor():
			partida.tocar_som("tropa_pronta", saida, -12.0)
		if u.eh_coletor():
			var m := partida.mina_mais_proxima(saida, 20.0)
			if m:
				u.mandar_coletar(m)
		elif ponto_encontro != Vector3.INF and not u.barco:
			u.mandar_atacar_mover(ponto_encontro)
		else:
			u.parar()


func _ponto_saida() -> Vector3:
	var alvo_p := ponto_encontro if ponto_encontro != Vector3.INF else global_position + Vector3(0, 0, tam.y)
	var melhor := Vector2i(-1, -1)
	var melhor_d := INF
	for x in range(celula.x - 1, celula.x + tam.x + 1):
		for z in range(celula.y - 1, celula.y + tam.y + 1):
			var c := Vector2i(x, z)
			if x >= celula.x and x < celula.x + tam.x and z >= celula.y and z < celula.y + tam.y:
				continue
			if partida.mapa.bloqueado(c, time):
				continue
			var d := Mapa.centro_celula(c).distance_squared_to(alvo_p)
			if d < melhor_d:
				melhor_d = d
				melhor = c
	if melhor.x < 0:
		melhor = partida.mapa.livre_mais_proxima(celula + Vector2i(0, tam.y), time)
	return Mapa.centro_celula(melhor)


func definir_encontro(p: Vector3) -> void:
	ponto_encontro = p
	if _bandeira_encontro == null:
		_bandeira_encontro = Efeitos.criar_anel(0.9, jogador.cor, 0.9, Partida.camada_privada(jogador.idx))
		partida.mundo.add_child(_bandeira_encontro)
	_bandeira_encontro.global_position = Vector3(p.x, 0.03, p.z)
	_bandeira_encontro.visible = selecionado


# --- Guarnição ---------------------------------------------------------------------

func capacidade_guarnicao() -> int:
	return info.get("guarnicao", 0) if construida else 0


func vaga_guarnicao() -> bool:
	return guarnicao.size() < capacidade_guarnicao()


func guarnecer(u: Unidade) -> void:
	if not vaga_guarnicao() or u in guarnicao:
		return
	guarnicao.append(u)
	u.entrar_em(self, _pos_guarnicao(guarnicao.size() - 1))
	partida.tocar_som("porta", global_position, -10.0)


func _pos_guarnicao(i: int) -> Vector3:
	var h := _altura_modelo - 0.35
	if info["categoria"] == "barreira":
		h = _altura_modelo - 0.3
		return global_position + Vector3(0, h, 0)
	if topo:
		h = topo.position.y
	var n := maxi(1, capacidade_guarnicao())
	var ang := TAU * float(i) / float(n) + 0.6
	var r := minf(tam.x, tam.y) * 0.32 if n > 1 else 0.0
	if tipo == "fortaleza":
		h = 1.6
		r = tam.x * 0.42
	return global_position + Vector3(cos(ang) * r, h, sin(ang) * r)


func remover_guarnicao(u: Unidade) -> void:
	guarnicao.erase(u)


func esvaziar_guarnicao() -> void:
	for u: Unidade in guarnicao.duplicate():
		u.mandar_mover(global_position + Vector3(0, 0, tam.y * 0.5 + 1.0))


# --- Portão ------------------------------------------------------------------------

func _animar_portao(delta: float) -> void:
	var abre := false
	for u: Unidade in partida.aliados_em(global_position, 1.6, time):
		if u.vivo:
			abre = true
			break
	var alvo_y := -1.7 if abre else 0.0
	_folha.position.y = move_toward(_folha.position.y, alvo_y, delta * 5.0)


# --- Torre -------------------------------------------------------------------------

func _alcance() -> float:
	var a: float = info.get("alcance_ataque", info.get("alcance", 0.0))
	a *= partida.mult_alcance_torre(self)
	if jogador.faccao == "magicos" and info["categoria"] == "torre":
		a += 1.5
	return a


func _processar_torre(delta: float) -> void:
	recarga -= delta
	var modo: String = info.get("modo", "projetil" if info.has("dano") else "nenhum")
	if modo == "aura":
		_t_regen -= delta
		if _t_regen <= 0.0:
			_t_regen = info.get("recarga", 1.0)
			_aura()
		if not info.has("projetil"):
			return
		modo = "projetil"
	if modo == "nenhum":
		return
	_t_pensar -= delta
	if _t_pensar <= 0.0:
		_t_pensar = 0.3
		if not _alvo_valido(alvo) or distancia_alvo(alvo) > _alcance():
			alvo = _procurar_alvo()
	if modo == "feixe":
		_processar_feixe(delta)
		return
	if not _alvo_valido(alvo):
		return
	if topo:
		var dir := alvo.global_position - global_position
		topo.rotation.y = lerp_angle(topo.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 8.0))
	if recarga > 0.0:
		return
	recarga = info["recarga"]
	var origem := global_position + Vector3(0, _altura_modelo - 0.2, 0)
	match modo:
		"cadeia":
			_raio_em_cadeia(origem)
		"chamas":
			_chamas(_boca_arma(origem))
		_:
			var rajada: int = info.get("rajada", 1)
			var proj: String = info.get("projetil", "flecha")
			var saida := _boca_arma(origem) if TorresVoxel.tem(tipo) or proj in ["bala", "tiro", "virote"] else origem
			for i in rajada:
				Projetil.disparar_de(partida, self, saida, alvo, proj, info["dano"],
					info["tipo_dano"], info.get("area", 0.0), info, info.get("espalha", 0.0) * float(mini(i, 1)))
			_coice_topo(0.14 if proj in ["bala", "bomba", "obus"] else (0.08 if proj == "virote" else 0.03))


## Boca da arma no topo: na altura da plataforma e um pouco à frente, virada
## para o alvo (só usa estado da simulação, igual em todas as máquinas).
func _boca_arma(origem: Vector3) -> Vector3:
	if topo == null or alvo == null:
		return origem
	var dir := alvo.global_position - global_position
	dir.y = 0.0
	if dir.length() < 0.01:
		return origem
	return Vector3(global_position.x, global_position.y + _altura_topo_base + 0.75, global_position.z) + dir.normalized() * 0.7


var _tw_coice: Tween


## Coice do topo ao atirar (só visual).
func _coice_topo(forca: float) -> void:
	if topo == null:
		return
	if _tw_coice != null and _tw_coice.is_valid():
		_tw_coice.kill()
	var base := Vector3(0, _altura_topo_base, 0)
	topo.position = base - topo.transform.basis.z.normalized() * forca
	_tw_coice = topo.create_tween()
	_tw_coice.tween_property(topo, "position", base, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func distancia_alvo(e: Entidade) -> float:
	return e.distancia_borda(global_position) - raio


func _alvo_valido(o: Variant) -> bool:
	if o == null or not is_instance_valid(o):
		return false
	var e := o as Entidade
	return e != null and e.vivo and e.inimigo_de(time) \
		and not (e is Unidade and (e as Unidade).guarnicao != null)


func _procurar_alvo() -> Entidade:
	var a := _alcance()
	var minimo: float = info.get("min_alcance", 0.0)
	var melhor: Entidade = null
	var melhor_d := INF
	for e: Entidade in partida.inimigos_em(global_position, a + raio + 1.0, time):
		if e is Unidade and (e as Unidade).guarnicao != null:
			continue
		var d := distancia_alvo(e)
		if d > a or d < minimo:
			continue
		if e.eh_estrutura:
			d += 6.0  # unidades primeiro
		if d < melhor_d:
			melhor_d = d
			melhor = e
	return melhor


func _raio_em_cadeia(origem: Vector3) -> void:
	var atingidos: Array = []
	var atual := alvo
	var de := origem
	var dano_atual: float = info["dano"]
	for i in info.get("cadeia", 3):
		if atual == null:
			break
		atingidos.append(atual)
		Efeitos.raio(partida, de, atual.centro(), TorresVoxel.RAIO.get(jogador.faccao, Color("#9fd8ff")))
		partida.causar_dano(self, atual, dano_atual, info["tipo_dano"], 0.0, atual.global_position)
		de = atual.centro()
		dano_atual *= 0.8
		var prox: Entidade = null
		var pd := 3.5
		for e: Entidade in partida.inimigos_em(atual.global_position, 3.5, time):
			if e in atingidos or e.eh_estrutura:
				continue
			var d := e.global_position.distance_to(atual.global_position)
			if d < pd:
				pd = d
				prox = e
		atual = prox
	partida.tocar_som("el_abismo", global_position, -6.0)


func _chamas(origem: Vector3) -> void:
	var dir := (alvo.global_position - global_position)
	dir.y = 0
	dir = dir.normalized()
	var a := _alcance()
	for e: Entidade in partida.inimigos_em(global_position, a + 1.0, time):
		var para := e.global_position - global_position
		para.y = 0
		if para.length() - e.raio > a + raio:
			continue
		if para.length() > 0.5 and dir.dot(para.normalized()) < 0.8:
			continue
		partida.causar_dano(self, e, info["dano"], info["tipo_dano"], 0.0, e.global_position)
	Efeitos.chamas(partida, origem, dir, a, TorresVoxel.FOGO.get(jogador.faccao, Color("#ff8a2a")))
	partida.tocar_som("el_fogo", global_position, -12.0)


func _processar_feixe(delta: float) -> void:
	if not _alvo_valido(alvo):
		if _feixe:
			_feixe.visible = false
		_t_feixe = 0.0
		_alvo_feixe = null
		return
	if alvo != _alvo_feixe:
		_alvo_feixe = alvo
		_t_feixe = 0.0
	_t_feixe += delta
	var origem := global_position + Vector3(0, _altura_modelo - 0.3, 0)
	if _feixe == null:
		_feixe = Efeitos.criar_feixe(Color("#c9f4ff"))
		partida.mundo.add_child(_feixe)
	_feixe.visible = true
	var calor := clampf(_t_feixe / 3.0, 0.0, 1.0)
	Efeitos.posicionar_feixe(_feixe, origem, alvo.centro(), 0.06 + 0.12 * calor, Color("#c9f4ff").lerp(Color("#ff7aff"), calor))
	if recarga <= 0.0:
		recarga = info["recarga"]
		var d := lerpf(info["dano"], info.get("dano_max", info["dano"]), calor)
		partida.causar_dano(self, alvo, d, info["tipo_dano"], 0.0, alvo.global_position)


func _aura() -> void:
	var r := _alcance() if not info.has("alcance_ataque") else float(info["alcance"])
	if info.has("cura") or info.has("repara"):
		var algum := false
		for u: Unidade in partida.aliados_em(global_position, r, time):
			if u.hp < u.hp_max and u.curar(info.get("cura", 0.0)) > 0.0:
				algum = true
				Efeitos.brilho_cura(partida, u.global_position, Color("#6aff9a"))
		for e: Estrutura in partida.estruturas_aliadas_em(global_position, r, time):
			if e != self and e.construida and e.info["categoria"] in ["barreira", "torre"] and e.hp < e.hp_max:
				e.curar(info.get("repara", 0.0))
				algum = true
				Efeitos.brilho_cura(partida, e.global_position, Color("#6aff9a"))
		if algum and topo:
			topo.rotation.y += 0.5
	if info.has("inspira"):
		for u: Unidade in partida.aliados_em(global_position, r, time):
			if not u.eh_coletor():
				u.aplicar_bonus("furia", info["inspira"], 1.5)
				u.aplicar_bonus("pressa", info["inspira"] * 0.66, 1.5)
		if topo:
			topo.rotation.y += 0.2
	if info.has("protecao"):
		for u: Unidade in partida.aliados_em(global_position, r, time):
			u.aplicar_protecao(info["protecao"])
		for e: Estrutura in partida.estruturas_aliadas_em(global_position, r, time):
			e.aplicar_protecao(info["protecao"] * 0.5)
	if info.has("lodo"):
		for e: Entidade in partida.inimigos_em(global_position, r, time):
			if e is Unidade and not (e as Unidade).voa and e.distancia_borda(global_position) <= r:
				e.aplicar_lento(info["lodo"], 1.3)
				partida.causar_dano(self, e, info["dano"], info["tipo_dano"], 0.0, e.global_position)
		if topo:
			topo.rotation.y += 0.3
	if info.get("dreno", false):
		var total := 0.0
		for e: Entidade in partida.inimigos_em(global_position, r, time):
			if e.eh_estrutura or e.distancia_borda(global_position) > r:
				continue
			if e is Unidade and (e as Unidade).guarnicao != null:
				continue
			total += partida.causar_dano(self, e, info["dano"], info["tipo_dano"], 0.0, e.global_position)
			Efeitos.raio(partida, centro() + Vector3(0, 1.5, 0), e.centro(), Color("#c070ff"), 0.12)
		if total > 0.0:
			var aliados := partida.aliados_em(global_position, r, time)
			for u: Unidade in aliados:
				u.curar(total / maxf(1.0, aliados.size()))
			curar(total * 0.3)


# --- Casa -----------------------------------------------------------------------------

func moradores() -> Array:
	return get_children().filter(func(f) -> bool: return f is Civil)


func _novo_morador(filho: bool) -> void:
	var c := Civil.new()
	add_child(c)
	c.configurar(self, filho, _variante)
	_variante += 1


func _processar_casa(delta: float) -> void:
	var gente := moradores()
	var adultos := 0
	var criancas := 0
	for c: Civil in gente:
		c.envelhecer(delta)
		if c.crianca:
			criancas += 1
		else:
			adultos += 1
	var doente := partida.eventos != null and partida.eventos.casa_doente(self)
	_acum_imposto += float(info.get("imposto", 0.2)) * adultos * delta * (0.4 if doente else 1.0)
	if doente and randf() < delta * 0.6 and partida.visivel_para_humanos(global_position):
		Efeitos.brilho_cura(partida, global_position + Vector3(randf_range(-0.8, 0.8), 1.2, randf_range(-0.8, 0.8)), Color("#9ad84a"))
	if _acum_imposto >= 1.0:
		var q := int(_acum_imposto)
		_acum_imposto -= q
		jogador.receber_ouro(q)
	if not doente:
		_t_filho -= delta * (1.5 if partida.ambiente and partida.ambiente.estacao == "primavera" else 1.0)
	if _t_filho <= 0.0:
		_t_filho = partida.rng.randf_range(70.0, 110.0)
		if adultos >= 2 and criancas < 2 and gente.size() < 5:
			_novo_morador(true)
			jogador.avisar("Nasceu uma criança numa casa!", Color("#ffd8e8"))


# --- Bomba de elixir -------------------------------------------------------------------

func _processar_bomba_elixir(delta: float) -> void:
	jogador.elixir += float(info["elixir"]) * delta
	if topo:  # pistão sobe e desce, o tanque pulsa
		var t := partida.tempo * 2.6 + float(nid % 7) * 0.7
		topo.position.y = _altura_topo_base + absf(sin(t)) * 0.12
	_t_pepita -= delta
	if _t_pepita <= 0.0 and visible:
		_t_pepita = 1.1
		Efeitos.bolha_elixir(partida, global_position + Vector3(0, _altura_modelo * 0.85, 0), _mascara_visual)


# --- Extrator de ouro ----------------------------------------------------------------

func mina_do_extrator() -> Mina:
	if _mina_ext == null or not is_instance_valid(_mina_ext):
		_mina_ext = partida.mina_colada(celula, tam)
	return _mina_ext


func _processar_extrator(delta: float) -> void:
	var m := mina_do_extrator()
	if conectado and m != null and m.ouro > 0:
		_acum_ouro += float(info.get("taxa", 4.0)) * delta
		if _acum_ouro >= 1.0:
			var q := int(_acum_ouro)
			_acum_ouro -= q
			jogador.receber_ouro(m.extrair(q))
		if topo:
			topo.rotation.y += delta * 2.5
		_t_pepita -= delta
		if _t_pepita <= 0.0 and rota_canos.size() >= 2 and visible:
			_t_pepita = 0.6
			var mi := MeshInstance3D.new()
			mi.mesh = ModelosRTS.malha("pepita")
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			partida.mundo.add_child(mi)
			if _mascara_visual != 1:
				mi.layers = maxi(1, _mascara_visual)
			mi.global_position = rota_canos[0]
			_pepitas.append([mi, 0.0])
	_andar_pepitas(delta)


## Pepitas descem pelo cano até o depósito (só visual).
func _andar_pepitas(delta: float) -> void:
	if _pepitas.is_empty():
		return
	var vivas: Array = []
	for pp: Array in _pepitas:
		var mi: MeshInstance3D = pp[0]
		pp[1] = float(pp[1]) + delta * 3.0
		var k := int(pp[1])
		if k >= rota_canos.size() - 1 or not conectado:
			mi.queue_free()
			continue
		var f := float(pp[1]) - k
		mi.global_position = rota_canos[k].lerp(rota_canos[k + 1], f) + Vector3(0, 0.32, 0)
		mi.visible = visible
		vivas.append(pp)
	_pepitas = vivas


# --- Melhorias ----------------------------------------------------------------------

func pode_ramo() -> bool:
	return construida and ramo == "" and Dados.RAMOS.has(tipo)


func aplicar_ramo(i: int) -> void:
	var r: Dictionary = Dados.RAMOS[tipo][i]
	ramo = r["id"]
	var frac := hp / hp_max
	info = Dados.aplicar_ramo(info, r)
	hp_max *= 1.2
	hp = hp_max * frac
	_insignia(ModelosRTS.malha("insignia"))
	Efeitos.brilho_cura(partida, global_position, Color("#ffd870"))


func instalar_caldeirao() -> void:
	if caldeirao:
		return
	caldeirao = true
	_insignia(ModelosRTS.malha("caldeirao"), 0.0)


func _insignia(m: Mesh, folga := 0.25) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = Vector3(0, _altura_modelo + folga, 0)
	add_child(mi)
	if _mascara_visual != 1:
		mi.layers = maxi(1, _mascara_visual)
		mi.set_meta("nevoa", true)


func alternar_ponte() -> void:
	abaixada = not abaixada
	_atualizar_nav()
	partida.tocar_som("porta", global_position, -4.0)


## Óleo fervente: queima quem está batendo no muro.
func _processar_oleo(delta: float) -> void:
	_t_oleo -= delta
	if _t_oleo > 0.0:
		return
	_t_oleo = 0.3
	var c := Dados.CALDEIRAO
	var alvos: Array = []
	for e: Entidade in partida.inimigos_em(global_position, c["alcance"], time):
		if e is Unidade and not (e as Unidade).voa and (e as Unidade).guarnicao == null:
			alvos.append(e)
	if alvos.is_empty():
		return
	_t_oleo = c["recarga"]
	for e: Entidade in alvos:
		partida.causar_dano(self, e, c["dano"], c["tipo_dano"], 0.0, e.global_position, {"lento": c["lento"]})
	var topo_p := global_position + Vector3(0, _altura_modelo, 0)
	var dir: Vector3 = ((alvos[0] as Entidade).global_position - global_position)
	dir.y = 0.0
	Efeitos.chamas(partida, topo_p, (dir.normalized() + Vector3(0, -1.2, 0)).normalized(), 1.6)
	partida.tocar_som("el_fogo", global_position, -8.0)


## Armadilha escondida: dispara quando um inimigo pisa na célula.
## Armadilha descoberta (disparou ou um batedor achou): o inimigo passa a ver e a desviar.
func revelar() -> void:
	if revelada:
		return
	revelada = true
	_atualizar_nav()
	if partida.nevoa:
		partida.nevoa.aplicar(self)


func _processar_gatilho(delta: float) -> void:
	_t_gatilho -= delta
	if _t_gatilho > 0.0:
		return
	_t_gatilho = 0.2
	var g: Dictionary = info["gatilho"]
	var vitimas: Array = []
	for e: Entidade in partida.inimigos_em(global_position, 0.7, time):
		if e is Unidade and not (e as Unidade).voa and (e as Unidade).guarnicao == null:
			vitimas.append(e)
	if vitimas.is_empty():
		return
	revelar()
	if g.has("area"):
		partida.causar_dano_area(self, time, g["dano"], g["tipo"], g["area"], global_position)
		Efeitos.explosao(partida, global_position + Vector3(0, 0.3, 0), g["area"], Color("#ff9a2e"))
		partida.tocar_som("explosao_bolsa", global_position, 0.0)
	else:
		for v: Unidade in vitimas:
			partida.causar_dano(self, v, g["dano"], g["tipo"], 0.0, v.global_position)
			v.aplicar_lento(0.95, g.get("prende", 1.5))
		Efeitos.poeira(partida, global_position, 1.0)
		partida.tocar_som("impacto_pesado", global_position, -4.0)
	if g.get("consumivel", false):
		morrer(null)
		return
	_t_gatilho = g.get("recarga", 6.0)


# --- Vida e morte --------------------------------------------------------------------

var _t_balanco := -10.0


func _ao_levar_dano(d: float, atacante: Entidade) -> void:
	if atacante != null and info["categoria"] != "barreira":
		jogador.avisar_ataque(partida.tempo, global_position)
	# o prédio balança com o golpe (só visual; no máximo 3 vezes por segundo)
	if d >= 6.0 and malha and partida.tempo - _t_balanco > 0.33 and visible:
		_t_balanco = partida.tempo
		var forca := clampf(d / hp_max * 6.0, 0.015, 0.06)
		var lado := 1.0 if (nid + int(partida.tempo * 10.0)) % 2 == 0 else -1.0
		var tw := malha.create_tween()
		tw.tween_property(malha, "rotation:z", forca * lado, 0.05)
		tw.tween_property(malha, "rotation:z", -forca * lado * 0.6, 0.08)
		tw.tween_property(malha, "rotation:z", 0.0, 0.1)


func morrer(atacante: Entidade = null) -> void:
	if not vivo:
		return
	super.morrer(atacante)
	if info["categoria"] != "barreira" or tipo == "portao":
		partida.tremer(global_position, 0.3 + 0.08 * maxi(tam.x, tam.y))
	for u: Unidade in guarnicao.duplicate():
		u.expulsar()
	guarnicao.clear()
	for c: Civil in moradores():
		c.morrer()
	for pp: Array in _pepitas:
		(pp[0] as Node).queue_free()
	_pepitas.clear()
	if info.get("cano", false) or info.get("extrator", false) or info.get("deposito", false):
		partida.rede_suja = true
	if info.has("explode") and not demolida:
		var ex: Dictionary = info["explode"]
		partida.agendar_explosao(global_position, float(ex["raio"]), float(ex["dano"]) * (0.4 + 0.6 * progresso))
	partida.ao_morrer(self, atacante)
	var pos: PackedVector3Array = _voxels_destrocos[0] if not _voxels_destrocos.is_empty() else PackedVector3Array()
	var cores: PackedColorArray = _voxels_destrocos[1] if not _voxels_destrocos.is_empty() else PackedColorArray()
	var itens: Array = []
	var base := malha.global_position
	for i in pos.size():
		itens.append([base + malha.global_basis * pos[i], cores[i]])
	Lascas.soltar(partida.mundo, itens, 0.25, Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), 0.6, Color("#3a3430"))
	Efeitos.poeira(partida, global_position, maxf(tam.x, tam.y))
	partida.tocar_som("morte_desmoronar" if info["categoria"] != "barreira" else "impacto_pesado", global_position, 0.0)
	if _bandeira_encontro:
		_bandeira_encontro.queue_free()
	if _feixe:
		_feixe.queue_free()
	queue_free()


func definir_selecao(sim: bool) -> void:
	selecionado = sim
	_anel.visible = sim
	if _bandeira_encontro:
		_bandeira_encontro.visible = sim
