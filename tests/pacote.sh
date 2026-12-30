#!/usr/bin/env bash
# Monta o pacote e usa o executável de outra pasta, sem as variáveis da CL++.
#
#     bash tests/pacote.sh <clpp-boot> <pasta std da CL++> <saída>
#
# A lista de classes que fica no pacote é a pequena dos testes: a release roda
# `cluaupp api` depois.
set -euo pipefail
boot=$1 std=$2 out=$3

"$boot" --no-check tools/pacote.clp "$boot" "$std" "$out"
[ -d "$out/bin" ] || { echo "o pacote não foi montado em $out"; exit 1; }
out=$(cd "$out" && pwd)
cluaupp="$out/cluaupp"
[ -f "$cluaupp.cmd" ] && cluaupp="$cluaupp.cmd"

games=$(mktemp -d)
trap 'rm -rf "$games"' EXIT
cp api/fixtures/mini.json "$games"
cd "$games"
unset CLPP_STD CLUAUPP_HOME
"$cluaupp" version
"$cluaupp" api mini.json
"$cluaupp" init jogo
"$cluaupp" build jogo
"$cluaupp" check jogo/src
(cd jogo && "$cluaupp" check)
# De outra pasta: com o caminho inteiro e com `..`.
mkdir outra
(cd outra && "$cluaupp" check "$(cd ../jogo && (pwd -W 2>/dev/null || pwd))" && "$cluaupp" check ../jogo)
test -f jogo/out/server/Main.server.luau
if "$cluaupp" check nada.clp; then
    echo "um arquivo que não existe devia dar erro"
    exit 1
fi
echo "pacote ok"
