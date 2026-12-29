class_name Rede
extends Node
## Multiplayer online 1v1 em lockstep sobre ENet.
##
## As duas máquinas rodam a MESMA simulação (passo fixo, sorteios pela semente)
## e trocam só os comandos. Uma ordem dada no passo T é executada no passo
## T + ATRASO nas duas pontas; cada passo só avança quando os comandos dos dois
## jogadores para ele chegaram. A cada HASH_A_CADA passos as duas comparam um
## resumo do estado para pegar dessincronia.

const PORTA := 7777
const ATRASO := 8            # passos entre a ordem e a execução (~133 ms a 60/s)
const HASH_A_CADA := 60

var partida: Partida
var local_idx := 0
var remoto_idx := 1
var dessincronizou := false
var oponente_saiu := false
var travado := 0.0           # segundos parado esperando o outro
var ping_ms := 0.0

var _pendentes: Array = []   # comandos locais ainda não selados
var _cmds: Dictionary = {}   # passo -> {idx: Array de comandos}
var _hash_local: Dictionary = {}
var _hash_remoto: Dictionary = {}
var _t_ping := 0.0
var _iniciado := false       # recebeu o "pronto" do outro (já está ouvindo)
var _t_pronto := 0.0


func configurar(p: Partida, local: int) -> void:
	partida = p
	local_idx = local
	remoto_idx = 1 - local
	name = "Rede"
	for t in ATRASO:
		_cmds[t] = {0: [], 1: []}
	multiplayer.peer_packet.connect(_ao_pacote)
	multiplayer.peer_disconnected.connect(func(_id: int) -> void: _caiu())
	multiplayer.server_disconnected.connect(_caiu)


static func ativa() -> bool:
	var mp := Engine.get_main_loop() as SceneTree
	return mp != null and mp.get_multiplayer().multiplayer_peer != null \
		and mp.get_multiplayer().multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func enfileirar(c: Array) -> void:
	_pendentes.append(c)


func pode_avancar(t: int) -> bool:
	var d: Dictionary = _cmds.get(t, {})
	var ok := d.has(local_idx) and d.has(remoto_idx)
	return ok and _iniciado and not oponente_saiu


## Executa, na ordem dos jogadores (0 e depois 1), os comandos do passo t.
func aplicar_comandos(t: int) -> void:
	var d: Dictionary = _cmds[t]
	for idx in [0, 1]:
		var j: Jogador = partida.jogadores[idx]
		for c: Array in d.get(idx, []):
			var erro := partida.executar_comando(j, c)
			if erro != "" and idx == local_idx:
				j.avisar(erro)
	_cmds.erase(t)


## Fecha os comandos locais para t + ATRASO e manda para o outro.
func depois_do_passo(t: int) -> void:
	travado = 0.0
	var h := -1
	if t % HASH_A_CADA == 0:
		h = partida.hash_estado()
		_hash_local[t] = h
		_checar_hash(t)
	var alvo := t + ATRASO
	_guardar(alvo, local_idx, _pendentes)
	_enviar(["t", alvo, _pendentes, t, h])
	_pendentes = []


func processar_rede() -> void:
	var dt := get_process_delta_time()
	# "pronto" repetido até o outro responder: ninguém começa antes do outro ouvir
	if not _iniciado or partida.tick < 2:
		_t_pronto -= dt
		if _t_pronto <= 0.0:
			_t_pronto = 0.25
			_enviar(["pronto"])
	if not pode_avancar(partida.tick):
		travado += dt
	_t_ping -= dt
	if _t_ping <= 0.0:
		_t_ping = 1.0
		_enviar(["ping", Time.get_ticks_msec()])


func _guardar(t: int, idx: int, cmds: Array) -> void:
	if not _cmds.has(t):
		_cmds[t] = {}
	(_cmds[t] as Dictionary)[idx] = cmds


func _enviar(m: Array) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	multiplayer.send_bytes(var_to_bytes(m), 0, MultiplayerPeer.TRANSFER_MODE_RELIABLE)


func _ao_pacote(_id: int, bytes: PackedByteArray) -> void:
	var m = bytes_to_var(bytes)
	if not m is Array or (m as Array).is_empty():
		return
	match String(m[0]):
		"t":
			_iniciado = true
			_guardar(int(m[1]), remoto_idx, m[2])
			if int(m[4]) != -1:
				_hash_remoto[int(m[3])] = int(m[4])
				_checar_hash(int(m[3]))
		"pronto":
			_iniciado = true
		"ping":
			_enviar(["pong", m[1]])
		"pong":
			ping_ms = lerpf(ping_ms, float(Time.get_ticks_msec() - int(m[1])), 0.3)
		"sair":
			_caiu()


func _checar_hash(t: int) -> void:
	if not (_hash_local.has(t) and _hash_remoto.has(t)):
		return
	if _hash_local[t] != _hash_remoto[t] and not dessincronizou:
		dessincronizou = true
		push_warning("Rede: dessincronia no passo %d (%d != %d)" % [t, _hash_local[t], _hash_remoto[t]])
		print("REDE DESSINCRONIA passo %d" % t)
		partida.jogadores[local_idx].avisar("Aviso: as partidas dessincronizaram.", Color("#ff7a5a"))
	elif not dessincronizou and t % (HASH_A_CADA * 10) == 0:
		print("rede: passo %d sincronizado (hash %d) ping %.0f ms" % [t, _hash_local[t], ping_ms])
	_hash_local.erase(t)
	_hash_remoto.erase(t)


func _caiu() -> void:
	if oponente_saiu:
		return
	oponente_saiu = true
	print("rede: oponente desconectou")
	if not partida.terminou:
		partida.jogadores[local_idx].avisar("O oponente saiu da partida.", Color("#ffd870"))
		partida.vitoria_por_abandono(partida.jogadores[local_idx].time)


func sair() -> void:
	_enviar(["sair"])
	fechar()


static func fechar() -> void:
	var mp := (Engine.get_main_loop() as SceneTree).get_multiplayer()
	if mp.multiplayer_peer:
		mp.multiplayer_peer.close()
		mp.multiplayer_peer = null
