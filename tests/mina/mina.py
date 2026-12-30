"""Junta os módulos do jogo `examples/mina` com o mina.luau, num arquivo só."""
import os, re

PLACES = {"include": "ReplicatedStorage/Cluaupp", "shared": "ReplicatedStorage/Shared", "server": "ServerScriptService/Server", "client": "StarterPlayer/Client"}


def assemble(folder):
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(folder, "out")
    parts = []
    for base, _, files in os.walk(out):
        for file in sorted(files):
            if file.endswith(".luau"):
                place = PLACES[os.path.relpath(base, out).replace("\\", "/")]
                # `export` só existe na raiz de um arquivo; o teste é sobre rodar.
                text = re.sub(r"^export type", "type", open(os.path.join(base, file), encoding="utf-8").read(), flags=re.M)
                head = f'MODULES["{place}/{file.split(".")[0]}"] = function(game, script, require, Instance, typeof, task, os, print, warn): any'
                parts.append(f"{head}\n{text}\nend\n")
    return open(os.path.join(here, "mina.luau"), encoding="utf-8").read().replace("--MODULES--", "\n".join(parts))
