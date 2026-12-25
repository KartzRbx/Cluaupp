"""Junta os módulos do projeto `promessas` com o promise.luau, num arquivo só."""
import os, re


def assemble(folder):
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(folder, "out")
    parts = []
    for base, _, files in os.walk(out):
        for file in sorted(files):
            if file.endswith(".luau"):
                name = os.path.relpath(os.path.join(base, file), out).replace("\\", "/").split(".")[0]
                text = re.sub(r"^export type", "type", open(os.path.join(base, file), encoding="utf-8").read(), flags=re.M)
                parts.append(f'MODULES["{name}"] = function(game, script, require, task, os, print, warn): any\n{text}\nend\n')
    return open(os.path.join(here, "promise.luau"), encoding="utf-8").read().replace("--MODULES--", "\n".join(parts))
