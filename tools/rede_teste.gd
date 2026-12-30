extends Node
## Teste da rede sem menu: duas instâncias, uma com --papel=host e outra com
## --papel=cliente, conectam em 127.0.0.1 e começam a partida. Com --rede_ia a
## IA joga pelo jogador local (os comandos vão pela rede como os de uma pessoa).

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var lobby := Lobby.new()
	add_child(lobby)
	lobby.faccao = args.get("faccao", "humanos")
	lobby.qualidade = "baixa"
	lobby.cfg_base = {"semente": int(args.get("semente", "11")), "mapa": args.get("mapa", "rio"),
		"tamanho": args.get("tamanho", "normal"), "rede_ia": args.has("rede_ia"), "nevoa": not args.has("sem_nevoa"),
		"regra": args.get("regra", "conquista")}
	lobby.status.connect(func(t: String, _e: bool) -> void: print("lobby: ", t))
	lobby.comecar.connect(func(cfg: Dictionary) -> void:
		Partida.config = cfg
		get_tree().change_scene_to_file("res://scenes/partida/partida.tscn"))
	if args.get("papel", "host") == "host":
		lobby.hospedar(Rede.PORTA)
	else:
		await get_tree().create_timer(1.5).timeout
		lobby.entrar("127.0.0.1", Rede.PORTA)
