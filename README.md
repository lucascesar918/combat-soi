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
chefes necessários para o encerramento. NULL consta nessa lista e ainda não está
implementado como encontro; por isso, derrotar apenas os quatro chefes atuais não
aciona uma vitória final fictícia. Quando NULL for implementado, sua conclusão
habilitará a sequência de recuperação e a tela final.