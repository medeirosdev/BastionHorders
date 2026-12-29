<div align="center">

# ⚔️ BASTION HORDERS

**RTS de hordas em voxel: muralhas, torres, cinco facções e batalhas em tela dividida ou online.**

![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478cbf?logo=godotengine&logoColor=white)
![GDScript](https://img.shields.io/badge/GDScript-100%25-355570)
![Modos](https://img.shields.io/badge/1v1%20·%202v2%20·%20online-local%20e%20rede-e9c27a)
![Facções](https://img.shields.io/badge/fac%C3%A7%C3%B5es-5-b06aff)

<img src="docs/screenshots/menu.jpg" width="900" alt="Menu do Bastion Horders">

</div>

---

## O jogo

Cada jogador começa com uma fortaleza e alguns coletores. Você junta ouro, levanta
muralhas, torres e quartéis, e manda hordas contra a base do inimigo. Ganha quem
derrubar todas as estruturas do outro lado.

O foco é **defesa de verdade**: muros que evoluem, fossos com ponte levadiça, óleo
fervente, armadilhas escondidas e torres com dois ramos de melhoria. Do outro
lado, sapadores cavam sob a muralha, heróis abrem caminho e cada facção tem um
poder global capaz de virar a luta.

<table>
<tr>
<td><img src="docs/screenshots/defesas.jpg" alt="Defesas"></td>
<td><img src="docs/screenshots/unidades_novas.jpg" alt="Unidades"></td>
</tr>
<tr>
<td align="center"><sub>Fosso, muralhas reforçadas, caldeirões e torres melhoradas</sub></td>
<td align="center"><sub>Cavalaria, voadores, sapadores, heróis e veteranos</sub></td>
</tr>
<tr>
<td><img src="docs/screenshots/noite_e_chuva.jpg" alt="Noite e chuva"></td>
<td><img src="docs/screenshots/economia.jpg" alt="Economia"></td>
</tr>
<tr>
<td align="center"><sub>Ciclo de dia e noite, chuva, neve e tempestade</sub></td>
<td align="center"><sub>Casas com moradores, extrator com canos de ouro e caravana</sub></td>
</tr>
</table>

## Facções

| | Facção | Estilo | Bônus |
|---|---|---|---|
| 🛡️ | **Humanos** | Equilibrados e teimosos | Barreiras e torres com +35% de vida · construção 20% mais rápida |
| 💣 | **Goblins** | Baratos, rápidos e muitos | Treinam 25% mais rápido · mais população por fazenda |
| ❄️ | **Mágicos** | Poucos e poderosos | Estruturas se regeneram · torres com +1,5 de alcance |
| ☄️ | **Corrompidos** | Filhos do meteoro | Roubam vida · inimigos mortos podem voltar como Ecos |
| 🌊 | **Afogados** | O que o pântano engoliu | Curam-se fora de combate · todo ataque deixa o inimigo lento |

Cada facção tem 11 unidades: coletor, básica, à distância, pesada, especial, cerco,
batedor, cavalaria, voadora, sapador e **herói**. Também tem uma torre exclusiva e um
**poder global** (tecla `T`):

| Facção | Torre exclusiva | Poder global |
|---|---|---|
| Humanos | Torre do Sino (protege quem está perto) | Convocar Milícia |
| Goblins | Torre de Bombas | Exército de Sucata |
| Mágicos | Obelisco | Grande Nevasca |
| Corrompidos | Totem Devorador (drena vida) | Chuva de Meteoros |
| Afogados | Poço de Lodo (atola o inimigo) | Maré Alta |

## O que tem dentro

**Defesa e muralhas**
- Paliçada → Muralha → Muralha Reforçada. Os muros evoluem no lugar, e dá para arrastar uma linha inteira de uma vez.
- Fosso que vira água de verdade, ponte levadiça que você levanta e abaixa, portões que só abrem para os seus.
- Caldeirão de óleo fervente em cima da muralha.
- Armadilhas escondidas (fosso de estacas, mina terrestre) que o inimigo só vê quando pisa nelas ou quando um batedor as encontra.
- Oito torres comuns mais uma exclusiva de cada facção, todas com **dois ramos** de melhoria à escolha.
- Guarnição: arqueiros sobem em torres e muros e ganham alcance.

**Economia**
- Minas que se esgotam, com aviso quando estão acabando.
- Casas de moradores que tomam café, leem, conversam, brincam, têm filhos e pagam imposto.
- Extrator de ouro ligado ao depósito por **canos**. O inimigo pode cortar os canos.
- Caravanas que rendem mais quanto mais longe viajam e que podem ser saqueadas.
- Relíquias no mapa (ouro, visão, velocidade), capturadas por quem ficar perto delas.

**Exército**
- Heróis com 3 habilidades (`U` `I` `O`) que ficam mais fortes a cada nível.
- Veteranos ganham estrelas por abates (+10% de vida e de dano por estrela).
- Formações (`K`): **linha** (+dano), **cunha** (+velocidade) e **quadrado** (aguenta mais dano).
- Cavalaria com investida, voadores que passam por cima dos muros e sapadores que derrubam trechos de muralha.

**Mundo**
- Seis tipos de mapa (vale, rio das pontes, planaltos, passo nevado, cânion, arquipélago) em três tamanhos.
- Névoa de guerra: o inimigo só aparece quando entra no seu campo de visão.
- Dia e noite (de noite a visão encolhe e as torres acendem tochas) e clima com efeito no jogo:
  - chuva tira força das flechas;
  - neve deixa todos mais lentos;
  - na tempestade caem raios.
- Acampamentos neutros guardam as minas de expansão e dão ouro a quem os limpa.
- **Pontes destrutíveis**: derrube a ponte (tecla `R` + clique) com o inimigo em cima. Qualquer lado pode reconstruir.

## Modos de jogo

- **1 contra 1** e **2 contra 2**, contra a IA (fácil, normal ou difícil) ou contra amigos no mesmo computador. Cada jogador humano ganha um pedaço da tela, com teclado e mouse ou controle.
- **Online 1 contra 1**, contra um amigo em outro computador (detalhes abaixo).

### Como jogar online

1. Os dois abrem o jogo e escolhem **Online 1 contra 1** no menu.
2. Quem vai hospedar escolhe o mapa e clica em **Hospedar partida**. O jogo mostra o IP.
3. O outro digita esse IP e clica em **Entrar**.

Na mesma rede local funciona direto. Pela internet, o anfitrião precisa liberar a
porta **7777 (UDP)** no roteador, ou os dois podem usar uma VPN de jogos (Radmin, ZeroTier, Tailscale…).

> A partida online usa *lockstep* determinístico: as duas máquinas rodam a mesma
> simulação em passo fixo e trocam só as ordens dos jogadores. Um resumo do estado
> é comparado a cada segundo para detectar dessincronia.

## Controles

| Teclado e mouse | Ação |
|---|---|
| `W` `A` `S` `D` / setas, botão do meio arrastando | Mover a câmera |
| Roda do mouse · `Ctrl` + botão do meio | Zoom · girar a câmera |
| Clique / arrastar | Selecionar (clique duplo seleciona todos do mesmo tipo na tela) |
| Botão direito | Mover, atacar, coletar, entrar na torre |
| `R` + clique | Atacar-mover (e atacar pontes) |
| `F` · `G` · `Delete` | Parar · esvaziar guarnição · demolir |
| `Z` `X` `C` `V` `B` `N` `M` `,` `.` | Itens da aba atual (`Tab` / `F1`–`F4` trocam a aba) |
| `U` `I` `O` | Ações da seleção: habilidades do herói, evoluir muro, ramos de torre… |
| `T` · `K` | Poder da facção · trocar formação |
| `Q` · `E` · `Espaço` | Todo o exército · coletores parados · voltar à base |
| `Ctrl` + `1`–`9` / `1`–`9` | Salvar / chamar grupo |
| `Esc` | Pausa (cancela o modo atual) |

**Controle:** `A` seleciona, `X` dá a ordem, `Y` compra o item, `LB`/`RB` trocam a aba,
`LT` + direcional usa as ações e o poder, `RT` seleciona o exército e `Start` pausa.

## Rodando o projeto

1. Instale o [Godot 4.8](https://godotengine.org/download).
2. Clone o repositório e abra a pasta no Godot (ou rode `godot --path .`).
3. Aperte `F5`.

Para testes automáticos, `tools/teste.sh` abre o jogo sem som e em segundo plano.
Por exemplo, uma partida acelerada só entre IAs que salva uma captura:

```bash
tools/teste.sh --resolution 1280x720 -- --auto --mapa=rio --velocidade=8 --tempo=90 \
  --captura=capturas_teste/teste.png --log
```

Para testar a rede em uma só máquina, abra duas instâncias da cena de teste. Nela a
IA joga por cada lado, e as ordens passam pela rede:

```bash
CENA=res://tools/rede_teste.tscn tools/teste.sh -- --papel=host    --rede_ia --log
CENA=res://tools/rede_teste.tscn tools/teste.sh -- --papel=cliente --rede_ia --log
```

## Estrutura

```
scenes/          menu e cena da partida
scripts/
  dados/         unidades, estruturas, facções, habilidades e poderes (tudo em dados.gd)
  partida/       laço da partida em passo fixo, comandos, habilidades
  entidades/     unidade, estrutura, projétil, mina, civis, efeitos
  jogador/       jogador, interface (área de tela), IA
  mundo/         mapa em voxel, navegação, névoa, ambiente (dia/noite/clima), relíquias, pontes
  rede/          lobby e lockstep online
  voxel/         modelos em voxel, montados em código, e o esqueleto animado
assets/          shaders (água, névoa, barra de vida), fontes e sons
docs/            pesquisa de referência e capturas de tela
tools/           scripts de teste
```

Todos os modelos são montados em código, voxel por voxel, sem arquivos 3D externos.

---

<div align="center">
<sub>Feito com Godot por Medeiros.</sub>
</div>
