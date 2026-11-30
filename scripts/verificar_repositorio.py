#!/usr/bin/env python3
"""Verifica as regras do repositório (CONTRIBUTING.md). Não acessa a AWS.

Uso:
    python3 scripts/verificar_repositorio.py

Executado localmente antes de abrir PR e pelo GitHub Actions em todo PR (.github/workflows/validacao.yml).

Regras verificadas:
  R2  Código white label: nenhum dado de cliente (conta, prefixo, cliente) em infra/
  R3  Nenhum segredo ou estado versionado (tfstate, tfplan, chaves)
  R4  Todo PEND-NNN usado em implantacoes/ está registrado em docs/pendencias.md
  R5  Toda ADR está no índice docs/adr/README.md
  R6  Todo módulo tem README com as seções do contrato
  R8  terraform fmt e validate em todas as raízes
  --  Scripts sem erro de sintaxe; links internos da documentação válidos
Saída: 0 = todas as regras atendidas; 1 = há violações.
"""
import glob
import os
import re
import shutil
import subprocess
import sys

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAIZES_TERRAFORM = ["infra/bootstrap", "infra/stacks/baseline-conta", "infra/stacks/aplicacao"]
SECOES_MODULO = ["## Responsabilidade", "## Rastreabilidade", "## Garantias"]

falhas = []


def falha(regra, msg):
    falhas.append(f"[{regra}] {msg}")


def ler(caminho):
    return open(os.path.join(RAIZ, caminho), encoding="utf-8").read()


def arquivos(padrao):
    return [os.path.relpath(p, RAIZ).replace("\\", "/") for p in glob.glob(os.path.join(RAIZ, padrao), recursive=True)
            if "/.terraform" not in p.replace("\\", "/")]


def rodar(cmd, cwd=RAIZ):
    r = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)
    return r.returncode, (r.stdout + r.stderr).strip()


def r2_white_label():
    proibidos = set()
    for tfvars in arquivos("implantacoes/*/*.tfvars"):
        if "/_modelo/" in tfvars:
            continue
        texto = ler(tfvars)
        for chave in ("conta_aws_id", "prefixo"):
            m = re.search(rf'^{chave}\s*=\s*"([^"]+)"', texto, re.M)
            if m and not m.group(1).startswith("PEND-"):
                proibidos.add(m.group(1))
        m = re.search(r'^\s*Cliente\s*=\s*"([^"]+)"', texto, re.M)
        if m:
            proibidos.add(m.group(1))
    for codigo in arquivos("infra/**/*.tf") + arquivos("infra/**/*.tftpl"):
        texto = ler(codigo).lower()
        for valor in proibidos:
            if re.search(rf"(?<![a-z0-9]){re.escape(valor.lower())}(?![a-z0-9])", texto):
                falha("R2", f"{codigo} contém dado de cliente '{valor}' (mover para implantacoes/)")


def r3_sem_segredos():
    _, versionados = rodar(["git", "ls-files"])
    for f in versionados.splitlines():
        if re.search(r"(\.tfstate(\.|$)|\.tfplan$|\.pem$|\.key$|(^|/)\.env$)", f):
            falha("R3", f"arquivo sensível versionado: {f}")
    padrao = re.compile(r"(AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY-----|aws_secret_access_key)")
    for f in versionados.splitlines():
        if f.endswith((".png", ".pdf")) or not os.path.isfile(os.path.join(RAIZ, f)):
            continue
        if f == "scripts/verificar_repositorio.py":
            continue
        if padrao.search(open(os.path.join(RAIZ, f), encoding="utf-8", errors="ignore").read()):
            falha("R3", f"possível segredo em {f}")


def r4_pendencias():
    registradas = set(re.findall(r"^\| (PEND-\d{3}) \|", ler("docs/pendencias.md"), re.M))
    for tfvars in arquivos("implantacoes/**/*.tfvars"):
        for pid in sorted(set(re.findall(r"PEND-\d{3}", ler(tfvars)))):
            if pid not in registradas:
                falha("R4", f"{tfvars} usa {pid}, que não está em docs/pendencias.md")


def r5_indice_adr():
    indice = ler("docs/adr/README.md")
    for adr in arquivos("docs/adr/[0-9][0-9][0-9][0-9]-*.md"):
        nome = os.path.basename(adr)
        if nome.startswith("0000"):
            continue
        if f"({nome})" not in indice:
            falha("R5", f"{adr} não está no índice docs/adr/README.md")


def r6_contrato_modulos():
    for pasta in sorted(glob.glob(os.path.join(RAIZ, "infra/modules/*/"))):
        nome = os.path.basename(os.path.normpath(pasta))
        readme = os.path.join(pasta, "README.md")
        if not os.path.exists(readme):
            falha("R6", f"módulo {nome} sem README.md")
            continue
        texto = open(readme, encoding="utf-8").read()
        for secao in SECOES_MODULO:
            if secao not in texto:
                falha("R6", f"módulo {nome}: README sem a seção '{secao}'")
        for tf in glob.glob(os.path.join(pasta, "*.tf")):
            conteudo = open(tf, encoding="utf-8").read()
            for bloco in re.findall(r'(?:variable|output) "[^"]+" \{.*?\n\}', conteudo, re.S):
                if "description" not in bloco:
                    falha("R6", f"{os.path.relpath(tf, RAIZ)}: {bloco.splitlines()[0]} sem description")


def r8_terraform():
    if not shutil.which("terraform"):
        falha("R8", "terraform não encontrado no PATH")
        return
    codigo, saida = rodar(["terraform", "fmt", "-check", "-recursive", "infra"])
    if codigo != 0:
        falha("R8", f"terraform fmt: arquivos fora do padrão:\n{saida}")
    for raiz in RAIZES_TERRAFORM:
        env = dict(os.environ, TF_DATA_DIR=os.path.join(RAIZ, raiz, ".terraform-validacao"))
        r = subprocess.run(["terraform", "init", "-backend=false", "-input=false", "-no-color"],
                           cwd=os.path.join(RAIZ, raiz), capture_output=True, text=True, env=env)
        if r.returncode != 0:
            falha("R8", f"{raiz}: terraform init falhou:\n{r.stderr.strip()}")
            continue
        r = subprocess.run(["terraform", "validate", "-no-color"], cwd=os.path.join(RAIZ, raiz),
                           capture_output=True, text=True, env=env)
        if r.returncode != 0:
            falha("R8", f"{raiz}: terraform validate falhou:\n{(r.stdout + r.stderr).strip()}")


def scripts_e_links():
    for py in arquivos("scripts/*.py"):
        codigo, saida = rodar([sys.executable, "-m", "py_compile", py])
        if codigo != 0:
            falha("--", f"{py}: {saida}")
    if shutil.which("bash"):
        for sh in arquivos("scripts/*.sh") + arquivos("templates/**/*.sh"):
            codigo, saida = rodar(["bash", "-n", sh])
            if codigo != 0:
                falha("--", f"{sh}: {saida}")
    for md in arquivos("**/*.md"):
        for alvo in re.findall(r"\]\(([^)#\s]+)", ler(md)):
            if alvo.startswith(("http://", "https://", "mailto:")):
                continue
            if not os.path.exists(os.path.normpath(os.path.join(RAIZ, os.path.dirname(md), alvo))):
                falha("--", f"{md}: link quebrado -> {alvo}")


def main():
    for fluxo in (sys.stdout, sys.stderr):
        try:
            fluxo.reconfigure(encoding="utf-8")
        except AttributeError:
            pass

    etapas = [
        ("R2 white label", r2_white_label),
        ("R3 segredos e estado", r3_sem_segredos),
        ("R4 pendências registradas", r4_pendencias),
        ("R5 índice de ADRs", r5_indice_adr),
        ("R6 contrato dos módulos", r6_contrato_modulos),
        ("R8 terraform fmt/validate", r8_terraform),
        ("-- scripts e links", scripts_e_links),
    ]
    for nome, etapa in etapas:
        antes = len(falhas)
        etapa()
        print(f"{'OK  ' if len(falhas) == antes else 'FALHA'} {nome}")

    if falhas:
        print(f"\n{len(falhas)} violação(ões):", file=sys.stderr)
        for f in falhas:
            print(f"  - {f}", file=sys.stderr)
        return 1
    print("\nTodas as regras verificadas foram atendidas.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
