# FCTarc13 — Combat SOI

Projeto de RPG educacional feito em Godot 4. O jogador recupera os subsistemas da
instalação respondendo às questões de cada chefe.

## Controles

- **Hub:** WASD ou setas para mover; E ou Enter para acessar o totem disponível.
- **Combate:** 1–4 selecionam uma resposta; Enter confirma. Enter também avança o
  feedback e ativa a opção de continuação quando a batalha termina. O mouse continua
  disponível.

## Combate e progresso

Vitórias perfeitas dispensam a rolagem e liberam a conquista correspondente. Com
60% ou mais de acertos, uma vitória não perfeita permite uma rolagem única de D20:

`resultado necessário = clamp(4 + ceil(erros / questões × 12), 1, 20)`

O progresso, as respostas acumuladas e as conquistas são salvos em
`user://progress.json`.

A lista `REQUIRED_BOSSES` em `combat-soi/scripts/game_progress.gd` centraliza os
chefes necessários para o encerramento (`ARCHIVIST`, `OVERSEER`, `THE FRAGMENTER` e
`IRONCLAD`). Ao derrotar todos eles, a sequência de recuperação e a tela final são
habilitadas no relatório pós-combate e também pelo terminal central do Hub.
