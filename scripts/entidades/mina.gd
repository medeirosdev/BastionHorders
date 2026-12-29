class_name Mina
extends Entidade
## Mina de ouro neutra e indestrutível (3x3 células). Esgota com o uso.

const TAM := Vector2i(3, 3)

var ouro := 2500
var ouro_inicial := 2500
var celula := Vector2i.ZERO
## Mina de meteoro (evento): rica, mas some depois de um tempo.
var meteoro := false
## Mina infinita (uma ao lado de cada base inicial): nunca esgota.
var infinita := false
var _acum_renda := 0.0
var _t_texto := 0.0
var _malha: MeshInstance3D


func configurar(p: Partida, centro_c: Vector2i, quantidade: int, de_meteoro := false) -> void:
	meteoro = de_meteoro
	partida = p
	tipo = "mina"
	time = -1
	eh_estrutura = true
	ouro = quantidade
	ouro_inicial = quantidade
	celula = centro_c - Vector2i(1, 1)
	raio = 1.5
	hp = 1.0
	hp_max = 1.0
	position = Mapa.centro_celula(centro_c)
	_malha = MeshInstance3D.new()
	_malha.mesh = ModelosRTS.malha("meteorito" if meteoro else "mina")
	add_child(_malha)
	altura_alvo = 0.8


func distancia_borda(p: Vector3) -> float:
	var minx := float(celula.x)
	var minz := float(celula.y)
	var dx := maxf(maxf(minx - p.x, 0.0), p.x - (minx + TAM.x))
	var dz := maxf(maxf(minz - p.z, 0.0), p.z - (minz + TAM.y))
	return Vector2(dx, dz).length()


func receber_dano(_q: float, _t: String, _a: Entidade = null) -> float:
	return 0.0


func tornar_infinita() -> void:
	infinita = true
	ouro = 9999
	ouro_inicial = 9999
	_malha.mesh = ModelosRTS.malha("mina_infinita")


## Renda sozinha da mina infinita: vai para o dono do depósito mais perto.
func passo_renda(dt: float) -> void:
	var dono: Jogador = null
	var melhor := Dados.RAIO_MINA_INFINITA
	for j: Jogador in partida.jogadores:
		if j.eliminado:
			continue
		for e: Estrutura in j.estruturas:
			if e.vivo and e.construida and e.info.get("deposito", false):
				var d := distancia_borda(e.global_position)
				if d < melhor:
					melhor = d
					dono = j
	if dono == null:
		return
	_acum_renda += Dados.RENDA_MINA_INFINITA / 60.0 * dt
	if _acum_renda >= 5.0:
		var q := int(_acum_renda)
		_acum_renda -= q
		dono.receber_ouro(q)
		_t_texto += float(q)
		if _t_texto >= 50.0:
			Efeitos.texto(partida, global_position + Vector3(0, 2.2, 0), "+%d" % int(_t_texto), Color("#ffe27a"), 40)
			_t_texto = 0.0


func extrair(q: int) -> int:
	if infinita:
		return q
	var tirado := mini(q, ouro)
	var antes := ouro
	ouro -= tirado
	if antes > ouro_inicial / 4 and ouro <= ouro_inicial / 4 and ouro > 0:
		partida.avisar_mina(self, false)
	elif antes > 0 and ouro <= 0:
		partida.avisar_mina(self, true)
	if ouro <= 0 and _malha.mesh != ModelosRTS.malha("mina_vazia"):
		_malha.mesh = ModelosRTS.malha("mina_vazia")
	return tirado
