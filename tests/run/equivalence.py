"""Traduz programas da CL++ para Luau, roda e compara com a saida da CL++.

  python tests/run/equivalence.py [--clpp PASTA_DA_CLPP] [--strict] [nome...]

Usa os golden da CL++ (tests/golden) e os de tests/run. Cada .clp roda em
paralelo, na propria pasta temporaria. Ferramentas: clpp-boot, clpp-vm, luau e
(com --strict) luau-lsp, no PATH ou nas variaveis CLPP_BIN, LUAU e LUAU_LSP.

Os de tests/emit comparam o texto do Luau gerado com o .luau ao lado
(--update grava de novo; confira o diff antes de commitar). Os de tests/project
geram projetos inteiros e, com --strict, passam pelo Rojo (ROJO).
"""
import argparse, concurrent.futures as cf, difflib, glob, os, re, shutil, subprocess, sys, tempfile, time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(ROOT, "tests", "flare"))
import mundo
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "libs"))
import dados, promise
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "mina"))
import mina
EXE = ".exe" if os.name == "nt" else ""

# Programas que nao fazem sentido no Roblox, com o motivo.
SKIP = {
    "ffi": "extern", "ffi_structs": "extern", "sys_machine": "@clpp.sys",
    "time_json": "Time.sleep trava o jogo", "tasks": "@clpp.tasks", "tasks_wait": "@clpp.tasks", "teste": "sem .out",
    "target_typing": "cria um def sem um campo que nao pode ser null; ver tests/run/tipos_do_alvo.clp",
}


def known(name, line):
    """Avisos que vem do proprio programa de teste, nao do gerador."""
    if "Unused" in line:
        # Nomes que o .clp declara e nao usa; o Clpp sobrando seria nosso.
        return "'Clpp'" not in line
    if "Unknown global 'game'" in line or "Unknown global 'Instance'" in line:
        return True
    # `a and x ~= "(" or b and x ~= "["`: o Luau acha que x ja e "(" no segundo.
    if name == "collections" and 'cannot be compared with "["' in line:
        return True
    # O Luau esquece o `if not player then return end` depois de `player and ...`.
    return name == "returns" and "could be nil" in line


def tool(name, env, pattern):
    if os.environ.get(env):
        return os.environ[env]
    stored = sorted(glob.glob(os.path.expanduser(pattern)))
    return stored[-1] if stored else shutil.which(name) or name


def run(cmd, timeout=240, **kw):
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout, **kw)
    except subprocess.TimeoutExpired:
        return 124, "", f"passou de {timeout} s: {os.path.basename(cmd[0])}"
    return p.returncode, p.stdout, p.stderr


def build(sources, output, cmd, cwd):
    """So compila de novo quando algum fonte mudou."""
    files = glob.glob(os.path.join(sources, "**", "*.clp"), recursive=True)
    if os.path.exists(output) and all(os.path.getmtime(f) < os.path.getmtime(output) for f in files):
        return 0, "", ""
    return run(cmd, timeout=400, cwd=cwd)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--clpp", default=os.path.join(os.path.dirname(ROOT), "CL++"))
    ap.add_argument("--strict", action="store_true")
    ap.add_argument("--keep", help="pasta onde deixar o Luau gerado")
    ap.add_argument("--update", action="store_true", help="grava os .luau de tests/emit")
    ap.add_argument("--jobs", type=int, default=max(2, (os.cpu_count() or 4) - 1), help="quantos casos ao mesmo tempo")
    ap.add_argument("-v", action="store_true")
    ap.add_argument("names", nargs="*")
    a = ap.parse_args()
    bins = os.environ.get("CLPP_BIN", os.path.join(a.clpp, "bootstrap", "target", "release"))
    boot, vm = (os.path.join(bins, n + EXE) for n in ("clpp-boot", "clpp-vm"))
    luau = tool("luau", "LUAU", "~/.rokit/tool-storage/luau-lang/luau/*/luau" + EXE)
    lsp = tool("luau-lsp", "LUAU_LSP", "~/.rokit/tool-storage/johnnymorganz/luau-lsp/*/luau-lsp" + EXE)
    work = a.keep or tempfile.mkdtemp(prefix="cluaupp-")
    os.makedirs(work, exist_ok=True)
    emitter = os.path.join(work, "emit.clpb")
    # O compilador da CL++ rodando na VM: bem mais rapido que no interpretador.
    compiler = os.path.join(work, "clpp.clpb")
    build(os.path.join(a.clpp, "src"), compiler, [boot, "--no-check", "src/clpp.clp", "src/clpp.clp", compiler], a.clpp)
    code, out, err = build(os.path.join(ROOT, "src"), emitter, [vm, compiler, "src/emit.clp", emitter], ROOT)
    if code:
        sys.exit("nao compilou o emissor:\n" + out + err)

    env = dict(os.environ, CLPP_STD=os.environ.get("CLPP_STD", os.path.join(a.clpp, "std")).replace("\\", "/"))
    cases = []
    # tests/luau liga modulos Luau: so o Cluaupp os entende.
    ours = (HERE, os.path.join(os.path.dirname(HERE), "luau"))
    for folder in (os.path.join(a.clpp, "tests", "golden"), *ours):
        for path in sorted(glob.glob(os.path.join(folder, "*.clp"))):
            name = os.path.splitext(os.path.basename(path))[0]
            if a.names and name not in a.names:
                continue
            cases.append((name, path, True))
            if folder in ours:
                # Os daqui tambem sem --checked: e o codigo que vai para o jogo.
                cases.append((name, path, False))

    # As contas dos jogos de exemplo, que nao usam a Roblox.
    for path in sorted(glob.glob(os.path.join(ROOT, "examples", "*", "tests", "*.clp"))):
        name = path.split(os.sep)[-3] + "-" + os.path.basename(path)[:-4]
        if not a.names or name in a.names:
            cases += [(name, path, True), (name, path, False)]

    # O comando de verdade, com a API pequena de api/fixtures no lugar da real.
    home = os.path.join(work, "home")
    os.makedirs(os.path.join(home, "api", "dump"), exist_ok=True)
    shutil.copytree(os.path.join(ROOT, "api", "overrides"), os.path.join(home, "api", "overrides"), dirs_exist_ok=True)
    shutil.copytree(os.path.join(ROOT, "templates"), os.path.join(home, "templates"), dirs_exist_ok=True)
    shutil.copytree(os.path.join(ROOT, "runtime"), os.path.join(home, "runtime"), dirs_exist_ok=True)
    shutil.copytree(os.path.join(ROOT, "libs"), os.path.join(home, "libs"), dirs_exist_ok=True)
    command = os.path.join(work, "cluaupp.clpb")
    code, out, err = build(os.path.join(ROOT, "src"), command, [vm, compiler, "src/cluaupp.clp", command], ROOT)
    if code:
        sys.exit("nao compilou o cluaupp:\n" + out + err)
    env["CLUAUPP_HOME"] = home.replace("\\", "/")
    index = os.path.join(home, "api", "dump", "roblox.api")
    code, out, err = run([vm, command, "api", "api/fixtures/mini.json"], cwd=ROOT, env=env)
    if code:
        sys.exit("cluaupp api falhou:\n" + out + err)
    env["CLUAUPP_API"] = ";".join([index, os.path.join(home, "api", "overrides", "types.api")]).replace("\\", "/")
    # Os tipos da Roblox para o luau-lsp (globalTypes.d.luau).
    types = os.environ.get("ROBLOX_TYPES", "")
    # So quem usa a Roblox carrega a API inteira (15 s de CPU por arquivo); para
    # os outros bastam os tipos que o Clpp.luau conhece.
    few = os.path.join(work, "poucos.d.luau")
    open(few, "w").write("".join(f"declare {n}: any\n" for n in ("Vector3", "Vector2", "CFrame", "Color3", "UDim2")))
    plain = [lsp, "analyze", "--platform=standard", "--definitions:@few=" + few]
    analyze = [lsp, "analyze", "--platform=roblox", "--definitions:@roblox=" + types]

    checks = os.path.join(os.path.dirname(HERE), "check")
    for path in sorted(glob.glob(os.path.join(checks, "*.fail.*")) + glob.glob(os.path.join(checks, "*.warn.*"))):
        name = re.split(r"\.(?:fail|warn)\.", os.path.basename(path))[0]
        if not a.names or name in a.names:
            cases.append((name, path, "check"))

    def check(name, path):
        want = {}
        for at, line in enumerate(open(path, encoding="utf-8").read().split("\n"), 1):
            for mark, level in (("<< expect: ", "error: "), ("<< warn: ", "warning: ")):
                if mark in line:
                    want[at] = (level, line.split(mark)[1].strip())
        code, out, err = run([vm, command, "check", os.path.basename(path)], cwd=checks, env=env)
        got = [l for l in out.replace("\r", "").split("\n") if l.startswith(("error: ", "warning: "))]
        notes = []
        for line in got:
            part = line.split(":", 3)
            at = int(part[2]) if len(part) > 3 and part[2].isdigit() else 0
            if at not in want or not line.startswith(want[at][0]) or want[at][1] not in line:
                notes.append("a mais: " + line)
            else:
                del want[at]
        notes += [f"faltou na linha {at}: {text}" for at, (_, text) in want.items()]
        if ".warn." in path and code:
            notes.append("um aviso não é erro")
        elif ".warn." not in path and code == 0:
            notes.append("devia sair com erro")
        return (name, "CHECK", "\n".join(notes) + err) if notes else (name, "ok", "")

    shapes = os.path.join(os.path.dirname(HERE), "emit")

    def folder_check(name, path):
        """`cluaupp check` numa pasta le todos os .clp dela."""
        code, out, err = run([vm, command, "check", "tests/api"], cwd=ROOT, env=env)
        count = len(glob.glob(os.path.join(ROOT, "tests", "api", "*.clp")))
        good = code == 0 and f"{count} arquivo(s) sem erros" in out
        return name, "ok" if good else "CHECK", "" if good else out + err

    def opens(name, path):
        """O clpp-boot confere tipos e nomes, o que o compilador acima nao faz."""
        code, out, err = run([boot, "src/cluaupp.clp", "version"], cwd=ROOT, env=env)
        good = code == 0 and out.startswith("cluaupp ")
        return name, "ok" if good else "CHECK", "" if good else (out + err).strip()[:1500]

    if not a.names:
        cases.append(("check-pasta", "", "folder"))
        cases.append(("cluaupp-abre", "", "opens"))
    api = os.path.join(os.path.dirname(HERE), "api")
    for path in sorted(glob.glob(os.path.join(shapes, "*.clp")) + glob.glob(os.path.join(api, "*.clp"))):
        name = os.path.splitext(os.path.basename(path))[0]
        if not a.names or name in a.names:
            cases.append((name, path, None))

    projects = os.path.join(os.path.dirname(HERE), "project")
    rojo = tool("rojo", "ROJO", "~/.rokit/tool-storage/rojo-rbx/rojo/*/rojo" + EXE)

    # Os jogos de examples/, com o pedaco da API que eles usam.
    examples = {os.path.basename(os.path.dirname(f)): os.path.dirname(f) for f in glob.glob(os.path.join(ROOT, "examples", "*", "cluaupp.toml"))}
    slice_home = os.path.join(work, "home-exemplos")
    shutil.copytree(home, slice_home, dirs_exist_ok=True)
    shutil.copy(os.path.join(ROOT, "api", "fixtures", "exemplos.api"), os.path.join(slice_home, "api", "dump", "roblox.api"))
    env_mini = env
    env_examples = dict(env, CLUAUPP_HOME=slice_home.replace("\\", "/"))

    def project(name, _):
        """Gera um projeto inteiro e monta com o Rojo."""
        base = os.path.join(work, "projetos-" + name)
        shutil.rmtree(base, ignore_errors=True)
        os.makedirs(base, exist_ok=True)
        cluaupp = [vm, command]
        env = env_examples if name in examples else env_mini
        if name in examples:
            made = shutil.ignore_patterns("out", ".cluaupp", "clpp_packages", "*.rbxl*", "sourcemap.json")
            shutil.copytree(examples[name], os.path.join(base, name), ignore=made)
        elif name == "init":
            code, out, err = run(cluaupp + ["init", name], cwd=base, env=env)
            if code:
                return name, "PROJECT", out + err
        else:
            source = os.path.join(ROOT, "examples", name) if name == "arena" else os.path.join(projects, name)
            made = shutil.ignore_patterns("out", ".cluaupp", "clpp_packages", "*.rbxlx", "sourcemap.json")
            shutil.copytree(source, os.path.join(base, name), ignore=made if name == "arena" else None)
        folder = os.path.join(base, name)
        code, out, err = run(cluaupp + ["build", name], cwd=base, env=env)
        if name == "erros":
            got = "\n".join(sorted(l for l in out.replace("\r", "").split("\n") if l.startswith("error: "))) + "\n"
            if code == 0 or os.path.exists(os.path.join(folder, "out")):
                return name, "PROJECT", "devia recusar sem gravar nada\n" + out + err
            return text_of(name, got, "erros.esperado.txt")
        if code:
            return name, "PROJECT", out + err
        # Sem mudanca, nada e gravado; um .clp a menos leva o .luau junto.
        code, again, err = run(cluaupp + ["build"], cwd=folder, env=env)
        if code or " 0 gravado(s), 0 apagado(s)" not in again:
            return name, "PROJECT", "o segundo build devia ser vazio: " + again + err
        extra = os.path.join(folder, "src", "shared", "Sobra.clp")
        open(extra, "w").write("export const number X = 1\n")
        run(cluaupp + ["build"], cwd=folder, env=env)
        there = os.path.exists(os.path.join(folder, "out", "shared", "Sobra.luau"))
        os.remove(extra)
        code, again, err = run(cluaupp + ["build"], cwd=folder, env=env)
        if not there or " 0 gravado(s), 1 apagado(s)" not in again or os.path.exists(os.path.join(folder, "out", "shared", "Sobra.luau")):
            return name, "PROJECT", "nao apagou o que sobrou: " + again + err
        if name in ("arena", "mina"):
            state = simulate(name, folder)
            if state[1] != "ok":
                return state
        elif name != "init" and name not in examples:
            made = sorted(glob.glob(os.path.join(folder, "out", "**", "*.luau"), recursive=True))
            shown = [(os.path.relpath(f, folder).replace("\\", "/"), f) for f in made]
            # Um modulo Luau e copiado sem mudar: quem confere e o copies.
            got = "".join(f"-- {n}\n" + open(f, encoding="utf-8").read() + "\n" for n, f in shown if "/include/" not in n and not os.path.exists(os.path.join(folder, "src", n[4:])))
            state = text_of(name, got, name + ".esperado.luau")
            if state[1] != "ok":
                return state
            if name in ("rede", "dados", "promessas"):
                state = simulate(name, folder)
                if state[1] != "ok":
                    return state
            elif name == "modulos":
                notes = copies(folder, cluaupp)
                if notes:
                    return name, "COPY", "\n".join(notes)
            else:
                notes = lines(folder) + watch(folder)
                if notes:
                    return name, "TRACE", "\n".join(notes)
        if not a.strict:
            return name, "ok", ""
        code, out, err = run([rojo, "build", "-o", "jogo.rbxlx"], cwd=folder)
        if code:
            return name, "ROJO", out + err
        code, out, err = run([rojo, "sourcemap", "--include-non-scripts", "-o", "sourcemap.json"], cwd=folder)
        if code:
            return name, "ROJO", out + err
        if not types:
            return name, "ok", ""
        code, out, err = run(analyze + ["--sourcemap=sourcemap.json", "out"], cwd=folder)
        notes = [l for l in (out + err).split("\n") if l.strip() and not l.startswith("[") and "Unused" not in l]
        return (name, "LINT", "\n".join(notes)) if notes else (name, "ok", "")

    def simulate(name, folder):
        """rede: os dois lados do contrato, com clientes que mentem.
        dados: as libs, com servidores que brigam pelos mesmos dados.
        arena: uma partida do jogo de examples/arena.
        mina: o jogo de examples/mina, do servidor às telas.
        promessas: a Promise, num agendador de mentira."""
        place, module = {"rede": ("flare", mundo), "dados": ("libs", dados), "arena": ("arena", mundo), "mina": ("mina", mina), "promessas": ("libs", promise)}[name]
        world = os.path.join(folder, "mundo.luau")
        text = mundo.assemble(folder, os.path.join(ROOT, "tests", "arena", "arena.luau")) if name == "arena" else module.assemble(folder)
        open(world, "w", encoding="utf-8", newline="\n").write(text)
        code, out, err = run([luau, "mundo.luau"], cwd=folder)
        if code:
            return name, "RUN", out + err
        return text_of(name, out.replace("\r", "").replace("\t", " "), f"../{place}/{name}.esperado.txt")

    def copies(folder, cluaupp):
        """Os .luau e .lua de src vao iguais para out, e saem quando saem de la."""
        def files(base):
            found = glob.glob(os.path.join(folder, base, "**", "*.lua*"), recursive=True)
            return {os.path.relpath(f, os.path.join(folder, base)).replace("\\", "/"): open(f, "rb").read() for f in found}
        notes, src, out = [], files("src"), files("out")
        notes += [f"{n} nao foi copiado igual" for n in src if out.get(n) != src[n]]
        notes += [f"o pacote {n} foi copiado" for n in out if n.endswith("Sinal.lua")]
        extra, copy = os.path.join(folder, "src", "shared", "Sobra.luau"), os.path.join(folder, "out", "shared", "Sobra.luau")

        def step(text, want, there):
            if text is None:
                os.remove(extra)
            else:
                open(extra, "w").write(text)
            code, said, err = run(cluaupp + ["build"], cwd=folder, env=env)
            if want not in said or os.path.exists(copy) != there:
                notes.append(f"esperado '{want}', veio: {said}{err}")

        step("return 1\n", " 1 gravado(s), 0 apagado(s)", True)
        step("return 2\n", " 1 gravado(s), 0 apagado(s)", True)
        step(None, " 0 gravado(s), 1 apagado(s)", False)
        # Uma copia mudada a mao nao e mais do Cluaupp: fica.
        step("return 1\n", " 1 gravado(s), 0 apagado(s)", True)
        open(copy, "w").write("return 3\n")
        step(None, " 0 gravado(s), 0 apagado(s)", True)
        os.remove(copy)
        return notes

    def lines(folder):
        """Cada texto "#x" de Linhas.clp, procurado no Luau, volta a linha dele."""
        where, notes, asked, want = "ReplicatedStorage.Shared.Linhas", [], [], []
        source = open(os.path.join(folder, "src", "shared", "Linhas.clp"), encoding="utf-8").read().split("\n")
        made = open(os.path.join(folder, "out", "shared", "Linhas.luau"), encoding="utf-8").read().split("\n")
        for at, line in enumerate(source, 1):
            for tag in re.findall(r"#\w+", line):
                found = [i for i, l in enumerate(made, 1) if tag + '"' in l or tag + "`" in l]
                if len(found) != 1:
                    notes.append(f"{tag} aparece {len(found)} vezes no Luau")
                    continue
                asked.append(f"{where}:{found[0]}: {tag}")
                want.append(f"src/shared/Linhas.clp:{at}: {tag}")
        # Como o Output mostra a pilha, as copias do cliente e o que nao e nosso.
        asked += [f"Script '{where}', Line 1 - x", "Players.Ana.PlayerScripts.Client.Main:8: nil", "Outro.Shared.Linhas:9: x", "Workspace.Coisa:3: x"]
        want += [asked[-4], "src/client/Main.clp:4: nil", asked[-2], asked[-1]]
        log = os.path.join(folder, "erros.log")
        open(log, "w", encoding="utf-8").write("\n".join(asked))
        code, out, err = run([vm, command, "trace", "erros.log"], cwd=folder, env=env)
        got = [l for l in out.replace("\r", "").split("\n") if l and not l.startswith("    ")]
        return notes + [f"esperado {w}, veio {g}" for w, g in zip(want, got + [""] * len(want)) if w != g] + ([err] if code else [])

    def watch(folder):
        """`cluaupp serve` gera de novo quando um arquivo muda."""
        main = os.path.join(folder, "src", "client", "Main.clp")
        before = open(main, encoding="utf-8").read()
        log = os.path.join(folder, "serve.log")
        with open(log, "w") as out:
            p = subprocess.Popen([vm, command, "serve", "--no-rojo", "--once"], cwd=folder, env=env, stdout=out, stderr=out)
            try:
                limit = time.time() + 30
                while "olhando" not in open(log, encoding="utf-8").read() and time.time() < limit and p.poll() is None:
                    time.sleep(0.1)
                open(main, "w", encoding="utf-8").write(before + 'post("mudou")\n')
                p.wait(30)
            except subprocess.TimeoutExpired:
                return ["o serve nao viu a mudanca: " + open(log, encoding="utf-8").read()]
            finally:
                p.kill()
        made = open(os.path.join(folder, "out", "client", "Main.client.luau"), encoding="utf-8").read()
        open(main, "w", encoding="utf-8").write(before)
        return [] if 'print("mudou")' in made else ["o serve nao gerou de novo: " + open(log, encoding="utf-8").read()]

    def text_of(name, got, file):
        file = os.path.join(projects, file)
        if a.update:
            open(file, "w", encoding="utf-8", newline="\n").write(got)
        want = open(file, encoding="utf-8").read()
        if got == want:
            return name, "ok", ""
        diff = list(difflib.unified_diff(want.split("\n"), got.split("\n"), "esperado", "gerado", lineterm="", n=0))[2:20]
        return name, "DIFF", "\n".join(diff)

    for name in ("loja", "modulos", "rede", "dados", "promessas", "erros", "init", *sorted(examples)):
        if not a.names or name in a.names:
            cases.append((name, "", "project"))

    def shape(name, path):
        folder = os.path.join(work, "emit-" + name)
        os.makedirs(folder, exist_ok=True)
        shutil.copy(os.path.join(ROOT, "runtime", "Clpp.luau"), folder)
        code, out, err = run([vm, emitter, os.path.basename(path), folder.replace("\\", "/")], cwd=os.path.dirname(path), env=env)
        if code:
            return name, "EMIT", (out + err).strip()
        got = open(os.path.join(folder, "u0.luau"), encoding="utf-8").read()
        if a.update:
            open(path[:-4] + ".luau", "w", encoding="utf-8", newline="\n").write(got)
        want = open(path[:-4] + ".luau", encoding="utf-8").read()
        if got != want:
            diff = list(difflib.unified_diff(want.split("\n"), got.split("\n"), "esperado", "gerado", lineterm="", n=0))[2:20]
            return name, "DIFF", "\n".join(diff)
        code, out, err = (0, "", "") if not a.strict or (name.startswith("roblox") and not types) else run((analyze if name.startswith("roblox") else plain) + ["u0.luau"], cwd=folder)
        notes = [l for l in (out + err).split("\n") if l.strip() and not l.startswith("[") and not known(name, l)]
        return (name, "LINT", "\n".join(notes)) if notes else (name, "ok", "")

    def one(case):
        # Uma falha do proprio teste (um arquivo que falta) nao para os outros.
        try:
            return run_case(case)
        except (OSError, subprocess.TimeoutExpired) as e:
            return case[0], "ERRO", str(e)

    def run_case(case):
        if case[2] == "project":
            return project(*case[:2])
        if case[2] == "folder":
            return folder_check(*case[:2])
        if case[2] == "opens":
            return opens(*case[:2])
        if case[2] == "check":
            return check(*case[:2])
        if case[2] is None:
            return shape(*case[:2])
        name, path, checked = case
        if name in SKIP or not os.path.exists(path[:-4] + ".out"):
            return name, "SKIP", SKIP.get(name, "sem .out")
        folder = os.path.join(work, name if checked else name + "-solto")
        # O teste de um exemplo liga ../src: a CL++ nao le caminhos que sobem de onde ela roda.
        base = os.path.dirname(os.path.dirname(path) if os.path.basename(os.path.dirname(path)) == "tests" else path)
        if os.path.dirname(path) == HERE:
            base = ROOT  # o arena.clp liga arquivos de examples/
        os.makedirs(folder, exist_ok=True)
        shutil.copy(os.path.join(ROOT, "runtime", "Clpp.luau"), folder)
        try:
            code, out, err = run([vm, emitter, os.path.relpath(path, base).replace("\\", "/"), folder.replace("\\", "/")] + (["--checked"] if checked else []), cwd=base, env=env)
            if code:
                return name, "EMIT", (out + err).strip()
            made = open(os.path.join(folder, "u0.luau"), encoding="utf-8").read()
            if 'game:GetService("HttpService")' in made:
                mock = open(os.path.join(HERE, "http.luau"), encoding="utf-8").read()
                open(os.path.join(folder, "u0_http.lua"), "w", encoding="utf-8", newline="\n").write(mock + made)
            code, out, err = run([luau, "u0_http.lua" if 'game:GetService("HttpService")' in made else "u0.luau"], cwd=folder)
        except subprocess.TimeoutExpired:
            return name, "TIME", "passou de 60 s"
        # Diferencas aceitas (o motivo esta em tests/run/diferencas/README.md).
        accepted = os.path.join(HERE, "diferencas", name + ".out")
        want = open(accepted if os.path.exists(accepted) else path[:-4] + ".out", encoding="utf-8").read().replace("\r", "").rstrip()
        got = out.replace("\r", "").rstrip()
        if got != want:
            diff = "\n".join(list(difflib.unified_diff(want.split("\n"), got.split("\n"), "clpp", "luau", lineterm="", n=0))[2:14])
            return name, "DIFF", diff + ("\n" + err.strip()[:600] if err.strip() else "")
        if a.strict:
            files = [f for f in os.listdir(folder) if f.startswith("u") and f.endswith(".luau")]
            code, out, err = run(plain + files, cwd=folder)
            notes = [l for l in (out + err).split("\n") if l.strip() and not l.startswith("[") and not known(name, l)]
            if notes:
                return name, "LINT", "\n".join(notes[:8] + ([f"... {len(notes)} linhas"] if len(notes) > 8 else []))
        return name, "ok", ""

    with cf.ThreadPoolExecutor(a.jobs) as ex:
        results = list(ex.map(one, cases))
    bad = [r for r in results if r[1] not in ("ok", "SKIP")]
    for name, state, note in results:
        if state != "ok" and (state != "SKIP" or a.v):
            print(f"{state} {name}\n" + "\n".join("    " + l for l in note.split("\n")))
    if a.strict and not types:
        print("aviso: sem ROBLOX_TYPES, os roblox_* e os projetos nao passaram pelo luau-lsp")
    print(f"{sum(r[1] == 'ok' for r in results)} iguais, {len(bad)} com problema, {sum(r[1] == 'SKIP' for r in results)} fora do alvo")
    if not a.keep:
        shutil.rmtree(work, ignore_errors=True)
    return 1 if bad else 0


sys.exit(main())
