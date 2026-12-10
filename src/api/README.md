# src/api/: a API da Roblox

Vem de `legacy/src/api/`, com os mesmos nomes.

- `sources/`: de onde a API é lida (o dump fixado em `api/dump/`, o dump
  pequeno dos testes).
- arquivos da raiz: carregar, normalizar, aplicar os overrides, validar e
  montar o modelo das classes.
- `generators/`: a partir do modelo, gera `declarations/roblox.d.clp`, o
  arquivo que o checker e o editor leem.

Etapa 3.
