#!/usr/bin/env python3
"""
Empacota retroativamente os pacotes de base do R2 Linux (LFS/BLFS, os
que basectl nao consegue reconstruir automaticamente -- sem script de
build isolado) como PKGBUILDs minimos, registrados via
`pacman -U --dbonly` (so grava metadado no banco, nao toca em arquivo
nenhum do sistema). Isso da ao Surface rastreamento unificado de
versao pra todo o sistema, sem reconstruir nada agora.

Design: o registro inicial NAO reivindica posse de nenhum arquivo (nao
ha como saber com confianca quais arquivos cada pacote da base LFS/BLFS
ocupa, retroativamente). A primeira vez que "surface update <pkg>" for
rodado de verdade nesse pacote no futuro, ele faz uma instalacao real
via makepkg (baixa fonte, compila, pacman -U completo) e o pacote vira
totalmente rastreado por arquivo dali em diante -- esse registro aqui
e so um "marcador de versao" inicial.

Pacotes risk_tier=core-toolchain sao mascarados automaticamente no
Surface apos o registro (reusa o mecanismo de mask ja existente) --
'surface update'/'install' nesses exige desmascarar primeiro.
"""
import json
import os
import re
import subprocess
import shutil
import sys

MANIFEST_PATH = "/var/lib/surface/base-manifest.json"
REGISTRY_PATH = "/var/lib/surface/registry.json"
MASK_PATH = "/etc/surface/package.mask"
STAGING = "/tmp/base-wrap-staging"
BUILD_USER = "pkgbuilder"


def run(cmd, **kw):
    return subprocess.run(cmd, text=True, capture_output=True, **kw)


def load_json(path, default):
    if os.path.exists(path):
        with open(path) as f:
            return json.load(f)
    return default


def save_json(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        json.dump(data, f, indent=2, sort_keys=True, ensure_ascii=False)


def main():
    manifest = load_json(MANIFEST_PATH, {})
    registry = load_json(REGISTRY_PATH, {})

    targets = {k: v for k, v in manifest.items() if not v.get("built_by_script")}
    print(f"Pacotes-alvo (sem script de build isolado): {len(targets)}")

    shutil.rmtree(STAGING, ignore_errors=True)
    os.makedirs(STAGING, exist_ok=True)
    run(["chown", "-R", f"{BUILD_USER}:{BUILD_USER}", STAGING])
    run(["chmod", "755", STAGING])

    ok, failed, skipped = [], [], []

    for i, (name, entry) in enumerate(sorted(targets.items()), 1):
        version = entry["version"]
        desc = (entry.get("notes") or "").strip() or f"Pacote base do R2 Linux (LFS/BLFS, {entry.get('risk_tier','?')})"
        desc = desc.replace('"', "'")[:200]

        if name in registry:
            skipped.append(name)
            continue

        pkgdir = os.path.join(STAGING, name)
        os.makedirs(pkgdir, exist_ok=True)
        pkgbuild = f'''pkgname={name}
pkgver={version}
pkgrel=1
pkgdesc="{desc}"
arch=("x86_64")
license=("custom")
source=()
package() {{
  :
}}
'''
        with open(os.path.join(pkgdir, "PKGBUILD"), "w") as f:
            f.write(pkgbuild)
        run(["chown", "-R", f"{BUILD_USER}:{BUILD_USER}", pkgdir])

        r = run(["su", BUILD_USER, "-c", "makepkg -f --noconfirm"], cwd=pkgdir)
        if r.returncode != 0:
            failed.append((name, "makepkg", r.stderr.strip()[-300:]))
            continue

        pkgfiles = [f for f in os.listdir(pkgdir) if f.endswith((".pkg.tar.zst", ".pkg.tar.gz", ".pkg.tar.xz"))]
        if not pkgfiles:
            failed.append((name, "sem-pkgfile", ""))
            continue
        pkgfile = os.path.join(pkgdir, pkgfiles[0])

        r = run(["pacman", "-U", "--dbonly", "--noconfirm", pkgfile])
        if r.returncode != 0:
            failed.append((name, "pacman-dbonly", r.stderr.strip()[-300:]))
            continue

        registry[name] = {
            "backend": "pacman",
            "source": f"base-retroactive:{name}",
            "version": version,
            "origin": "base-manifest",
            "risk_tier": entry.get("risk_tier"),
        }
        ok.append(name)

        if i % 25 == 0:
            print(f"  ... {i}/{len(targets)} processados")

    save_json(REGISTRY_PATH, registry)
    shutil.rmtree(STAGING, ignore_errors=True)

    print(f"\nOK: {len(ok)} registrados")
    print(f"Pulados (ja no registro): {len(skipped)}")
    print(f"Falharam: {len(failed)}")
    for name, stage, err in failed:
        print(f"  {name} ({stage}): {err}")

    # mascara os core-toolchain -- reusa o mecanismo de mask do proprio
    # surface, pra "surface update"/"install" nesses exigir desmascarar
    # primeiro (mesma logica de risco do basectl, agora tambem aqui).
    core = [name for name in ok if manifest.get(name, {}).get("risk_tier") == "core-toolchain"]
    mask_entries = load_json(MASK_PATH, None)
    masked = 0
    lines = []
    if os.path.exists(MASK_PATH):
        with open(MASK_PATH) as f:
            lines = f.read().splitlines()
    existing_masked = {line.split("|", 1)[0] for line in lines if line and not line.startswith("#")}
    for name in core:
        if name in existing_masked:
            continue
        lines.append(f"{name}|core-toolchain: altissimo risco, atualizar so via basectl --i-understand-the-risk ou seguindo o livro LFS/BLFS")
        masked += 1
    os.makedirs(os.path.dirname(MASK_PATH), exist_ok=True)
    with open(MASK_PATH, "w") as f:
        f.write("\n".join(lines) + ("\n" if lines else ""))

    print(f"\nMascarados (core-toolchain): {masked} de {len(core)} candidatos")


if __name__ == "__main__":
    main()
