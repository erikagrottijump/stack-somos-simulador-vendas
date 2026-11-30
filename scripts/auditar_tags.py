#!/usr/bin/env python3
"""Auditoria de tags na conta (somente leitura). Complementa o verificar_tags.py (ADR-0009).

O verificador de plano só enxerga o que o Terraform cria. Esta auditoria lista, na conta e região,
recursos SEM as tags obrigatórias, incluindo os criados pela AWS ou manualmente
(ex.: segredo da senha do RDS, segredo do OIDC, log groups automáticos).

Uso:
    AWS_PROFILE=<perfil> python3 scripts/auditar_tags.py --regiao us-east-1 \
        --obrigatorias Projeto,Cliente,Responsavel,Ambiente,GerenciadoPor

Fontes consultadas:
  - Resource Groups Tagging API (recursos que têm ou já tiveram tags)
  - CloudWatch Logs (todos os log groups)
  - Secrets Manager (todos os segredos)
Saída: 0 = conforme; 1 = há recursos não conformes.
"""
import argparse
import json
import subprocess
import sys


def aws(*args, regiao):
    saida = subprocess.run(
        ["aws", *args, "--region", regiao, "--output", "json", "--no-cli-pager"],
        capture_output=True, text=True, check=True,
    ).stdout
    return json.loads(saida) if saida.strip() else {}


def faltantes(tags, obrigatorias):
    return [t for t in obrigatorias if not str(tags.get(t, "")).strip()]


def main():
    for fluxo in (sys.stdout, sys.stderr):
        try:
            fluxo.reconfigure(encoding="utf-8")
        except AttributeError:
            pass

    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--regiao", required=True)
    parser.add_argument("--obrigatorias", default="Projeto,Cliente,Responsavel,Ambiente,GerenciadoPor")
    args = parser.parse_args()
    obrig = [t.strip() for t in args.obrigatorias.split(",") if t.strip()]

    achados = {}  # arn -> motivo

    # 1. Tagging API
    for r in aws("resourcegroupstaggingapi", "get-resources", regiao=args.regiao).get("ResourceTagMappingList", []):
        tags = {t["Key"]: t["Value"] for t in r.get("Tags", [])}
        falta = faltantes(tags, obrig)
        if falta:
            achados[r["ResourceARN"]] = falta

    # 2. Log groups (podem ser criados automaticamente por serviços, sem tags)
    for g in aws("logs", "describe-log-groups", regiao=args.regiao).get("logGroups", []):
        arn = g["arn"].removesuffix(":*")
        tags = aws("logs", "list-tags-for-resource", "--resource-arn", arn, regiao=args.regiao).get("tags", {})
        falta = faltantes(tags, obrig)
        if falta:
            achados[arn] = falta

    # 3. Segredos (o RDS e o runbook criam segredos fora do Terraform)
    for s in aws("secretsmanager", "list-secrets", regiao=args.regiao).get("SecretList", []):
        tags = {t["Key"]: t["Value"] for t in s.get("Tags", [])}
        falta = faltantes(tags, obrig)
        if falta:
            achados[s["ARN"]] = falta

    print(f"Região: {args.regiao} | Tags obrigatórias: {', '.join(obrig)}")
    if not achados:
        print("CONFORME: nenhum recurso encontrado sem as tags obrigatórias.")
        return 0

    print(f"NÃO CONFORME: {len(achados)} recurso(s):")
    for arn in sorted(achados):
        print(f"  - {arn}\n      faltam: {', '.join(achados[arn])}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
