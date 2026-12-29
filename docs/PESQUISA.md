# Pesquisa: 8-Bit Hordes

> Documento de referência para o nosso jogo de estratégia em tempo real (RTS) no mesmo estilo.
> O objetivo é entender **o gênero e as mecânicas**, não copiar o jogo. Nomes, unidades e arte do nosso projeto devem ser originais.

---

## 1. Visão geral

| Item | Detalhe |
|---|---|
| **Gênero** | RTS clássico (estilo *Command & Conquer* / *Warcraft*) |
| **Desenvolvedora / Publicadora** | Petroglyph Games (ex-membros da Westwood, criadores de C&C) |
| **Lançamento** | 12 de agosto de 2016 (PC, Steam/GOG); depois PS4 e Xbox One |
| **Engine** | A mesma de *8-Bit Armies* (abril de 2016); é praticamente uma "reskin" medieval-fantasia dele |
| **Visual** | Voxel (cubinhos 3D) "8-bit", câmera isométrica, terreno parcialmente destrutível |
| **Trilha** | Frank Klepacki (compositor de C&C) |
| **Preço na época** | US$ 15 |
| **Recepção** | Mista a positiva (GameStar 6.8, 4Players 6.7; Steam "Muito positivas", ~81%). Elogios: RTS clássico, simples e rápido. Críticas: pouca variedade, IA desbalanceada, pathfinding ruim |

**Proposta:** um RTS **simples e acessível** ("fácil de aprender para jogadores de qualquer nível"), com partidas rápidas, foco em montar uma **horda enorme** e esmagar o inimigo. Tem pouca microgestão e um único recurso.

---

## 2. Loop principal de jogo

```
Coletar ouro → Construir/expandir base → Construir fazendas (aumenta população)
      ↑                                              ↓
  Destruir inimigo  ←  Atacar com a horda  ←  Treinar exército
```

1. A partida começa com o **castelo (QG)** já construído e algumas unidades.
2. **Carrinhos de mina** (harvesters) levam ouro das minas até o castelo.
3. O jogador constrói **quartel** → treina tropas → desbloqueia prédios mais avançados (árvore tecnológica linear).
4. **Fazendas** sustentam o exército (upkeep / limite de população).
5. O jogador monta uma horda grande e destrói o inimigo. Rush costuma funcionar bem.

---

## 3. Facções

São duas facções que jogam de forma **muito parecida**. Mudam principalmente o visual e o nome das unidades e prédios (design "espelhado").

### 3.1 Lightbringers ("bons"): humanos, anões e elfos
Visual azul/branco, castelo de pedra, cristais azuis (ver `image copy 2.png`).

**Unidades conhecidas:**
| Unidade | Papel (provável) | Notas |
|---|---|---|
| Harvester (carrinho) | Coletor de ouro | Leva ouro das minas ao castelo |
| Pikeman | Infantaria corpo a corpo básica | Custo 60 (era 80), HP 95; ataque em arco de 90° (dano em área à frente) |
| Ranger | Arqueiro de longo alcance | Alcance ~750 contra terra e ~850 contra ar |
| Sorceress | Maga de longo alcance (anti-ar?) | Equivale à "infantaria de foguete" do 8-Bit Armies |
| Paladin | Infantaria pesada | |
| Sapper | Anão demolidor | Bom contra prédios |
| Treant | Árvore que funciona como artilharia | Dano em área, alcance 600-700 |
| Ballista | Cerco | Lenta, longo alcance |
| Water Elemental | Unidade avançada | |
| Air Elemental | Unidade aérea | Custo 130, 13 s |
| Phoenix | Aérea | Renasce com 75% de HP |

**Prédios conhecidos:** Castle (QG) · Farm · War Council · Arrow Tower (defesa) · Sorcerer's Tower · Fortress · Spire (produz unidades aéreas; $500, 20 s, exige Fortress) · Aerie · Hunting Lodge · Sacred Spear (provável superarma).

### 3.2 Deathsworn ("maus"): orcs sombrios e mortos-vivos
Visual vermelho, balões, dragões (ver `image.png`).

**Unidades conhecidas:**
| Unidade | Papel (provável) | Notas |
|---|---|---|
| Harvester | Coletor | |
| Warrior (machadeiro) | Infantaria corpo a corpo básica | Fraco sozinho, forte em massa |
| Archer | Longo alcance | Começa a partida com 2 Archers + 1 Warrior |
| Rogue | Corpo a corpo | **Pode ficar invisível** |
| Arbalist | Besteiro | 12 s de construção |
| Catapult | Cerco | HP 200 |
| Cyclops | Unidade pesada / "herói" | Muito forte, ataque de clava com dano em área (raio 75). Lidera a 1ª missão da campanha |
| Dragon | Aérea | Custo 230, 18 s. Sopro de fogo contra terra, bola de fogo com queimadura contra ar |
| Balloon | Aérea | Visíveis no screenshot vermelho |
| Shaman | Mago, ataques separados contra terra e ar | |
| Wraith | **Curandeiro** | Aura de cura com raio 300, acumula até 3 |

**Prédios conhecidos:** Barracks · Watchtower (defesa) · Farm · equivalentes ao lado Lightbringer.

> ⚠️ As listas completas com custos não puderam ser verificadas: os wikis (Fandom/NamuWiki) bloquearam o acesso. Os números acima vêm de notas de patch e podem ter mudado depois.

---

## 4. Economia

- **Um único recurso: ouro.** Isso simplifica muito o jogo em relação a Warcraft (ouro + madeira).
- **Minas de ouro indestrutíveis** ficam espalhadas pelo mapa.
- **Harvesters/carrinhos** levam o ouro até o castelo (no 8-Bit Armies eram caminhões e refinarias).
  - Se o prédio de entrega for destruído, o harvester procura outro sozinho.
  - Existe um sistema de "marcação" da mina (20 s) para aliados não roubarem os nós uns dos outros.
  - Veículos podem esmagar infantaria (opção configurável em skirmish).
- **Fazendas = população.** Cada fazenda aumenta o limite do exército, então elas precisam ser construídas rápido para ter uma horda grande.
- **Produção paralela:** quanto **mais prédios iguais** o jogador tem (ex.: 3 quartéis), **mais rápido** treina as unidades daquele tipo. É uma mecânica herdada de C&C.
- No screenshot (`image copy.png`) o dinheiro aparece como `$6,571` no topo da barra lateral.

---

## 5. Construção de base

- **Construção a partir do menu lateral** (estilo C&C): o jogador clica no ícone, o prédio fica pronto e é posicionado como um "fantasma" **perto do QG/base** (há um raio de construção).
- **Árvore tecnológica linear:** Castelo → Quartel → prédios intermediários → Fortaleza → aéreos/avançados → superarma.
- **Upgrade do QG** (tem atalho de teclado próprio), que desbloqueia o próximo nível de tecnologia.
- **Torres de defesa** (Arrow Tower / Watchtower): custo ~300, 18-20 s, HP ~350.
- **Superarmas:** prédio caro (1500 de ouro) com contagem regressiva e um ataque devastador.
- **Ícones da barra lateral** (screenshot): `$` (vender prédio) e chave inglesa (consertar), como em C&C.

---

## 6. Combate

- **Pedra-papel-tesoura por tipo de dano e armadura** (ex.: Piercing, Heavy, Neutral).
- Unidades **terrestres vs aéreas**: várias unidades têm ataques separados para terra e ar, com alcance e dano diferentes.
- **Dano em área (AoE)** em artilharia, catapultas, treants e no cyclops.
- **Habilidades especiais simples e passivas:** invisibilidade (Rogue), aura de cura (Wraith), renascimento (Phoenix), queimadura (Dragon).
- **Terreno destrutível:** árvores e casas neutras podem ser destruídas e esmagadas.
- **Grupos de controle:** no console, as unidades se dividem em 3 grupos, e apertar o botão de novo adiciona unidades ao grupo. No PC, seleção RTS normal.

**Escala dos números (referência para balanceamento):**
| Atributo | Faixa típica |
|---|---|
| Custo de unidade | 60 (básica) a 250 (aérea pesada) |
| Tempo de treino | 10 a 20 s |
| HP de unidade | 80 a 200 |
| HP de torre | 350 a 450 |
| Dano base | 6 a 22 |
| Cooldown de ataque | 1,2 a 3,2 s |
| Alcance | 175 (melee em arco) a 900 (anti-ar) |
| Velocidade | 200 a 300 |

---

## 7. Interface (pelos screenshots)

`image copy.png` mostra o layout clássico de C&C:
```
┌──────────────────────────────────────┬────────────┐
│ MENU  ⏱ 05:07                        │ $ 6,571    │
│                                      │ [$]  [🔧]  │
│                                      │ ┌────────┐ │
│         Mapa isométrico voxel        │ │minimapa│ │
│                                      │ └────────┘ │
│                                      │ [Aba W][⚒] │
│                                      │ ┌──┬──┐    │
│                                      │ │100│80│   │ ← grade de unidades/prédios
│                                      │ │60 │90│   │   com custo
│                                      │ │120│280│  │
│                                      │ [ HERÓI ]  │
└──────────────────────────────────────┴────────────┘
```
- Barra lateral direita: dinheiro, vender/consertar, minimapa, abas (unidades / prédios) e a grade de ícones com custo e atalho de teclado (Q, W, E, R…).
- Botão de herói/especial no fim da grade.
- Relógio da partida no topo.

---

## 8. Modos de jogo

- **Campanha:** 24 missões no total (12 por facção), cada uma com 3 níveis de dificuldade (estrelas). Dificuldades maiores dão recompensas melhores.
  - Objetivos variados: destruir todos os prédios de um tipo, coletar caixas espalhadas, eliminar o inimigo.
  - A missão já começa com base e algumas unidades.
- **Co-op:** 12 missões para 2 jogadores.
- **Skirmish contra IA:** vários níveis de dificuldade.
- **Multiplayer PvP:** até 8 jogadores, 10 mapas, servidores dedicados, ranked/quickmatch.
- **Cross-play com 8-Bit Armies:** dá para jogar com as facções modernas contra as medievais.
- **Extras:** editor de mapas (Steam Workshop), replays, modo observador, "Assassination Mode" (matar o líder/Regent).

---

## 9. O que faz o jogo funcionar (pontos para o nosso design)

1. **Simplicidade:** um recurso, árvore tecnológica linear, interface de barra lateral. Dá para aprender em minutos.
2. **Horda grande:** a graça é ver dezenas de unidadezinhas voxel em massa.
3. **Partidas curtas:** rush é viável e as missões são rápidas.
4. **Estilo visual marcante e barato:** voxel low-poly é bonito e fácil de produzir.
5. **Facções espelhadas:** facilita o balanceamento (mesma estrutura, visual diferente).

**Pontos fracos para evitarmos:**
- Pathfinding ruim com muitas unidades. Precisamos investir em *flow field* / separação de unidades.
- Pouca variedade entre facções. Dar a cada facção **1 ou 2 mecânicas únicas**.
- IA que acumula unidades rápido demais (parece trapaça).

---

## 10. Escopo sugerido para o nosso protótipo (MVP)

| Sistema | MVP |
|---|---|
| Recurso | Ouro, minas e carrinhos coletores |
| População | Prédio de suprimento (fazenda) |
| Prédios | QG, quartel, fazenda, torre, prédio avançado |
| Unidades por facção | Coletor, melee, ranged, cerco, 1 pesada |
| Facções | 1 jogável + 1 IA (depois espelhar) |
| Controles | Seleção em caixa, clique direito para mover/atacar, grupos de controle |
| UI | Barra lateral com minimapa, dinheiro e grade de construção |
| Visual | Isométrico, pixel art ou voxel com paleta própria |
| Modos | Skirmish contra IA simples |

---

## Fontes

- [Wikipedia: 8-Bit Hordes](https://en.wikipedia.org/wiki/8-Bit_Hordes)
- [Wikipedia: 8-Bit Armies](https://en.wikipedia.org/wiki/8-Bit_Armies)
- [Steam: 8-Bit Hordes](https://store.steampowered.com/app/497850/8Bit_Hordes/)
- [PC Gamer: 8-Bit Hordes brings a Warcrafty spin to 8-Bit Armies](https://www.pcgamer.com/8-bit-hordes-brings-a-warcraft-y-spin-to-8-bit-armies/)
- [GamingTrend: 8-Bit Hordes review](https://gamingtrend.com/reviews/the-medieval-masses-march-8-bit-hordes-review/)
- [GOG Database: notas de patch](https://www.gogdb.org/product/1104739253/releasenotes)
- [8-Bit Armies Wiki (Fandom): Lightbringers](https://8bitarmies.fandom.com/wiki/Lightbringers) / [Deathsworn](https://8bitarmies.fandom.com/wiki/Deathsworn) (lista de unidades vista apenas em resumo de busca)
- [Steam Community: guia de jogador](https://steamcommunity.com/sharedfiles/filedetails/?id=808801060) (removido, não verificado)
- Screenshots locais: `image.png`, `image copy.png`, `image copy 2.png`
