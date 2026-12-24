# Arquitetura

## O caminho de um arquivo

```
jogo/src/Server/Main.clp
   │
   ▼  front-end da CL++ (lexer, parser, checker)        ← repositório CLpp
   │     + regras do alvo Roblox (src/target)           ← Cluaupp
   │     + tipos da API (declarations/roblox.d.clp)     ← Cluaupp
   ▼
árvore checada
   │
   ▼  src/emit  → texto Luau
   ▼  src/utils → arquivos .luau, nos lugares que o default.project.json diz
   ▼
Rojo → Roblox Studio
```

## Quem faz o quê

| Repositório | Responsável por |
| --- | --- |
| **CLpp** | a linguagem: lexer, parser, checker, LSP, extensão do VS Code |
| **Cluaupp** | o Roblox: regras do alvo, tipos da API, gerador de Luau, projeto e Rojo, remotes (Flare), libs |

O Cluaupp nunca copia o parser ou o checker: usa os da CL++ (decisão D1).
Uma mudança de sintaxe acontece uma vez, no CLpp, e o Cluaupp recebe.

## Por que em CL++

- Reaproveita o front-end que já existe e é testado.
- Um compilador de verdade escrito em CL++ é a prova da linguagem; o que
  faltar nela aparece no caminho e é corrigido lá.
- Vira um executável só (`clpp-boot build --exe`), sem Node.

## Regras entre as pastas

- `emit/` recebe árvore e devolve texto; não toca em arquivos.
- `utils/` cuida de arquivos e do Rojo; não gera Luau.
- `api/` só roda quando a versão da API muda; o resultado fica em
  `declarations/`, versionado.
- `target/` só acrescenta regras ao checker; não muda a linguagem.

## Documentos que definem a saída

- `sintaxe.md`: cada recurso da CL++ e da API do Roblox, e o Luau que gera.
- `saida-luau.md`: como o Luau gerado é organizado e formatado.
- `src/README.md`: a árvore de `src/`, que segue a do Cluaupp antigo, com o
  destino de cada arquivo antigo.
