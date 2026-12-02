#!/usr/bin/env python3
"""
surface: gerenciador de pacotes hibrido do R2 Linux (pacman + emerge).

Nunca mistura os dois bancos de dados. Antes de instalar qualquer coisa:
  1. checa se o pacote esta mascarado (/etc/surface/package.mask) e aborta
     com aviso terso se estiver;
  2. resolve as dependencias declaradas (depends=+makedepends= do PKGBUILD
     / DEPEND e RDEPEND do ebuild) recursivamente: se uma dependencia ja
     estiver instalada (por QUALQUER um dos dois backends) numa versao que
     satisfaz o requisito declarado, pula -- nao baixa/compila de novo; se
     estiver faltando, INSTALA de verdade (fonte local por convencao de
     diretorio-irmao tem prioridade; senao repositorio oficial do Arch,
     depois AUR/Gentoo por nome exato -- mesma ordem de "surface install
     <nome>"), passando pelas mesmas checagens de mask/conflito abaixo
     antes de tocar no sistema;
  3. verifica se os arquivos que o pacote NOVO vai colocar no sistema
     colidem com arquivos de outro pacote ja instalado (checagem de
     conflito, independente da checagem de mask) -- se colidir, aborta
     com aviso e nao instala nada;
  4. instala com o backend escolhido e registra em
     /var/lib/surface/registry.json qual backend e versao sao
     responsaveis por aquele pacote.

Limitacoes conhecidas (deliberadas, nao bugs): o parser de dependencias
de ebuild e um best-effort simples -- atomos com condicional de USE flag
("foo? ( bar )") ou grupo OR ("|| ( a b )") sao ignorados em vez de
resolvidos, porque resolver USE flags exige o motor completo do Portage.
Dependencia sem PKGBUILD/ebuild local e sem match exato em repositorio
oficial/AUR/Gentoo e reportada como pendencia manual (nao ha busca fuzzy
automatica). "surface resolve <arquivo>" roda em modo so-relatorio (nunca
instala) -- a instalacao automatica de dependencia so acontece dentro do
fluxo real de "surface install"/"install-pacman"/"install-emerge".

Busca por nome ("surface search"/"surface install <nome>") cobre duas
fontes: AUR (via API publica, pacotes binarios/PKGBUILD) e a arvore
oficial do Gentoo sincronizada em /var/db/repos/gentoo (ebuilds revisados
pela comunidade). GitHub deliberadamente NAO e usado como fonte de busca:
nao ha indice confiavel de "como compilar isso", e instalar automaticamente
a partir de um resultado de busca generico seria rodar codigo nao revisado.
"""
import json
import os
import re
import subprocess
import sys
import time
import glob
import shutil
from functools import cmp_to_key

REGISTRY_PATH = "/var/lib/surface/registry.json"
MASK_PATH = "/etc/surface/package.mask"
BUILD_USER = "pkgbuilder"
BUILD_STAGING = "/var/tmp/surface"
GENTOO_TREE = "/var/db/repos/gentoo"
AUR_RPC = "https://aur.archlinux.org/rpc/v5"
AUR_GIT = "https://aur.archlinux.org"


def run(cmd, **kw):
    # O Portage instalado neste sistema vem de um bootstrap estilo Gentoo
    # Prefix com EPREFIX=/usr compilado dentro do pacote -- sem isso, emerge/
    # ebuild resolvem PORTAGE_CONFIGROOT para "/usr/" (procurando config em
    # /usr/etc/portage, que nao existe) em vez de "/", onde a configuracao
    # real do projeto (/etc/portage/make.profile etc.) de fato mora. Isso
    # quebra a leitura de IUSE implicito do profile (ex: "kernel_linux" fica
    # fora do IUSE), gerando erro de metadata em qualquer ebuild real.
    env = kw.pop("env", None)
    if env is None:
        env = os.environ.copy()
    env.setdefault("PORTAGE_CONFIGROOT", "/")
    return subprocess.run(cmd, text=True, capture_output=True, env=env, **kw)


# ---------- registro ----------

def load_registry():
    if os.path.exists(REGISTRY_PATH):
        with open(REGISTRY_PATH) as f:
            return json.load(f)
    return {}


def save_registry(reg):
    os.makedirs(os.path.dirname(REGISTRY_PATH), exist_ok=True)
    with open(REGISTRY_PATH, "w") as f:
        json.dump(reg, f, indent=2, sort_keys=True)


# ---------- mask ----------

def load_mask():
    """Formato por linha: pkgname|motivo  ou  pkgname|conflito|x,y,z"""
    entries = {}
    if not os.path.exists(MASK_PATH):
        return entries
    with open(MASK_PATH) as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            parts = line.split("|")
            name = parts[0].strip()
            if len(parts) >= 3 and parts[1].strip() == "conflito":
                entries[name] = {"tipo": "conflito", "com": [p.strip() for p in parts[2].split(",") if p.strip()]}
            elif len(parts) >= 2:
                entries[name] = {"tipo": "motivo", "texto": parts[1].strip()}
    return entries


def save_mask(entries):
    os.makedirs(os.path.dirname(MASK_PATH), exist_ok=True)
    lines = []
    for name, info in sorted(entries.items()):
        if info["tipo"] == "conflito":
            lines.append(f"{name}|conflito|{','.join(info['com'])}")
        else:
            lines.append(f"{name}|{info['texto']}")
    with open(MASK_PATH, "w") as f:
        f.write("\n".join(lines) + ("\n" if lines else ""))


def check_mask(pkgname):
    """Retorna True (segue) ou False (mascarado -- aborta), imprimindo o
    aviso terso no formato pedido."""
    entries = load_mask()
    info = entries.get(pkgname)
    if not info:
        return True
    if info["tipo"] == "conflito":
        print(f"Pacote mascarado. Gera conflito com: {', '.join(info['com'])}")
    else:
        print(f"Pacote mascarado. Motivo: {info['texto']}")
    return False


def mask_add(pkgname, spec):
    entries = load_mask()
    if spec.startswith("conflito:"):
        entries[pkgname] = {"tipo": "conflito", "com": [p.strip() for p in spec[len("conflito:"):].split(",") if p.strip()]}
    else:
        entries[pkgname] = {"tipo": "motivo", "texto": spec}
    save_mask(entries)
    print(f"OK: {pkgname} mascarado.")


def mask_remove(pkgname):
    entries = load_mask()
    if pkgname in entries:
        del entries[pkgname]
        save_mask(entries)
        print(f"OK: {pkgname} desmascarado.")
    else:
        print(f"{pkgname} nao estava mascarado.")


# ---------- versao instalada (qualquer backend) ----------

def installed_version(pkgname):
    reg = load_registry()
    if pkgname in reg and "version" in reg[pkgname]:
        return reg[pkgname]["version"]

    r = run(["pacman", "-Q", pkgname])
    if r.returncode == 0 and r.stdout.strip():
        parts = r.stdout.strip().split()
        if len(parts) >= 2:
            return parts[1]

    for contents_dir in glob.glob(f"/var/db/pkg/*/{pkgname}-*"):
        pv = os.path.basename(contents_dir)
        ver = pv[len(pkgname) + 1:]
        return ver

    # Gentoo (ebuild) e Arch (pacman) usam convencoes de nome diferentes
    # pro MESMO pacote -- maiuscula/hifen variam (ex: "libX11" no atomo
    # do ebuild vs "libx11" no pacman; "xorg-proto" vs "xorgproto"). Sem
    # isso, uma dependencia de ebuild que JA esta satisfeita via pacman
    # era falsamente reportada como FALTANDO -- antes de resolve() so
    # relatar isso era inofensivo, mas agora que resolve() instala de
    # verdade o que acha faltando, um falso negativo desses dispara uma
    # recompilacao via emerge completamente desnecessaria (e pode falhar
    # por motivo nada a ver, tipo gap de toolchain do proprio Portage).
    norm = pkgname.lower().replace("-", "").replace("_", "")
    r = run(["pacman", "-Qq"])
    for installed_name in r.stdout.splitlines():
        if installed_name.lower().replace("-", "").replace("_", "") == norm:
            vr = run(["pacman", "-Q", installed_name])
            parts = vr.stdout.strip().split()
            if len(parts) >= 2:
                return parts[1]

    return None


def version_satisfies(installed, op, required):
    if not op or not required:
        return True
    r = run(["vercmp", installed, required])
    try:
        cmp = int(r.stdout.strip())
    except (ValueError, AttributeError):
        return False
    if op == ">=":
        return cmp >= 0
    if op == "<=":
        return cmp <= 0
    if op == "=" or op == "==":
        return cmp == 0
    if op == ">":
        return cmp > 0
    if op == "<":
        return cmp < 0
    return False


# ---------- parsing de dependencias declaradas ----------

# BUG REAL corrigido 2026-11-07: "krb5" virava nome="krb" + versao="5"
# (o grupo do nome, por ser nao-guloso, parava assim que um "op opcional
# + versao opcional" desse conta do resto -- mesmo sem NENHUM operador
# de verdade no texto). Fix: op+versao agora sao um unico grupo
# nao-capturado optional (tudo ou nada) -- so existe versao se tambem
# existir o operador literal antes dela, entao "krb5"/"python3"/"sdl2"/
# "lib32-glibc" (nomes reais terminados em digito sem operador) ficam
# inteiros no grupo do nome.
PACMAN_ATOM_RE = re.compile(r"^([a-zA-Z0-9_.+-]+?)(?:(>=|<=|==|=|>|<)([0-9][\w.-]*))?$")
PORTAGE_ATOM_RE = re.compile(r"^(>=|<=|==|=|>|<|~)?([\w+-]+)/([\w+-]+)(?:-([0-9][\w.-]*))?(?:::[\w-]+)?(?:\[[^\]]*\])?$")


def parse_pacman_depends(pkgbuild_path):
    """Extrai os arrays depends=()+makedepends=() sourcing o PKGBUILD num
    subshell bash -- e exatamente o mesmo mecanismo que o makepkg usa pra
    ler esse arquivo, entao nao cruza nenhuma fronteira de confianca nova.
    makedepends entra junto porque sem isso dependencia de build (ex:
    meson/vala) nunca aparece no relatorio -- so quebra no meio do proprio
    makepkg, tarde demais pra resolver automaticamente."""
    r = run(["bash", "-c",
             f'source "{pkgbuild_path}" >/dev/null 2>&1; printf "%s\\n" "${{depends[@]}}" "${{makedepends[@]}}"'])
    atoms = [l.strip() for l in r.stdout.splitlines() if l.strip()]
    parsed = []
    for atom in atoms:
        m = PACMAN_ATOM_RE.match(atom)
        if m:
            name, op, ver = m.group(1), m.group(2), m.group(3)
            parsed.append((name, op, ver, atom))
    return parsed


def pacman_atom_satisfied(atom):
    """Delega a checagem de satisfacao pro proprio pacman (-T, --deptest)
    em vez de reimplementar nome/versao na mao -- BUG REAL encontrado
    2026-11-07: atomo tipo 'libalpm.so=16' (dependencia de soname/provides
    do pacman, convencao real usada por PKGBUILDs de verdade, ex.
    libpamac-aur) nunca e nome de pacote nenhum, so o pacman sabe resolver
    via provides= de quem fornece aquele soname. pacman -T tambem cobre de
    graca os outros casos (nome normal, versao com operador, etc) com a
    MESMA logica que o proprio makepkg usa."""
    r = run(["pacman", "-T", atom])
    return r.returncode == 0


def parse_ebuild_depends(ebuild_path):
    """Best-effort: extrai DEPEND+RDEPEND e ignora atomos dentro de
    condicional de USE flag ou grupo OR (nao resolve USE flags aqui)."""
    sep = "@@SURFACE_DEPEND_SEP@@"
    r = run(["bash", "-c",
             f'source "{ebuild_path}" >/dev/null 2>&1; printf "%s\\n{sep}\\n%s\\n" "$DEPEND" "$RDEPEND"'])
    # DEPEND/RDEPEND sao tipicamente multi-linha; nao da pra filtrar por
    # prefixo de linha (quebraria no primeiro "\n" do valor) -- por isso
    # o separador sentinela em vez de "CHAVE=valor" por linha.
    raw = " ".join(part.strip() for part in r.stdout.split(sep))

    tokens = raw.split()
    parsed = []
    skip_stack = []  # uma entrada por nivel de parenteses aberto
    pending_skip = False
    for tok in tokens:
        if tok == "||" or tok.endswith("?"):
            pending_skip = True
            continue
        if tok == "(":
            parent_skip = skip_stack[-1] if skip_stack else False
            skip_stack.append(pending_skip or parent_skip)
            pending_skip = False
            continue
        if tok == ")":
            if skip_stack:
                skip_stack.pop()
            continue
        if skip_stack and skip_stack[-1]:
            continue
        m = PORTAGE_ATOM_RE.match(tok)
        if m:
            op, cat, name, ver = m.group(1), m.group(2), m.group(3), m.group(4)
            parsed.append((f"{cat}/{name}", op, ver))
    return parsed


# Dependencias de ebuild lidas pelo proprio Portage (2026-12-02). O jeito
# antigo (dar "source" no ebuild) nao via BDEPEND nem o que os eclasses
# acrescentam (ex.: dev-lang/go do go-module) e jogava fora a categoria:
# acct-user/syncthing virava "syncthing" e parecia o proprio pacote.
_DEP_HELPER = r"""
import json, sys
import portage
from portage.dep import use_reduce, Atom
from portage.versions import cpv_getkey
cpv, tree = sys.argv[1], sys.argv[2]
db = portage.portdb
keys = ["DEPEND", "BDEPEND", "RDEPEND", "IDEPEND", "PDEPEND", "EAPI"]
vals = dict(zip(keys, db.aux_get(cpv, keys, mytree=tree)))
s = portage.config(clone=portage.settings)
s.setcpv(cpv, mydb=db)
use = set(s["PORTAGE_USE"].split())
own = cpv_getkey(cpv)
def alt(a):
    return items(a) if isinstance(a, list) else items([a])
def items(seq):
    out, i = [], 0
    while i < len(seq):
        x = seq[i]
        if x == "||":
            out.append({"any": [alt(a) for a in seq[i + 1]]})
            i += 2
            continue
        if isinstance(x, list):
            if x and x[0] == "||":
                out.append({"any": [alt(a) for a in x[1:]]})
            else:
                out.extend(items(x))
        elif isinstance(x, Atom) and not x.blocker and x.cp != own:
            out.append({"cp": x.cp, "op": x.operator or "", "ver": x.version or ""})
        i += 1
    return out
deps = []
for k in keys[:-1]:
    deps.extend(items(use_reduce(vals[k], uselist=use, eapi=vals["EAPI"], token_class=Atom)))
print("@@JSON@@" + json.dumps(deps))
"""


def query_ebuild_deps(ebuild_path):
    """Lista de {"cp","op","ver"} ou {"any": [[...], ...]}, com as condicoes
    de USE ja avaliadas. None se o Portage nao conseguir ler o ebuild."""
    ebuild_path = os.path.abspath(ebuild_path)
    pkgdir = os.path.dirname(ebuild_path)
    category = os.path.basename(os.path.dirname(pkgdir))
    tree = os.path.dirname(os.path.dirname(pkgdir))
    cpv = f"{category}/{os.path.basename(ebuild_path)[:-len('.ebuild')]}"
    r = run([sys.executable, "-c", _DEP_HELPER, cpv, tree])
    for line in r.stdout.splitlines():
        if line.startswith("@@JSON@@"):
            return json.loads(line[len("@@JSON@@"):])
    return None


def _gentoo_version_ok(inst, op, ver):
    """inst pode vir do pacman ("2:1.27.4-1"): a epoca do Arch nao existe
    no Gentoo e estragaria a comparacao."""
    if not op or not ver:
        return True
    inst = re.sub(r"^\d+:", "", inst)
    if op == "=*":
        return re.sub(r"-r?\d+$", "", inst).startswith(ver)
    if op == "~":
        return version_satisfies(inst, "=", re.sub(r"-r\d+$", "", ver))
    return version_satisfies(inst, op, ver)


def gentoo_dep_status(cp, op, ver):
    """(satisfeito, versao_ou_descricao) para um atomo categoria/nome."""
    cat, pn = cp.split("/", 1)
    if cat in ("acct-user", "acct-group"):
        ok = run(["getent", "passwd" if cat == "acct-user" else "group", pn]).returncode == 0
        return ok, ("conta ja existe" if ok else None)
    for d in sorted(glob.glob(f"/var/db/pkg/{cat}/{pn}-[0-9]*")):
        v = os.path.basename(d)[len(pn) + 1:]
        return _gentoo_version_ok(v, op, ver), v
    inst = installed_version(pn)
    if inst:
        return _gentoo_version_ok(inst, op, ver), inst
    # nome que so existe como "provides" no pacman (ex.: virtual/pkgconfig
    # -> pkgconf, que fornece "pkgconfig")
    if not op and run(["pacman", "-T", pn]).returncode == 0:
        return True, "via pacman"
    return False, None


def _pick_alternatives(deps):
    """Achata a lista do helper. Num grupo "||" fica a primeira opcao que
    ja esta toda instalada; se nenhuma estiver, a primeira."""
    out = []
    for d in deps:
        if "any" in d:
            alts = [_pick_alternatives(a) for a in d["any"] if a]
            chosen = next((a for a in alts if all(gentoo_dep_status(x[0], x[1], x[2])[0] for x in a)),
                          alts[0] if alts else [])
            out.extend(chosen)
        else:
            out.append((d["cp"], d["op"], d["ver"]))
    return out


def install_gentoo_dep(cp, op, ver):
    """Dependencia de ebuild: binario do repositorio oficial quando existir
    com o mesmo nome e versao suficiente; senao o ebuild da categoria
    certa. Contas (acct-*) e virtuais nunca vao para o pacman, porque o
    nome no Arch pode ser de outro pacote (acct-user/syncthing != syncthing)."""
    cat, pn = cp.split("/", 1)
    if cat not in ("acct-user", "acct-group", "virtual"):
        rv = repo_find_exact(pn)
        if rv and _gentoo_version_ok(rv, op, ver):
            install_by_name(pn)
            return
    install_by_name(cp, prefer_backend="gentoo")


_IN_PROGRESS = set()  # guarda-corpo contra dependencia circular durante instalacao automatica


def resolve(path, kind, seen=None, depth=0, install_missing=True, prefer_backend=None):
    """Checa satisfacao recursiva. kind: 'pkgbuild' ou 'ebuild'.

    install_missing=True (padrao -- usado pelo fluxo real de instalacao):
    alem de checar, instala de verdade o que estiver faltando. Prioridade:
    fonte local (convencao de diretorio-irmao) primeiro; senao delega pra
    repositorio oficial / AUR / Gentoo por nome exato, exatamente como
    "surface install <nome>" -- o que significa que mask e conflito de
    arquivo sao checados do jeito normal e abortam (sys.exit) com o aviso
    de sempre antes de instalar qualquer coisa, sem exceção pra dependencia
    transitiva.

    prefer_backend ("aur" ou "gentoo"): quando uma dependencia existe nas
    duas fontes (AUR e arvore do Gentoo) ao mesmo tempo, qual delas usar
    sem perguntar -- herdado do pacote PAI sendo resolvido (um pacote do
    AUR so puxa dependencia ambigua do AUR, nunca troca de ecossistema
    sozinho; mesma regra pro lado do Gentoo). So importa quando
    install_missing=True; propagado pra toda a subarvore de dependencias.

    install_missing=False (usado por "surface resolve", so relatorio):
    nunca instala nada, so recursa em fonte local pra reportar a arvore.

    Retorna lista de (nome, satisfeito:bool, versao_instalada_ou_None)."""
    if seen is None:
        seen = set()
    prefix = "  " * depth

    if kind == "pkgbuild":
        atoms = parse_pacman_depends(path)
    else:
        deps = query_ebuild_deps(path)
        if deps is None:
            print(f"{prefix}(Portage nao leu as dependencias; usando leitura simples)")
            atoms = [(n, o, v, None) for n, o, v in parse_ebuild_depends(path)]
        else:
            atoms = [(cp, o, v, None) for cp, o, v in _pick_alternatives(deps)]

    results = []
    for name, op, ver, raw_atom in atoms:
        if name in seen:
            continue
        seen.add(name)
        is_cp = kind == "ebuild" and "/" in name
        if is_cp:
            satisfied, inst = gentoo_dep_status(name, op, ver)
            if satisfied:
                print(f"{prefix}{name}: ja satisfeito ({inst}), pulando")
                results.append((name, True, inst))
                continue
            if inst and not re.match(r"[0-9]", inst):
                inst = None
        else:
            inst = installed_version(name)

        if is_cp:
            pass
        elif kind == "pkgbuild":
            # atomo pacman (pode ser soname/provides tipo "libalpm.so=16",
            # que nao e nome de pacote nenhum) -- so o pacman sabe dizer
            # de verdade se esta satisfeito.
            satisfied = pacman_atom_satisfied(raw_atom)
        else:
            satisfied = bool(inst and version_satisfies(inst, op, ver))

        if satisfied:
            print(f"{prefix}{name}: ja satisfeito ({inst or 'via pacman'}), pulando")
            results.append((name, True, inst))
            continue

        if inst:
            print(f"{prefix}{name}: instalado em {inst}, mas nao satisfaz '{op or ''}{ver or ''}' -- precisa atualizar")
        else:
            print(f"{prefix}{name}: FALTANDO")

        # fonte local (mesmo diretorio pai do pacote sendo resolvido,
        # convencao de cache) tem prioridade sobre rede nos dois modos.
        if is_cp:
            # fonte local = outra pasta categoria/nome do mesmo repositorio,
            # nunca a arvore do Gentoo (essa e instalada por nome, abaixo)
            repo_root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(path))))
            pn = name.split("/", 1)[1]
            sub_pkgbuild = ""
            sub_ebuilds = [] if os.path.realpath(repo_root) == os.path.realpath(GENTOO_TREE) else \
                glob.glob(os.path.join(repo_root, name, f"{pn}-*.ebuild"))
        else:
            base_dir = os.path.dirname(os.path.dirname(os.path.abspath(path)))
            sub_pkgbuild = os.path.join(base_dir, name, "PKGBUILD")
            sub_ebuilds = glob.glob(os.path.join(base_dir, name, f"{name}-*.ebuild"))

        if not install_missing:
            if os.path.exists(sub_pkgbuild):
                print(f"{prefix}  -> fonte local encontrada (PKGBUILD), resolvendo recursivamente")
                results.extend(resolve(sub_pkgbuild, "pkgbuild", seen, depth + 1, install_missing=False))
            elif sub_ebuilds:
                print(f"{prefix}  -> fonte local encontrada (ebuild), resolvendo recursivamente")
                results.extend(resolve(sub_ebuilds[0], "ebuild", seen, depth + 1, install_missing=False))
            elif is_cp:
                print(f"{prefix}  -> seria instalado do repositorio oficial (mesmo nome) ou do Gentoo")
            else:
                print(f"{prefix}  -> sem fonte local conhecida, resolucao manual necessaria")
            results.append((name, False, inst))
            continue

        if name in _IN_PROGRESS:
            print(f"{prefix}{name}: dependencia circular (ja esta sendo resolvida mais acima na arvore) -- pendencia manual")
            results.append((name, False, inst))
            continue

        _IN_PROGRESS.add(name)
        try:
            if os.path.exists(sub_pkgbuild):
                print(f"{prefix}  -> fonte local encontrada (PKGBUILD), instalando")
                install_pacman(os.path.dirname(sub_pkgbuild), prefer_backend=prefer_backend)
            elif sub_ebuilds:
                print(f"{prefix}  -> fonte local encontrada (ebuild), instalando")
                install_emerge(sub_ebuilds[0], prefer_backend=prefer_backend)
            elif is_cp:
                print(f"{prefix}  -> buscando '{name}' (repositorio oficial / Gentoo) pra instalar")
                install_gentoo_dep(name, op, ver)
            else:
                print(f"{prefix}  -> buscando '{name}' (repositorio oficial / AUR / Gentoo) pra instalar")
                install_by_name(name, prefer_backend=prefer_backend)
        finally:
            _IN_PROGRESS.discard(name)

        if is_cp:
            ok, v = gentoo_dep_status(name, op, ver)
            if not ok:
                print(f"{prefix}{name}: continua faltando depois da instalacao -- abortando", file=sys.stderr)
                sys.exit(1)
            results.append((name, True, v))
        else:
            results.append((name, True, installed_version(name)))
    return results


# ---------- checagem de conflito de arquivos (ja existente) ----------

def pacman_owner(filepath):
    r = run(["pacman", "-Qoq", filepath])
    if r.returncode == 0:
        return r.stdout.strip().splitlines()[-1]
    return None


def portage_owner(filepath):
    for contents in glob.glob("/var/db/pkg/*/*/CONTENTS"):
        try:
            with open(contents, errors="ignore") as f:
                for line in f:
                    parts = line.split()
                    if len(parts) >= 2 and parts[1] == filepath:
                        pkgdir = os.path.dirname(contents)
                        cat = os.path.basename(os.path.dirname(pkgdir))
                        pv = os.path.basename(pkgdir)
                        return f"{cat}/{pv}"
        except OSError:
            continue
    return None


def check_conflicts(files, owner_pkg_name):
    conflicts = []
    for f in files:
        f = "/" + f.lstrip("/")
        if f.endswith("/"):
            continue
        pm = pacman_owner(f)
        if pm and pm != owner_pkg_name:
            conflicts.append((f, f"pacman:{pm}"))
            continue
        pg = portage_owner(f)
        if pg and pg.split("/")[-1].rsplit("-", 1)[0] != owner_pkg_name:
            conflicts.append((f, f"emerge:{pg}"))
    return conflicts


def stage_for_build(src_dir):
    name = os.path.basename(os.path.abspath(src_dir))
    dest = os.path.join(BUILD_STAGING, name)
    if os.path.exists(dest):
        shutil.rmtree(dest)
    os.makedirs(BUILD_STAGING, exist_ok=True)
    shutil.copytree(src_dir, dest)
    run(["chown", "-R", f"{BUILD_USER}:{BUILD_USER}", BUILD_STAGING])
    run(["chmod", "755", BUILD_STAGING])
    return dest


# ---------- opcoes exigidas pelo ebuild (REQUIRED_USE) ----------
#
# Alguns ebuilds so instalam com certas opcoes (USE flags) ligadas. Em vez de
# deixar o ebuild falhar e o usuario editar arquivo na mao, o Surface pergunta
# ao proprio Portage o que falta, mostra as combinacoes possiveis e so grava
# depois de confirmacao:
#   - ligar cpu_flags_x86_*  -> CPU_FLAGS_X86 no make.conf (so se a CPU tiver)
#   - qualquer outra mudanca -> package.use, so para aquele pacote
# Sem terminal (GUI), imprime USE_OPTIONS_MARK + JSON e sai com USE_EXIT_CODE;
# a GUI pergunta e repete o comando com --apply-use=<cat/pacote>=<mudancas>.

USE_EXIT_CODE = 3
USE_OPTIONS_MARK = "@@SURFACE_USE_OPTIONS@@"
CPU_PREFIX = "cpu_flags_x86_"
BACKUP_DIR = "/var/lib/surface/backups"
APPLY_USE = {}  # "cat/pacote" -> "+flag,-flag" (vem de --apply-use)

# nomes do Gentoo que aparecem diferentes em /proc/cpuinfo
CPUINFO_NAMES = {
    "sse3": ("pni",), "mmxext": ("mmxext", "sse"), "pclmul": ("pclmulqdq",),
    "sha": ("sha_ni",), "fma3": ("fma",), "padlock": ("ace",),
}

# Roda em processo separado: cada chamada le a configuracao do Portage do zero
# (necessario para reconferir depois de gravar).
_USE_HELPER = r'''
import itertools, json, re, sys
import portage
from portage.dep import check_required_use
cpv, tree = sys.argv[1], sys.argv[2]
db = portage.portdb
cpu_now = portage.settings.get("CPU_FLAGS_X86", "")
ru, iuse, eapi = db.aux_get(cpv, ["REQUIRED_USE", "IUSE", "EAPI"], mytree=tree)
s = portage.config(clone=portage.settings)
s.setcpv(cpv, mydb=db)
use = set(s["PORTAGE_USE"].split())
known = lambda f: True
def ok(u):
    return bool(check_required_use(ru, u, known, eapi=eapi))
out = {"ok": ok(use), "required": " ".join(ru.split()), "cpu_now": cpu_now, "options": []}
if not out["ok"]:
    cpu_have = set(json.loads(sys.argv[3]))
    declared = {f.lstrip("+-") for f in iuse.split()}
    words = set(re.findall(r"[A-Za-z0-9][A-Za-z0-9+_@-]*", ru))
    locked = set(s.usemask) | set(s.useforce)
    pool, lacking = [], []
    for f in sorted((words & declared) - locked):
        if f.startswith("cpu_flags_x86_") and f not in use and f not in cpu_have:
            lacking.append(f)
        else:
            pool.append(f)
    out["cpu_lacking"] = lacking
    for size in range(1, 5):
        if len(pool) > 30 and size > 2:
            break
        for combo in itertools.combinations(pool, size):
            if ok(use ^ set(combo)):
                out["options"].append([("-" if f in use else "+") + f for f in combo])
        if out["options"]:
            break
print("@@JSON@@" + json.dumps(out))
'''


def _portage_etc():
    return os.path.join(os.environ.get("PORTAGE_CONFIGROOT", "/"), "etc/portage")


def _cpu_flags_available():
    """Flags cpu_flags_x86_* que a CPU realmente tem. Flag que nao da pra
    confirmar em /proc/cpuinfo conta como ausente (lado seguro)."""
    have = set()
    try:
        with open("/proc/cpuinfo") as f:
            for line in f:
                if line.startswith("flags"):
                    have = set(line.split(":", 1)[1].split())
                    break
    except OSError:
        return []
    names = set(have)
    for gentoo_name, alternatives in CPUINFO_NAMES.items():
        if any(a in have for a in alternatives):
            names.add(gentoo_name)
    return sorted(CPU_PREFIX + n for n in names)


def query_required_use(ebuild_path):
    """Devolve o dict do helper, ou None se nao der pra consultar (nesse
    caso o proprio ebuild continua barrando, como sempre foi)."""
    ebuild_path = os.path.abspath(ebuild_path)
    pkgdir = os.path.dirname(ebuild_path)
    category = os.path.basename(os.path.dirname(pkgdir))
    tree = os.path.dirname(os.path.dirname(pkgdir))
    cpv = f"{category}/{os.path.basename(ebuild_path)[:-len('.ebuild')]}"
    r = run([sys.executable, "-c", _USE_HELPER, cpv, tree, json.dumps(_cpu_flags_available())])
    for line in r.stdout.splitlines():
        if line.startswith("@@JSON@@"):
            return json.loads(line[len("@@JSON@@"):])
    return None


def _write_file(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = os.path.join(os.path.dirname(path), f".surface-tmp-{os.getpid()}")
    with open(tmp, "w") as f:
        f.write(text)
    os.chmod(tmp, (os.stat(path).st_mode & 0o777) if os.path.exists(path) else 0o644)
    os.replace(tmp, path)


def _read_file(path):
    if not os.path.exists(path):
        return None
    with open(path) as f:
        return f.read()


def _package_use_path():
    path = os.path.join(_portage_etc(), "package.use")
    return path if os.path.isfile(path) else os.path.join(path, "surface")


def _plan_use_changes(atom, changes, cpu_now):
    """Devolve {caminho: texto novo}. Levanta ValueError se o make.conf tiver
    um formato que nao e seguro editar automaticamente."""
    cpu_on = [c[1 + len(CPU_PREFIX):] for c in changes if c.startswith("+" + CPU_PREFIX)]
    others = [c for c in changes if not c.startswith("+" + CPU_PREFIX)]
    plan = {}
    if cpu_on:
        path = os.path.join(_portage_etc(), "make.conf")
        text = _read_file(path) or ""
        # definir CPU_FLAGS_X86 SUBSTITUI o padrao do perfil, por isso parte
        # do valor em vigor (perfil + make.conf) e so acrescenta.
        values = cpu_now.split()
        values += [f for f in cpu_on if f not in values]
        new_line = 'CPU_FLAGS_X86="%s"' % " ".join(values)
        lines = text.splitlines()
        hits = [i for i, l in enumerate(lines) if re.search(r"\bCPU_FLAGS_X86\s*\+?=", l)
                and not l.lstrip().startswith("#")]
        if len(hits) > 1 or (hits and not re.fullmatch(
                r'\s*CPU_FLAGS_X86="[^"$\\]*"\s*', lines[hits[0]])):
            raise ValueError(f"a linha CPU_FLAGS_X86 de {path} tem um formato que nao e seguro editar sozinho")
        if hits:
            lines[hits[0]] = new_line
        else:
            lines.append(new_line)
        plan[path] = "\n".join(lines) + "\n"
    if others:
        path = _package_use_path()
        text = _read_file(path) or ""
        if text and not text.endswith("\n"):
            text += "\n"
        flags = " ".join(c[1:] if c.startswith("+") else c for c in others)
        plan[path] = f"{text}{atom} {flags}\n"
    return plan


def _apply_use_changes(atom, changes, info, ebuild_path):
    try:
        plan = _plan_use_changes(atom, changes, info["cpu_now"])
    except ValueError as exc:
        print(f"Nao mudei nada: {exc}.")
        return False
    stamp = time.strftime("%Y%m%d-%H%M%S")
    old = {path: _read_file(path) for path in plan}
    for path, text in old.items():
        if text is not None:
            backup = os.path.join(BACKUP_DIR, f"{os.path.basename(path)}.{stamp}")
            _write_file(backup, text)
            print(f"Copia de seguranca: {backup}")
    solved = False
    try:
        for path, text in plan.items():
            _write_file(path, text)
        after = query_required_use(ebuild_path)
        solved = bool(after and after["ok"])
    finally:
        if not solved:
            for path, text in old.items():
                if text is not None:
                    _write_file(path, text)
                elif os.path.exists(path):
                    os.remove(path)
    if not solved:
        print("A mudanca nao resolveu; desfiz tudo.")
        return False
    for path in plan:
        print(f"Opcoes gravadas em {path}")
    return True


def _describe_use_option(changes):
    parts = []
    cpu_on = [c[1 + len(CPU_PREFIX):] for c in changes if c.startswith("+" + CPU_PREFIX)]
    on = [c[1:] for c in changes if c.startswith("+") and not c.startswith("+" + CPU_PREFIX)]
    off = [c[1:] for c in changes if c.startswith("-")]
    if cpu_on:
        parts.append(f"ligar {', '.join(cpu_on)} do processador (make.conf, vale para todos os pacotes)")
    if on:
        parts.append(f"ligar {', '.join(on)} (so neste pacote)")
    if off:
        parts.append(f"desligar {', '.join(off)} (so neste pacote)")
    return "; ".join(parts)


def ensure_required_use(ebuild_path, category, pkgname):
    """Garante que as opcoes exigidas pelo ebuild estao certas, perguntando
    ao usuario. Encerra o programa se ficar sem solucao."""
    info = query_required_use(ebuild_path)
    if info is None or info["ok"]:
        return
    atom = f"{category}/{pkgname}"
    print(f"\n{atom} precisa de opcoes que nao estao certas agora.")
    print(f"Regra do pacote: {info['required']}")
    if info.get("cpu_lacking"):
        names = ", ".join(f[len(CPU_PREFIX):] for f in info["cpu_lacking"])
        print(f"Nao posso ligar (seu processador nao tem, ou nao deu pra confirmar): {names}")

    options = info["options"]
    if not options:
        print("Nao achei uma combinacao segura de opcoes. Nada foi mudado nem instalado.")
        sys.exit(1)

    shown = options[:9]
    chosen = None
    wanted = APPLY_USE.get(atom)
    if wanted is not None:
        # so aceita o que o proprio Surface calculou como valido agora
        chosen = next((o for o in options if ",".join(o) == wanted), None)
        if chosen is None:
            print("A escolha recebida nao e mais valida. Nada foi mudado.")
            sys.exit(1)
    elif not sys.stdin.isatty():
        print(USE_OPTIONS_MARK + json.dumps({
            "atom": atom,
            "options": [{"id": ",".join(o), "label": _describe_use_option(o)} for o in shown],
        }), flush=True)
        print("Instalacao parada: falta escolher as opcoes. Rode num terminal ou escolha na janela do Surface.")
        sys.exit(USE_EXIT_CODE)
    else:
        print("\nO Surface pode fazer isto para voce:")
        for i, option in enumerate(shown, 1):
            print(f"  {i}) {_describe_use_option(option)}")
        if len(options) > len(shown):
            print(f"  (mais {len(options) - len(shown)} combinacoes possiveis nao mostradas)")
        try:
            if len(shown) == 1:
                yes = input("Quer que eu faca essa mudanca e continue? [s/N] ").strip().lower()
                chosen = shown[0] if yes in ("s", "sim", "y", "yes") else None
            else:
                answer = input(f"Digite o numero (1 a {len(shown)}) ou Enter para cancelar: ").strip()
                if answer.isdecimal() and 1 <= int(answer) <= len(shown):
                    chosen = shown[int(answer) - 1]
        except (EOFError, KeyboardInterrupt):
            print()
        if chosen is None:
            print("Cancelado. Nada foi mudado nem instalado.")
            sys.exit(1)

    if not _apply_use_changes(atom, chosen, info, ebuild_path):
        sys.exit(1)


# ---------- kernel x headers x DKMS ----------

def kernel_headers_ok(name, new_version=None):
    """Impede o estrago de 2026-11-14: linux-headers mais novo que o kernel
    faz o hook do DKMS apagar o driver que funcionava e falhar ao montar o
    novo. Vale para <kernel>-headers e, se os headers instalados ja estao
    desencontrados, para pacotes *-dkms."""
    short = name.split("/", 1)[-1]

    def pacman_version(pkg):
        r = run(["pacman", "-Q", pkg])
        return r.stdout.split()[1] if r.returncode == 0 and len(r.stdout.split()) > 1 else None

    if short.endswith("-headers"):
        kernel = short[:-len("-headers")]
        kver = pacman_version(kernel)
        if kver and new_version and kver != new_version:
            print(f"{short}: NAO instalei a versao {new_version}, porque o kernel {kernel} esta na {kver}.")
            print("  As duas versoes precisam ser iguais, senao o driver de video para de funcionar.")
            print("  Para atualizar kernel, headers e driver juntos: sudo pacman -Syu")
            return False
    elif short.endswith("-dkms"):
        for kernel in ("linux", "linux-lts", "linux-zen", "linux-hardened"):
            kver, hver = pacman_version(kernel), pacman_version(f"{kernel}-headers")
            if kver and hver and kver != hver:
                print(f"{short}: NAO instalei, porque {kernel} ({kver}) e {kernel}-headers ({hver}) sao de versoes diferentes.")
                print("  Rode o driver-assistant para acertar isso primeiro.")
                return False
    return True


# ---------- instalacao ----------

def install_pacman(pkgbuild_dir, skip_resolve=False, source_override=None, prefer_backend=None):
    # PKGBUILD e artefato do ecossistema pacman/AUR -- por padrao,
    # dependencia ambigua (existe nos dois lados) das SUAS dependencias
    # tambem fica no AUR, a nao ser que o chamador passe outra preferencia
    # explicita (ex: instalado como PKGBUILD local dentro de uma arvore
    # que originalmente veio do Gentoo, caso raro).
    if prefer_backend is None:
        prefer_backend = "aur"

    pkgbuild_path = os.path.join(os.path.abspath(pkgbuild_dir), "PKGBUILD")
    pkgname_guess = os.path.basename(os.path.abspath(pkgbuild_dir))

    if not check_mask(pkgname_guess):
        sys.exit(2)

    if not skip_resolve and os.path.exists(pkgbuild_path):
        print(f"== Resolvendo dependencias declaradas de {pkgname_guess} ==")
        resolve(pkgbuild_path, "pkgbuild", prefer_backend=prefer_backend)

    staged_dir = stage_for_build(pkgbuild_dir)
    # --nodeps: o pacman so conhece o que ele proprio instalou. Pacotes
    # da base do sistema (bash, glibc, coreutils...) foram construidos
    # fora do pacman/emerge e sempre apareceriam como "faltando" pra ele,
    # mesmo estando genuinamente presentes -- a checagem de verdade ja
    # foi feita acima, por resolve() (ciente da base do sistema + dos
    # dois backends), entao a checagem redundante do makepkg e pulada.
    r = run(["su", BUILD_USER, "-c", "makepkg -f --noconfirm --nodeps"], cwd=staged_dir)
    print(r.stdout)
    if r.returncode != 0:
        print(r.stderr, file=sys.stderr)
        sys.exit(1)

    pkgfiles = glob.glob(os.path.join(staged_dir, "*.pkg.tar.*"))
    if not pkgfiles:
        print("makepkg nao gerou nenhum pacote.", file=sys.stderr)
        sys.exit(1)
    # Quando o makepkg.conf tem "debug" em OPTIONS, pacotes com simbolos de
    # debug separados (<nome>-debug-*) sao gerados DEPOIS do pacote principal
    # -- escolher so por mtime mais recente pegaria sempre o "-debug" (que nao
    # contem o programa de verdade), nunca o pacote principal.
    main_candidates = [p for p in pkgfiles if "-debug-" not in os.path.basename(p)]
    pkgfile = max(main_candidates or pkgfiles, key=os.path.getmtime)

    r = run(["pacman", "-Qpl", pkgfile])
    files = [line.split(maxsplit=1)[1] for line in r.stdout.splitlines() if " " in line]

    r = run(["pacman", "-Qpi", pkgfile])
    info = {l.split(":", 1)[0].strip(): l.split(":", 1)[1].strip()
            for l in r.stdout.splitlines() if ":" in l}
    pkgname = info.get("Name", os.path.basename(pkgfile))
    version = info.get("Version", "")

    if not check_mask(pkgname):
        sys.exit(2)

    conflicts = check_conflicts(files, pkgname)
    if conflicts:
        print(f"CONFLITO: {pkgname} colide com arquivos ja instalados:")
        for f, owner in conflicts:
            print(f"  {f}  (pertence a {owner})")
        print("Instalacao abortada. Resolva manualmente antes de tentar de novo.")
        sys.exit(2)

    # mesmo motivo do --nodeps no makepkg acima -- pacman -U tambem
    # checaria dependencias contra a propria base dele, que nao conhece
    # os pacotes da base do sistema. --nodeps UMA vez so ignora checagem
    # de versao; precisa DUAS vezes (equivalente a -dd) pra ignorar
    # tambem a checagem de existencia da dependencia.
    r = run(["pacman", "-U", "--noconfirm", "--nodeps", "--nodeps", pkgfile])
    print(r.stdout)
    if r.returncode != 0:
        print(r.stderr, file=sys.stderr)
        sys.exit(1)

    reg = load_registry()
    # source_override: usado quando pkgbuild_dir e um clone temporario
    # (ex. AUR) que sera apagado logo em seguida -- guarda uma
    # referencia estavel ("aur:nome") em vez do caminho efemero, pra
    # "surface update" conseguir checar versao nova depois.
    reg[pkgname] = {"backend": "pacman", "source": source_override or pkgbuild_dir, "version": version}
    save_registry(reg)
    print(f"OK: {pkgname} {version} instalado via pacman e registrado.")


def install_emerge(ebuild_path, skip_resolve=False, prefer_backend=None):
    # ebuild e artefato do ecossistema Portage/Gentoo -- mesma logica de
    # install_pacman, espelhada: dependencia ambigua das SUAS dependencias
    # fica no Gentoo por padrao, a nao ser que o chamador diga o contrario.
    if prefer_backend is None:
        prefer_backend = "gentoo"

    ebuild_path = os.path.abspath(ebuild_path)
    basename = os.path.basename(ebuild_path)[: -len(".ebuild")]
    pkgname = basename.rsplit("-", 1)[0]
    category = os.path.basename(os.path.dirname(os.path.dirname(ebuild_path)))

    if not check_mask(pkgname):
        sys.exit(2)

    # antes das dependencias: melhor perguntar logo do que depois de
    # compilar um monte de coisa.
    ensure_required_use(ebuild_path, category, pkgname)

    if not skip_resolve:
        print(f"== Resolvendo dependencias declaradas de {pkgname} ==")
        resolve(ebuild_path, "ebuild", prefer_backend=prefer_backend)

    r = run(["ebuild", ebuild_path, "clean", "install"])
    print(r.stdout)
    if r.returncode != 0:
        print(r.stderr, file=sys.stderr)
        sys.exit(1)

    image_dirs = glob.glob(f"/var/tmp/portage/{category}/{pkgname}-*/image")
    if not image_dirs:
        print("Nao encontrei o diretorio de imagem do ebuild.", file=sys.stderr)
        sys.exit(1)
    image_dir = max(image_dirs, key=os.path.getmtime)

    files = []
    for root, _, fnames in os.walk(image_dir):
        for fn in fnames:
            full = os.path.join(root, fn)
            files.append(os.path.relpath(full, image_dir))

    conflicts = check_conflicts(files, pkgname)
    if conflicts:
        print(f"CONFLITO: {pkgname} colide com arquivos ja instalados:")
        for f, owner in conflicts:
            print(f"  {f}  (pertence a {owner})")
        print("Instalacao abortada. Resolva manualmente antes de tentar de novo.")
        sys.exit(2)

    r = run(["ebuild", ebuild_path, "qmerge"])
    print(r.stdout)
    if r.returncode != 0:
        print(r.stderr, file=sys.stderr)
        sys.exit(1)

    version = basename.rsplit("-", 1)[1] if "-" in basename else ""
    reg = load_registry()
    reg[pkgname] = {"backend": "emerge", "source": ebuild_path, "version": version}
    save_registry(reg)
    print(f"OK: {pkgname} {version} instalado via emerge e registrado.")


def _vercmp_key():
    def cmp(a, b):
        r = run(["vercmp", a, b])
        try:
            return int(r.stdout.strip())
        except (ValueError, AttributeError):
            return 0
    return cmp_to_key(cmp)


def aur_rpc(endpoint, term):
    r = run(["curl", "-s", f"{AUR_RPC}/{endpoint}/{term}"])
    try:
        return json.loads(r.stdout)
    except (json.JSONDecodeError, TypeError):
        return {}


def aur_search(term, limit=15):
    data = aur_rpc("search", term)
    results = data.get("results", []) or []
    results.sort(key=lambda p: p.get("Popularity", 0), reverse=True)
    return [
        {"name": p["Name"], "version": p.get("Version", ""), "description": p.get("Description") or ""}
        for p in results[:limit]
    ]


def aur_info_exact(name):
    data = aur_rpc("info", name)
    results = data.get("results", []) or []
    for p in results:
        if p.get("Name") == name:
            return p
    return None


GENTOO_GIT_URLS = [
    "https://anongit.gentoo.org/git/repo/gentoo.git",
    "https://github.com/gentoo-mirror/gentoo.git",
]
_gentoo_tree_checked = None


def ensure_gentoo_tree():
    """A ISO sai sem a arvore do Gentoo (~600MB) pra ficar menor. Na primeira
    vez que algo precisa dela, clona raso (so o snapshot atual, igual ao
    58-sync-gentoo-tree-inner.sh). Devolve True se a arvore existe no fim."""
    global _gentoo_tree_checked
    if _gentoo_tree_checked is not None:
        return _gentoo_tree_checked
    if os.path.isdir(f"{GENTOO_TREE}/profiles"):
        _gentoo_tree_checked = True
        return True
    if os.geteuid() != 0:
        print("  aviso: arvore do Gentoo ainda nao baixada; rode 'sudo surface update' "
              "uma vez pra baixar (~600MB)", file=sys.stderr)
        _gentoo_tree_checked = False
        return False
    print("Arvore do Gentoo ainda nao existe neste sistema -- baixando (~600MB, uma vez so)...")
    tmp = f"{GENTOO_TREE}.novo"
    os.makedirs(os.path.dirname(GENTOO_TREE), exist_ok=True)
    for url in GENTOO_GIT_URLS:
        shutil.rmtree(tmp, ignore_errors=True)
        r = subprocess.run(["git", "clone", "--depth", "1", url, tmp])
        if r.returncode == 0 and os.path.isdir(f"{tmp}/profiles"):
            if os.path.lexists(GENTOO_TREE):
                shutil.rmtree(GENTOO_TREE, ignore_errors=True)
            os.rename(tmp, GENTOO_TREE)
            print("  arvore do Gentoo pronta.")
            _gentoo_tree_checked = True
            return True
        print(f"  falhou em {url}, tentando o proximo...")
    shutil.rmtree(tmp, ignore_errors=True)
    print("  erro: nao consegui baixar a arvore do Gentoo (sem internet?). "
          "Pacotes do Gentoo ficam indisponiveis ate rodar 'sudo surface update'.", file=sys.stderr)
    _gentoo_tree_checked = False
    return False


def gentoo_search(term, limit=15):
    ensure_gentoo_tree()
    term_low = term.lower()
    hits = []
    for path in glob.glob(f"{GENTOO_TREE}/*/*"):
        if not os.path.isdir(path):
            continue
        pkgname = os.path.basename(path)
        if term_low not in pkgname.lower():
            continue
        category = os.path.basename(os.path.dirname(path))
        ver = gentoo_latest_version(category, pkgname)
        hits.append({"category": category, "name": pkgname, "version": ver or "?"})
        if len(hits) >= limit:
            break
    return hits


def gentoo_latest_version(category, pkgname):
    pkgdir = f"{GENTOO_TREE}/{category}/{pkgname}"
    ebuilds = glob.glob(f"{pkgdir}/{pkgname}-*.ebuild")
    versions = []
    for e in ebuilds:
        v = os.path.basename(e)[len(pkgname) + 1: -len(".ebuild")]
        if v == "9999":
            continue  # ebuild "live" (puxa git HEAD) -- so usa se nao houver release real
        versions.append(v)
    if not versions and ebuilds:
        versions = [os.path.basename(e)[len(pkgname) + 1: -len(".ebuild")] for e in ebuilds]
    if not versions:
        return None
    versions.sort(key=_vercmp_key())
    return versions[-1]


def gentoo_find_exact(name, case_insensitive=False):
    """name pode ser 'pkgname' (procura em todas as categorias) ou
    'categoria/pkgname' (direto). case_insensitive=True e usado pelos
    pacotes registrados retroativamente da base LFS/BLFS, cujo nome
    pode diferir so na capitalizacao do nome real no Gentoo (ex:
    'libx11' aqui vs 'libX11' la)."""
    ensure_gentoo_tree()
    if "/" in name:
        category, pkgname = name.split("/", 1)
        pkgdir = f"{GENTOO_TREE}/{category}/{pkgname}"
        if os.path.isdir(pkgdir):
            return category, pkgname
        return None
    matches = [p for p in glob.glob(f"{GENTOO_TREE}/*/{name}") if os.path.isdir(p)]
    if len(matches) == 1:
        return os.path.basename(os.path.dirname(matches[0])), os.path.basename(matches[0])
    if case_insensitive and not matches:
        name_low = name.lower()
        ci_matches = [p for p in glob.glob(f"{GENTOO_TREE}/*/*")
                      if os.path.isdir(p) and os.path.basename(p).lower() == name_low]
        if len(ci_matches) == 1:
            return os.path.basename(os.path.dirname(ci_matches[0])), os.path.basename(ci_matches[0])
    return None


def repo_find_exact(name):
    """Checa se 'name' existe nos repositorios oficiais do Arch
    (core/extra/etc, configurados de verdade em /etc/pacman.conf --
    nao AUR). Pacote oficial = binario pronto, sem precisar compilar."""
    r = run(["pacman", "-Si", name])
    if r.returncode != 0:
        return None
    info = {l.split(":", 1)[0].strip(): l.split(":", 1)[1].strip()
            for l in r.stdout.splitlines() if ":" in l}
    return info.get("Version")


def repo_search(term, limit=15):
    r = run(["pacman", "-Ss", term])
    if r.returncode != 0:
        return []
    hits = []
    lines = r.stdout.splitlines()
    i = 0
    while i < len(lines) and len(hits) < limit:
        line = lines[i]
        if "/" in line and not line.startswith(" "):
            repo_name, rest = line.split("/", 1)
            parts = rest.split(maxsplit=1)
            pkgname = parts[0]
            version = parts[1].split()[0] if len(parts) > 1 else "?"
            desc = lines[i + 1].strip() if i + 1 < len(lines) else ""
            hits.append({"repo": repo_name, "name": pkgname, "version": version, "description": desc})
            i += 2
        else:
            i += 1
    return hits


def search(term):
    print(f"=== Repositorios oficiais ({term}) ===")
    repo_hits = repo_search(term)
    if not repo_hits:
        print("  (nenhum resultado)")
    for p in repo_hits:
        print(f"  {p['repo']}/{p['name']} ({p['version']}) - {p['description']}")

    print(f"=== AUR ({term}) ===")
    aur_hits = aur_search(term)
    if not aur_hits:
        print("  (nenhum resultado)")
    for p in aur_hits:
        print(f"  {p['name']} ({p['version']}) - {p['description']}")

    print(f"=== Gentoo ({term}) ===")
    gentoo_hits = gentoo_search(term)
    if not gentoo_hits:
        print("  (nenhum resultado)")
    for p in gentoo_hits:
        print(f"  {p['category']}/{p['name']} ({p['version']})")


def install_by_name(name, skip_resolve=False, prefer_backend=None):
    force_aur = name.startswith("aur:")
    if force_aur:
        name = name[len("aur:"):]

    # repositorio oficial (core/extra) tem prioridade: binario pronto,
    # mantido pelos packagers do Arch, sem precisar compilar nada.
    if not force_aur:
        repo_version = repo_find_exact(name)
        if repo_version:
            if not check_mask(name):
                sys.exit(2)
            if not kernel_headers_ok(name, repo_version):
                sys.exit(2)
            print(f"Encontrado no repositorio oficial: {name} {repo_version}")
            r = run(["pacman", "-S", "--noconfirm", name])
            print(r.stdout)
            if r.returncode != 0:
                print(r.stderr, file=sys.stderr)
                sys.exit(1)
            reg = load_registry()
            reg[name] = {"backend": "pacman", "source": "repo:official", "version": repo_version}
            save_registry(reg)
            print(f"OK: {name} {repo_version} instalado do repositorio oficial e registrado.")
            return

    gentoo_hit = None if force_aur else gentoo_find_exact(name)
    aur_hit = aur_info_exact(name) if (force_aur or "/" not in name) else None

    if gentoo_hit and aur_hit:
        # Ambiguo de verdade (existe nos dois) so vira erro interativo
        # quando foi o PROPRIO usuario que digitou esse nome (prefer_backend
        # None, nenhum pacote pai no meio). Quando isso aparece resolvendo
        # dependencia de outro pacote, o pacote pai dita o ecossistema --
        # nunca para o fluxo pra perguntar (dependencia nao e interativa).
        if prefer_backend == "aur":
            print(f"'{name}': existe no AUR e em {gentoo_hit[0]}/{gentoo_hit[1]} da arvore do Gentoo -- usando AUR (pacote pai e do AUR).")
            gentoo_hit = None
        elif prefer_backend == "gentoo":
            print(f"'{name}': existe no AUR e em {gentoo_hit[0]}/{gentoo_hit[1]} da arvore do Gentoo -- usando Gentoo (pacote pai e do Gentoo).")
            aur_hit = None
        else:
            print(f"Ambiguo: '{name}' existe no AUR e em {gentoo_hit[0]}/{gentoo_hit[1]} da arvore do Gentoo.")
            print(f"Especifique: 'aur:{name}' ou '{gentoo_hit[0]}/{gentoo_hit[1]}'.")
            sys.exit(2)

    if gentoo_hit:
        category, pkgname = gentoo_hit
        ver = gentoo_latest_version(category, pkgname)
        if not ver:
            print(f"{category}/{pkgname}: nenhum ebuild encontrado.")
            sys.exit(1)
        ebuild_path = f"{GENTOO_TREE}/{category}/{pkgname}/{pkgname}-{ver}.ebuild"
        print(f"Encontrado na arvore do Gentoo: {category}/{pkgname}-{ver}")
        install_emerge(ebuild_path, skip_resolve=skip_resolve, prefer_backend="gentoo")
        return

    if aur_hit:
        print(f"Encontrado no AUR: {name} ({aur_hit.get('Version', '?')}) - {aur_hit.get('Description', '')}")
        # diretorio proprio, fora do BUILD_STAGING -- install_pacman() ja
        # faz sua propria copia pra dentro do BUILD_STAGING via
        # stage_for_build(); clonar direto la dentro com o mesmo nome
        # causa colisao (a copia apaga o clone antes de copiar dele).
        import tempfile
        clone_dir = tempfile.mkdtemp(prefix=f"surface-aur-{name}-")
        r = run(["git", "clone", "--depth", "1", f"{AUR_GIT}/{name}.git", clone_dir])
        if r.returncode != 0:
            print(r.stderr, file=sys.stderr)
            sys.exit(1)
        try:
            install_pacman(clone_dir, skip_resolve=skip_resolve, source_override=f"aur:{name}", prefer_backend="aur")
        finally:
            shutil.rmtree(clone_dir, ignore_errors=True)
        return

    print(f"'{name}' nao encontrado (nome exato) no AUR nem na arvore do Gentoo.")
    print(f"Tente 'surface search {name}' pra ver candidatos proximos.")
    sys.exit(1)


def remove(pkgname, purge=False):
    reg = load_registry()
    info = reg.get(pkgname)
    if not info:
        print(f"{pkgname}: nao rastreado pelo surface.")
        print("(se foi instalado por fora -- pacman/emerge direto, ou e da base do")
        print(" sistema -- o surface nao sabe como remove-lo; use pacman -R ou")
        print(" emerge --unmerge diretamente.)")
        sys.exit(1)

    backend = info["backend"]
    if backend == "pacman":
        args = ["pacman", "-R", "--noconfirm"]
        if purge:
            # -n: nao guarda .pacsave dos arquivos de config; -s: remove
            # tambem as dependencias que ficaram sem uso (equivalente ao
            # "autoremove" do apt).
            args += ["-n", "-s"]
        args.append(pkgname)
        r = run(args)
    elif backend == "emerge":
        # usa o atomo completo (categoria/nome) guardado no source,
        # pra nao depender de resolucao ambigua por nome sozinho.
        source = info.get("source", "")
        m = re.search(rf"/({'[a-z0-9-]+'})/{re.escape(pkgname)}/[^/]+\.ebuild$", source)
        atom = f"{m.group(1)}/{pkgname}" if m else pkgname
        r = run(["emerge", "--unmerge", "--quiet", atom])
        if r.returncode == 0 and purge:
            # limpa dependencias orfas que ninguem mais usa
            dep = run(["emerge", "--depclean", "--quiet"])
            print(dep.stdout)
    else:
        print(f"{pkgname}: backend desconhecido '{backend}'.", file=sys.stderr)
        sys.exit(1)

    print(r.stdout)
    if r.returncode != 0:
        print(r.stderr, file=sys.stderr)
        sys.exit(1)

    del reg[pkgname]
    save_registry(reg)
    print(f"OK: {pkgname} {'purgado' if purge else 'removido'} e desregistrado.")


def clean():
    freed = []

    if os.path.isdir(BUILD_STAGING):
        before = run(["du", "-sh", BUILD_STAGING]).stdout.split()[0] if os.listdir(BUILD_STAGING) else "0"
        shutil.rmtree(BUILD_STAGING, ignore_errors=True)
        os.makedirs(BUILD_STAGING, exist_ok=True)
        freed.append(f"  staging de build (pacman): {before} liberados")

    distdir = "/var/cache/distfiles"
    if os.path.isdir(distdir) and os.listdir(distdir):
        before = run(["du", "-sh", distdir]).stdout.split()[0]
        for entry in os.listdir(distdir):
            full = os.path.join(distdir, entry)
            shutil.rmtree(full, ignore_errors=True) if os.path.isdir(full) else os.remove(full)
        freed.append(f"  fontes baixadas pelo emerge (distfiles): {before} liberados")

    portage_tmp = "/var/tmp/portage"
    if os.path.isdir(portage_tmp) and os.listdir(portage_tmp):
        before = run(["du", "-sh", portage_tmp]).stdout.split()[0]
        shutil.rmtree(portage_tmp, ignore_errors=True)
        os.makedirs(portage_tmp, exist_ok=True)
        freed.append(f"  resíduo de build do emerge (/var/tmp/portage, builds incompletos): {before} liberados")

    binpkgs = "/var/cache/binpkgs"
    if os.path.isdir(binpkgs) and os.listdir(binpkgs):
        before = run(["du", "-sh", binpkgs]).stdout.split()[0]
        for entry in os.listdir(binpkgs):
            full = os.path.join(binpkgs, entry)
            shutil.rmtree(full, ignore_errors=True) if os.path.isdir(full) else os.remove(full)
        freed.append(f"  pacotes binarios em cache do emerge: {before} liberados")

    if freed:
        print("Limpeza concluida:")
        print("\n".join(freed))
    else:
        print("Nada pra limpar -- caches ja estavam vazios.")


def update(pkgname=None, sync_tree=True):
    if sync_tree and not os.path.isdir(f"{GENTOO_TREE}/profiles"):
        ensure_gentoo_tree()  # recem-clonada = ja atualizada, nao precisa de pull
    elif sync_tree:
        print("Sincronizando arvore do Gentoo...")
        # BUG REAL encontrado 2026-11-07 (disco real do usuario): git se
        # recusa a mexer no repo com "detected dubious ownership" sempre
        # que o dono do diretorio nao bate com o usuario rodando o
        # comando (ex: clone original feito como root via chroot, sync
        # rodando como outro contexto depois) -- protecao de seguranca
        # do proprio git (CVE-2022-24765), nao bug do Surface. Registra a
        # excecao antes do pull -- checa se ja existe primeiro, porque
        # "--add" duplica a linha a cada chamada em vez de ser idempotente.
        already = run(["git", "config", "--global", "--get-all", "safe.directory"])
        if GENTOO_TREE not in already.stdout.splitlines():
            run(["git", "config", "--global", "--add", "safe.directory", GENTOO_TREE])
        r = run(["git", "-C", GENTOO_TREE, "pull", "--ff-only"])
        if r.returncode != 0:
            print(f"  aviso: sync falhou ({r.stderr.strip()}), seguindo com a arvore local atual")
        else:
            print(f"  {r.stdout.strip() or 'ja estava atualizada'}")

    reg = load_registry()
    targets = {pkgname: reg[pkgname]} if pkgname else reg
    if pkgname and pkgname not in reg:
        print(f"{pkgname}: nao rastreado pelo surface.")
        sys.exit(1)

    updated = 0
    for name, info in list(targets.items()):
        backend = info["backend"]
        current = info.get("version", "")

        if backend == "emerge":
            source = info.get("source", "")
            m = re.search(r"/([a-z0-9-]+)/" + re.escape(name) + r"/[^/]+\.ebuild$", source)
            if not m:
                print(f"{name}: nao consigo identificar a categoria Gentoo, pulando")
                continue
            category = m.group(1)
            latest = gentoo_latest_version(category, name)
            if not latest:
                print(f"{name}: nenhum ebuild encontrado na arvore (removido upstream?), pulando")
                continue
            if version_satisfies(current, ">=", latest):
                print(f"{name}: {current} ja e a mais recente ({latest})")
                continue
            print(f"{name}: {current} -> {latest}, atualizando...")
            ebuild_path = f"{GENTOO_TREE}/{category}/{name}/{name}-{latest}.ebuild"
            install_emerge(ebuild_path, skip_resolve=True)
            updated += 1

        elif backend == "pacman":
            source = info.get("source", "")
            if source == "repo:official":
                if not check_mask(name):
                    continue
                latest = repo_find_exact(name)
                if not latest:
                    print(f"{name}: nao encontrado mais no repositorio oficial, pulando")
                    continue
                if version_satisfies(current, ">=", latest):
                    print(f"{name}: {current} ja e a mais recente ({latest})")
                    continue
                if not kernel_headers_ok(name, latest):
                    continue
                print(f"{name}: {current} -> {latest}, atualizando do repositorio oficial...")
                r = run(["pacman", "-S", "--noconfirm", name])
                if r.returncode != 0:
                    print(r.stderr, file=sys.stderr)
                    continue
                info["version"] = latest
                reg[name] = info
                save_registry(reg)
                updated += 1
                continue
            if source.startswith("base-retroactive:"):
                # a maioria dos pacotes da base LFS/BLFS tambem existe
                # na arvore oficial do Gentoo (so com nome as vezes
                # capitalizado diferente) -- se achar, usa o mesmo
                # caminho de update de um pacote emerge normal, o que
                # faz ele virar um pacote de verdade, rastreado por
                # arquivo, a partir dessa primeira atualizacao real.
                hit = gentoo_find_exact(name, case_insensitive=True)
                if not hit:
                    print(f"{name}: registro retroativo da base LFS/BLFS, sem receita de build conhecida (nao encontrado na arvore do Gentoo tambem) -- atualize manualmente")
                    continue
                category, gentoo_name = hit
                if not check_mask(name):
                    continue  # ja imprime o aviso de mask, so pula pro proximo
                latest = gentoo_latest_version(category, gentoo_name)
                if not latest:
                    print(f"{name}: achado em {category}/{gentoo_name} na arvore, mas sem ebuild de versao real la, pulando")
                    continue
                if version_satisfies(current, ">=", latest):
                    print(f"{name}: {current} ja e a mais recente ({latest}) [via {category}/{gentoo_name}]")
                    continue
                print(f"{name}: {current} -> {latest}, atualizando via {category}/{gentoo_name} (Gentoo)...")
                ebuild_path = f"{GENTOO_TREE}/{category}/{gentoo_name}/{gentoo_name}-{latest}.ebuild"
                install_emerge(ebuild_path, skip_resolve=True)
                # a partir daqui o pacote e dono de verdade via emerge
                # (install_emerge ja registrou sob gentoo_name, que pode
                # diferir em capitalizacao do nome retroativo antigo) --
                # limpa o registro pacman --dbonly velho (sem arquivo
                # nenhum de verdade) pra nao sobrar entrada fantasma
                # duplicada em pacman -Q.
                run(["pacman", "-R", "--dbonly", "--noconfirm", name])
                if gentoo_name != name:
                    fresh_reg = load_registry()
                    fresh_reg.pop(name, None)
                    save_registry(fresh_reg)
                updated += 1
                continue
            if not source.startswith("aur:"):
                print(f"{name}: instalado de PKGBUILD local ({source}), surface nao sabe checar versao nova -- atualize manualmente")
                continue
            aur_name = source[len("aur:"):]
            aur_hit = aur_info_exact(aur_name)
            if not aur_hit:
                print(f"{name}: nao encontrado mais no AUR, pulando")
                continue
            latest = aur_hit.get("Version", "")
            if version_satisfies(current, ">=", latest):
                print(f"{name}: {current} ja e a mais recente ({latest})")
                continue
            print(f"{name}: {current} -> {latest}, atualizando...")
            install_by_name(f"aur:{aur_name}", skip_resolve=True)
            updated += 1

    print(f"\n{updated} pacote(s) atualizado(s).")


def status(pkgname=None):
    reg = load_registry()
    if pkgname:
        info = reg.get(pkgname)
        print(json.dumps(info, indent=2) if info else f"{pkgname}: nao rastreado pelo surface")
    else:
        print(json.dumps(reg, indent=2, sort_keys=True))


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        print("Uso:")
        print("  surface search <termo>")
        print("  surface install <nome> [--skip-resolve]     (busca exata: AUR ou Gentoo)")
        print("  surface install-pacman <dir-com-PKGBUILD> [--skip-resolve]")
        print("  surface install-emerge <caminho-do.ebuild> [--skip-resolve]")
        print("  surface remove <pacote>")
        print("  surface purge <pacote>                      (remove + limpa config/deps orfas)")
        print("  surface update [pacote]                     (sem argumento = checa tudo)")
        print("  surface clean                                (limpa cache/residuo de build)")
        print("  surface resolve <PKGBUILD-ou-ebuild>         (so relatorio, nunca instala)")
        print("  surface status [pacote]")
        print("  surface mask <pacote> <motivo | conflito:x,y,z>")
        print("  surface unmask <pacote>")
        sys.exit(1)

    for arg in [a for a in sys.argv[1:] if a.startswith("--apply-use=")]:
        atom, _, changes = arg[len("--apply-use="):].partition("=")
        APPLY_USE[atom] = changes
        sys.argv.remove(arg)

    cmd = sys.argv[1]
    if cmd == "search":
        search(sys.argv[2])
    elif cmd == "install":
        skip = "--skip-resolve" in sys.argv
        install_by_name(sys.argv[2], skip_resolve=skip)
    elif cmd == "install-pacman":
        skip = "--skip-resolve" in sys.argv
        install_pacman(sys.argv[2], skip_resolve=skip)
    elif cmd == "install-emerge":
        skip = "--skip-resolve" in sys.argv
        install_emerge(sys.argv[2], skip_resolve=skip)
    elif cmd == "remove":
        remove(sys.argv[2], purge=False)
    elif cmd == "purge":
        remove(sys.argv[2], purge=True)
    elif cmd == "update":
        update(sys.argv[2] if len(sys.argv) > 2 else None)
    elif cmd == "clean":
        clean()
    elif cmd == "resolve":
        path = sys.argv[2]
        kind = "pkgbuild" if os.path.basename(path).upper() == "PKGBUILD" else "ebuild"
        resolve(path, kind, install_missing=False)
    elif cmd == "status":
        status(sys.argv[2] if len(sys.argv) > 2 else None)
    elif cmd == "mask":
        mask_add(sys.argv[2], sys.argv[3])
    elif cmd == "unmask":
        mask_remove(sys.argv[2])
    else:
        print(f"Comando desconhecido: {cmd}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
