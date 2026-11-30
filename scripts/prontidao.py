#!/usr/bin/env python3
"""Relatório de prontidão de um arquivo de ambiente: o que falta antes de provisionar.

Uso:
    python3 scripts/prontidao.py implantacoes/somos/dev.tfvars [bootstrap|conta|aplicacao]

Sem stack, avalia o arquivo inteiro. Com stack, considera só as variáveis usadas por ela:
  bootstrap -> conta e tags | conta -> + governanca_conta | aplicacao -> conta, tags e ambiente

Lê as marcações PEND-NNN do arquivo e cruza com docs/pendencias.md:
  - BLOQUEANTE : valor ainda é "PEND-NNN", ou o comentário contém "BLOQUEANTE".
                 O plan não é executado (e as validações do Terraform o reprovariam).
  - PROVISÓRIO : há um valor válido em uso, mas a decisão ainda não foi confirmada.
                 O plan pode ser executado; o valor pode mudar depois.

Saída: 0 = pronto para plan; 1 = há bloqueantes; 2 = erro de uso.
"""
import os
import re
import sys

PEND = re.compile(r"PEND-(\d{3})")
VARIAVEL_TOPO = re.compile(r"^([a-z_]+)\s*=")

COMUNS = {"conta_aws_id", "regiao", "prefixo", "tags", "tags_obrigatorias"}
STACKS = ("bootstrap", "conta", "aplicacao")


def usada_pela_stack(variavel, stack):
    if stack is None or variavel is None:
        return True
    if stack == "bootstrap":
        return variavel in COMUNS
    if stack == "conta":
        return variavel in COMUNS | {"governanca_conta"}
    return variavel != "governanca_conta"  # aplicacao


def carregar_pendencias(raiz):
    caminho = os.path.join(raiz, "docs", "pendencias.md")
    pend = {}
    if not os.path.exists(caminho):
        return pend
    for linha in open(caminho, encoding="utf-8"):
        if linha.startswith("| PEND-"):
            # | ID | Pendência | Impacto | Responsável | Fonte | Status | Resolução |
            col = [c.strip() for c in linha.strip().strip("|").split("|")]
            pend[col[0]] = {"descricao": col[1], "responsavel": col[3], "fonte": col[4], "status": col[5]}
    return pend


def main():
    for fluxo in (sys.stdout, sys.stderr):
        try:
            fluxo.reconfigure(encoding="utf-8")
        except AttributeError:
            pass

    args = sys.argv[1:]
    if not args or len(args) > 2 or not os.path.isfile(args[0]) or (len(args) == 2 and args[1] not in STACKS):
        print(__doc__, file=sys.stderr)
        return 2

    arquivo = args[0]
    stack = args[1] if len(args) == 2 else None
    raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    pendencias = carregar_pendencias(raiz)

    bloqueantes, provisorios = {}, {}
    variavel = None
    for n, linha in enumerate(open(arquivo, encoding="utf-8"), start=1):
        topo = VARIAVEL_TOPO.match(linha)
        if topo:
            variavel = topo.group(1)
        ids = {f"PEND-{m}" for m in PEND.findall(linha)}
        if not ids or not usada_pela_stack(variavel, stack):
            continue
        codigo, _, comentario = linha.partition("#")
        for pid in ids:
            bloqueia = f'"{pid}"' in codigo or "BLOQUEANTE" in comentario.upper()
            (bloqueantes if bloqueia else provisorios).setdefault(pid, []).append((n, linha.strip()))

    for pid in bloqueantes:  # bloqueante prevalece
        provisorios.pop(pid, None)

    print(f"Prontidão: {arquivo} | " + (f"stack: {stack}" if stack else "todas as stacks") + "\n")

    def imprimir(titulo, grupo):
        print(f"{titulo} ({len(grupo)})")
        if not grupo:
            print("  nenhuma\n")
            return
        for pid in sorted(grupo):
            info = pendencias.get(pid)
            print(f"  {pid}: {info['descricao'] if info else '(não registrada em docs/pendencias.md)'}")
            if info:
                print(f"      responsável: {info['responsavel']} | resposta: {info['fonte']} | status: {info['status']}")
            for n, texto in grupo[pid]:
                print(f"      linha {n}: {texto}")
        print()

    imprimir("BLOQUEANTES: resolver antes do plan", bloqueantes)
    imprimir("PROVISÓRIOS: valor em uso, decisão a confirmar", provisorios)

    nao_registradas = sorted(p for p in set(bloqueantes) | set(provisorios) if p not in pendencias)
    if nao_registradas:
        print(f"ATENÇÃO: pendências sem registro em docs/pendencias.md: {', '.join(nao_registradas)}\n")

    if bloqueantes:
        print("RESULTADO: NÃO PRONTO para provisionar.")
        return 1
    print("RESULTADO: PRONTO para plan (revise os provisórios).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
