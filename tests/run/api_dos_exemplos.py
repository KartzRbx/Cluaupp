"""Grava api/fixtures/exemplos.api: o pedaço da API da Roblox que os jogos de
examples/ e as libs usam, para a suíte montar cada um sem baixar a lista inteira.

  python tests/run/api_dos_exemplos.py     (depois de um `cluaupp api`)
"""
import glob, os, re

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
text = ""
for kind in ("clp", "flare"):
    for path in glob.glob(os.path.join(ROOT, "examples", "*", "src", "**", "*." + kind), recursive=True):
        text += open(path, encoding="utf-8").read() + "\n"
# As libs são compiladas junto com o jogo que as usa.
for path in glob.glob(os.path.join(ROOT, "libs", "**", "*.clp"), recursive=True):
    text += open(path, encoding="utf-8").read() + "\n"
words = set(re.findall(r"\w+", text))

blocks, order = {}, []
for line in open(os.path.join(ROOT, "api", "dump", "roblox.api"), encoding="utf-8").read().split("\n"):
    head = line.split(" ")
    if head[0] in ("class", "enum"):
        order.append(line)
        blocks[line] = []
    elif line:
        blocks[order[-1]].append(line)

classes = {h.split(" ")[1]: h for h in order if h.startswith("class ")}
enums = {h.split(" ")[1]: h for h in order if h.startswith("enum ")}
known = {name: [m for m in blocks[classes[name]] if m.split(" ")[1] in words] for name in classes}
wanted, queue = set(), [name for name in classes if name in words] + ["DataModel", "Workspace"]
while queue:
    name = queue.pop()
    if name in wanted or name not in classes:
        continue
    wanted.add(name)
    queue.append(classes[name].split(" ")[2])
    # Os tipos que os membros usados citam: PrimaryPart é um BasePart.
    queue += re.findall(r"\w+", " ".join(" ".join(m.split(" ")[2:]) for m in known[name]))

used = " ".join(m for name in wanted for m in known[name]) + text
out = []
for name in classes:
    if name in wanted:
        out += [classes[name]] + known[name]
for name in enums:
    if name in words or "Enum." + name in used:
        head = enums[name].split(" ")
        out.append(" ".join(head[:2] + [item for item in head[2:] if item in words]))
target = os.path.join(ROOT, "api", "fixtures", "exemplos.api")
open(target, "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
print(f"{len(out)} linhas em api/fixtures/exemplos.api")
