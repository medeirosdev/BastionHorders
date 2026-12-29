class_name Jogador
extends RefCounted
## Estado de um jogador: facção, ouro, população, o que ele tem em campo.

signal mensagem(texto: String, cor: Color)

var idx := 0
var time := 0
var cor := Color.WHITE
var faccao := "humanos"
var nome := ""
var humano := false
## -1 = teclado e mouse; 0.. = id do controle; -2 = IA.
var dispositivo := -2
var dificuldade := 1  # IA: 0 fácil, 1 normal, 2 difícil

var ouro := Dados.OURO_INICIAL
var ouro_coletado := 0
var pop := 0        # usada (inclui a fila de treino)
var pop_max := 0
var estruturas: Array = []
var unidades: Array = []
var eliminado := false
var mortes := 0
var abates := 0
var _t_msg_ataque := -100.0
## Bônus das relíquias capturadas.
var mult_ouro := 1.0
var mult_visao := 1.0
var mult_vel := 1.0
var _resto_ouro := 0.0
## Poder global da facção: segundos até poder usar de novo.
var t_poder := 90.0


func _init(i: int, t: int, f: String) -> void:
	idx = i
	time = t
	faccao = f
	cor = Dados.CORES[i]
	nome = Dados.NOMES_COR[i]


func pode_pagar(custo: int) -> bool:
	return ouro >= custo


func gastar(custo: int) -> bool:
	if ouro < custo:
		return false
	ouro -= custo
	return true


func receber_ouro(q: int) -> void:
	var total := float(q) * mult_ouro + _resto_ouro
	var inteiro := int(total)
	_resto_ouro = total - inteiro
	ouro += inteiro
	ouro_coletado += inteiro


## Existe uma estrutura pronta deste tipo?
func tem_predio(tipo: String) -> bool:
	if tipo == "":
		return true
	for e: Estrutura in estruturas:
		if e.tipo == tipo and e.construida and e.vivo:
			return true
	return false


func contar(tipo: String, so_prontas := false) -> int:
	var n := 0
	if Dados.eh_unidade(tipo):
		for u: Unidade in unidades:
			if u.tipo == tipo and u.vivo:
				n += 1
	else:
		for e: Estrutura in estruturas:
			if e.tipo == tipo and e.vivo and (e.construida or not so_prontas):
				n += 1
	return n


func requisito_ok(tipo: String) -> bool:
	return tem_predio(Dados.requisito(tipo))


func recalcular_pop_max() -> void:
	var total := 0
	for e: Estrutura in estruturas:
		if e.construida and e.vivo:
			var extra: int = e.info.get("pop_extra", 0)
			if e.tipo == "fazenda" and faccao == "goblins":
				extra = 10
			total += extra
	pop_max = mini(total, Dados.POP_MAXIMA)


func avisar(texto: String, c := Color("#e9dfc8")) -> void:
	mensagem.emit(texto, c)


func avisar_ataque(tempo: float) -> void:
	if tempo - _t_msg_ataque > 15.0:
		_t_msg_ataque = tempo
		avisar("Sua base está sob ataque!", Color("#ff6a4a"))
		if humano:
			Som.tocar("alerta", null, -4.0)


## Multiplicador do tempo de treino (facção).
func fator_treino() -> float:
	return 0.75 if faccao == "goblins" else 1.0


func fator_construcao() -> float:
	return 0.8 if faccao == "humanos" else 1.0


func fortaleza() -> Estrutura:
	for e: Estrutura in estruturas:
		if e.tipo == "fortaleza" and e.vivo:
			return e
	return null
