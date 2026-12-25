"""Junta os módulos de um jogo gerado com o mundo.luau, num arquivo só."""
import os, re


def assemble(folder, ending=None):
    """`ending`: outro jogo no lugar da parte final do mundo.luau."""
    here = os.path.dirname(os.path.abspath(__file__))
    places = {"include": "ReplicatedStorage/Cluaupp", "shared": "ReplicatedStorage/Shared", "server": "Server", "client": "Client"}
    parts = []
    for base, _, files in os.walk(os.path.join(folder, "out")):
        for file in sorted(files):
            if not file.endswith(".luau"):
                continue
            place = places[os.path.relpath(base, os.path.join(folder, "out")).replace("\\", "/")]
            text = open(os.path.join(base, file), encoding="utf-8").read()
            # `export` só existe na raiz de um arquivo; o teste é sobre rodar.
            text = re.sub(r"^export type", "type", text, flags=re.M)
            name = file.split(".")[0]
            head = f'MODULES["{place}/{name}"] = function(game, script, require, Instance, typeof, task, Vector3, os, print, warn): any'
            parts.append(f"{head}\n{text}\nend\n")
    world = open(os.path.join(here, "mundo.luau"), encoding="utf-8").read()
    if ending:
        world = world.split("----- O jogo -----")[0] + open(ending, encoding="utf-8").read()
    return world.replace("--MODULES--", "\n".join(parts))
