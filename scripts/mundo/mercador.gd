class_name Mercador
extends Entidade
## Mercador viajante (evento): para no meio do mapa por um tempo e vende para
## quem tiver uma tropa por perto. Cada jogador compra cada item uma vez.
## Neutro e intocável: ninguém ataca nem é atacado por ele.

const RAIO := 8.0
const DURACAO := 120.0
const ITENS := {
	"mercenarios": {"nome": "Mercenários", "custo": 220,
		"desc": "Três guerreiros de aluguel aparecem aqui e lutam por você (não ocupam população)."},
	"elixir": {"nome": "Elixir de Guerra", "custo": 160,
		"desc": "Cura todo o seu exército e dá +25% de dano por 40 s."},
	"pergaminho": {"nome": "Pergaminho Antigo", "custo": 180,
		"desc": "Recarrega na hora o poder da sua facção."},
}
const ORDEM := ["mercenarios", "elixir", "pergaminho"]

var restante := DURACAO
var compras: Dictionary = {}  # "idx|item" -> true
var _rig: RigVoxel
var _rotulo: Label3D


func configurar(p: Partida, pos: Vector3) -> void:
	partida = p
	tipo = "mercador"
	time = -1
	hp = 1.0
	hp_max = 1.0
	raio = 0.7
	altura_alvo = 1.0
	position = Vector3(pos.x, Mapa.altura_em(pos), pos.z)
	_rig = ModelosRTS.rig_unidade("mercador", Color("#d4a94a"))
	_rig.scale = Vector3.ONE * 1.25
	add_child(_rig)
	add_child(Efeitos.criar_anel(RAIO * 2.0, Color("#ffd870"), 0.28, 1))
	var tenda := MeshInstance3D.new()
	tenda.mesh = ModelosRTS.malha("tenda_mercador")
	tenda.position = Vector3(-1.6, 0, -0.6)
	add_child(tenda)
	_rotulo = Label3D.new()
	_rotulo.text = "Mercador viajante"
	_rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rotulo.no_depth_test = true
	_rotulo.font_size = 40
	_rotulo.pixel_size = 0.008
	_rotulo.outline_size = 10
	_rotulo.modulate = Color("#ffe6a0")
	_rotulo.position = Vector3(0, 2.6, 0)
	add_child(_rotulo)


func inimigo_de(_t: int) -> bool:
	return false


func receber_dano(_q: float, _t: String, _a: Entidade = null) -> float:
	return 0.0


func passo(dt: float) -> void:
	restante -= dt
	if _rotulo:
		_rotulo.text = "Mercador viajante · %d:%02d" % [maxi(0, int(restante)) / 60, maxi(0, int(restante)) % 60]


## "" se o jogador pode comprar o item agora; senão, o motivo.
func motivo_nao_comprar(j: Jogador, item: String) -> String:
	if not ITENS.has(item) or restante <= 0.0:
		return "O mercador já foi embora"
	if compras.has("%d|%s" % [j.idx, item]):
		return "Você já comprou isso dele"
	var perto := false
	for u: Unidade in j.unidades:
		if u.vivo and u.a_bordo == null and u.global_position.distance_to(global_position) <= RAIO:
			perto = true
			break
	if not perto:
		return "Leve uma tropa sua até o mercador"
	if j.ouro < int(ITENS[item]["custo"]):
		return "Ouro insuficiente"
	return ""


func comprar(j: Jogador, item: String) -> String:
	var motivo := motivo_nao_comprar(j, item)
	if motivo != "":
		return motivo
	j.gastar(int(ITENS[item]["custo"]))
	compras["%d|%s" % [j.idx, item]] = true
	match item:
		"mercenarios":
			var tipos := ["bandido", "bandido", "atirador_sombra"]
			for k in tipos.size():
				var ang := TAU * k / tipos.size()
				var c := partida.mapa.livre_mais_proxima(Mapa.celula_de(global_position + Vector3(cos(ang), 0, sin(ang)) * 1.8), j.time, 6)
				var u := partida.criar_unidade(tipos[k], j, Mapa.centro_celula(c))
				u.set_meta("invocado", true)
				u.parar()
				Efeitos.brilho_cura(partida, u.global_position, Color("#ffd870"))
		"elixir":
			for u: Unidade in j.unidades:
				if u.vivo and not u.eh_coletor():
					u.curar(u.hp_max)
					u.aplicar_bonus("furia", 0.25, 40.0)
					if partida.visivel_para_humanos(u.global_position):
						Efeitos.brilho_cura(partida, u.global_position, Color("#ff9a4a"))
		"pergaminho":
			j.t_poder = 0.0
	j.avisar("Comprado do mercador: %s." % ITENS[item]["nome"], Color("#ffd870"))
	partida.tocar_som("moeda", global_position, -4.0)
	partida.estatisticas.marcar(j, "mercador")
	return ""
