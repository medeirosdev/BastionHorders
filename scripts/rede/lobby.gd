class_name Lobby
extends Node
## Antes da partida online: o anfitrião abre a porta, o convidado conecta pelo
## IP, os dois trocam facção e versão e o anfitrião manda a configuração da
## partida (mapa, semente, tamanho). Aí os dois carregam a partida juntos.

signal status(texto: String, erro: bool)
signal comecar(cfg: Dictionary)

const VERSAO := "bastion-0.9"

var anfitriao := false
var faccao := "humanos"
var cfg_base: Dictionary = {}   # do anfitrião: mapa, semente, tamanho
var qualidade := "media"
var perfil: Dictionary = {}     # cor, estandarte e nome deste jogador
var _peer: ENetMultiplayerPeer


func _ready() -> void:
	multiplayer.peer_connected.connect(_ao_entrar_alguem)
	multiplayer.connected_to_server.connect(_ao_conectar)
	multiplayer.connection_failed.connect(func() -> void: _falhou("Não foi possível conectar. Confira o IP e se o anfitrião está esperando."))
	multiplayer.server_disconnected.connect(func() -> void: _falhou("O anfitrião fechou a sala."))
	multiplayer.peer_disconnected.connect(func(_id: int) -> void:
		if anfitriao:
			status.emit("O convidado saiu. Aguardando outro…", true))
	multiplayer.peer_packet.connect(_ao_pacote)


func hospedar(porta: int) -> void:
	cancelar()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(porta, 1)
	if err != OK:
		_falhou("Não deu para abrir a porta %d (já está em uso?)." % porta)
		return
	multiplayer.multiplayer_peer = _peer
	anfitriao = true
	status.emit("Sala aberta na porta %d. Passe seu IP ao amigo: %s" % [porta, ips()], false)


func entrar(ip: String, porta: int) -> void:
	cancelar()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(ip.strip_edges(), porta)
	if err != OK:
		_falhou("Endereço inválido.")
		return
	multiplayer.multiplayer_peer = _peer
	anfitriao = false
	status.emit("Conectando a %s:%d…" % [ip, porta], false)


func cancelar() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	_peer = null


static func ips() -> String:
	var r: Array = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			r.append(a)
	return ", ".join(r) if not r.is_empty() else "(sem rede local)"


func _ao_entrar_alguem(_id: int) -> void:
	if anfitriao:
		status.emit("Oponente conectado! Combinando a partida…", false)


func _ao_conectar() -> void:
	status.emit("Conectado. Esperando o anfitrião…", false)
	_enviar(["ola", faccao, VERSAO, perfil])


func _ao_pacote(_id: int, bytes: PackedByteArray) -> void:
	var m = bytes_to_var(bytes)
	if not m is Array or (m as Array).is_empty():
		return
	match String(m[0]):
		"ola":
			if not anfitriao:
				return
			if String(m[2]) != VERSAO:
				_enviar(["recusa", "Versões diferentes do jogo (%s x %s)." % [VERSAO, m[2]]])
				status.emit("O convidado tem outra versão do jogo.", true)
				return
			var cfg := cfg_base.duplicate(true)
			cfg["modo"] = "1v1"
			cfg["slots"] = [
				{"tipo": "humano", "dispositivo": -1, "faccao": faccao, "dificuldade": 1},
				{"tipo": "humano", "dispositivo": -1, "faccao": String(m[1]), "dificuldade": 1},
			]
			if not perfil.is_empty():
				cfg["slots"][0]["perfil"] = perfil
			if m.size() > 3 and m[3] is Dictionary and not (m[3] as Dictionary).is_empty():
				cfg["slots"][1]["perfil"] = m[3]
			_enviar(["config", cfg])
			var meu := cfg.duplicate(true)
			meu["rede"] = {"local": 0, "ia": cfg_base.get("rede_ia", false)}
			meu["qualidade"] = qualidade
			comecar.emit(meu)
		"config":
			var cfg2: Dictionary = m[1]
			cfg2["rede"] = {"local": 1, "ia": cfg_base.get("rede_ia", false)}
			cfg2["qualidade"] = qualidade
			comecar.emit(cfg2)
		"recusa":
			_falhou(String(m[1]))


func _enviar(m: Array) -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.send_bytes(var_to_bytes(m), 0, MultiplayerPeer.TRANSFER_MODE_RELIABLE)


func _falhou(txt: String) -> void:
	cancelar()
	status.emit(txt, true)
