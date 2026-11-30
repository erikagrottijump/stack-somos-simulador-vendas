#!/usr/bin/env python3
"""Verifica se TODO recurso que suporta tags, no plano Terraform, recebe as tags obrigatórias (ADR-0009).

Uso:
    terraform show -json plano.tfplan > plano.json
    terraform providers schema -json > schema.json
    python3 scripts/verificar_tags.py plano.json schema.json

As chaves obrigatórias são lidas do próprio plano (variável tags_obrigatorias), somadas às
tags automáticas do produto (Ambiente, GerenciadoPor, Stack).
O suporte a tags vem do schema do provider (atributo tags_all), sem lista manual de exceções.

Saída: 0 = conforme; 1 = há recursos sem tags obrigatórias; 2 = erro de uso.
"""
import json
import sys

TAGS_AUTOMATICAS = ["Ambiente", "GerenciadoPor", "Stack"]
TIPOS_LANCAMENTO = ["instance", "volume", "network-interface"]  # o que o ASG cria a partir do launch template


def carregar(caminho):
    with open(caminho, encoding="utf-8") as f:
        return json.load(f)


def tipos_com_tags(schema):
    tipos = set()
    for provedor in schema.get("provider_schemas", {}).values():
        for tipo, definicao in provedor.get("resource_schemas", {}).items():
            if "tags_all" in definicao.get("block", {}).get("attributes", {}):
                tipos.add(tipo)
    return tipos


def faltantes(tags, obrigatorias):
    tags = tags or {}
    return [t for t in obrigatorias if not str(tags.get(t, "")).strip()]


def main():
    for fluxo in (sys.stdout, sys.stderr):
        try:
            fluxo.reconfigure(encoding="utf-8")
        except AttributeError:
            pass

    if len(sys.argv) != 3:
        print(__doc__, file=sys.stderr)
        return 2

    plano = carregar(sys.argv[1])
    taggeaveis = tipos_com_tags(carregar(sys.argv[2]))

    obrigatorias = plano.get("variables", {}).get("tags_obrigatorias", {}).get("value", [])
    if not obrigatorias:
        print("ERRO: variável tags_obrigatorias não encontrada no plano.", file=sys.stderr)
        return 2
    obrigatorias = list(dict.fromkeys(obrigatorias + TAGS_AUTOMATICAS))

    problemas, verificados, sem_suporte = [], 0, {}

    for rc in plano.get("resource_changes", []):
        if rc.get("mode") != "managed":
            continue
        depois = (rc.get("change") or {}).get("after")
        if depois is None:  # recurso sendo destruído
            continue
        tipo, endereco = rc["type"], rc["address"]
        desconhecido = (rc.get("change") or {}).get("after_unknown") or {}

        if tipo in taggeaveis:
            verificados += 1
            if desconhecido.get("tags_all") is True:
                problemas.append((endereco, "tags_all só conhecido no apply (não verificável)"))
            else:
                falta = faltantes(depois.get("tags_all"), obrigatorias)
                if falta:
                    problemas.append((endereco, "faltam: " + ", ".join(falta)))

            if tipo == "aws_launch_template":
                specs = {s.get("resource_type"): s.get("tags") for s in depois.get("tag_specifications") or []}
                for alvo in TIPOS_LANCAMENTO:
                    falta = faltantes(specs.get(alvo), obrigatorias)
                    if falta:
                        problemas.append((f"{endereco} [tag_specifications:{alvo}]", "faltam: " + ", ".join(falta)))

        elif tipo == "aws_autoscaling_group":
            verificados += 1
            tags = {t["key"]: t["value"] for t in depois.get("tag") or [] if t.get("propagate_at_launch")}
            falta = faltantes(tags, obrigatorias)
            if falta:
                problemas.append((endereco, "tags propagadas faltando: " + ", ".join(falta)))

        else:
            sem_suporte[tipo] = sem_suporte.get(tipo, 0) + 1

    print(f"Tags obrigatórias: {', '.join(obrigatorias)}")
    print(f"Recursos com suporte a tags verificados: {verificados}")
    print("Tipos sem suporte a tags (configurações/associações, sem custo próprio):")
    for tipo in sorted(sem_suporte):
        print(f"  - {tipo} ({sem_suporte[tipo]})")

    if problemas:
        print(f"\nREPROVADO: {len(problemas)} recurso(s) sem as tags obrigatórias:", file=sys.stderr)
        for endereco, motivo in problemas:
            print(f"  - {endereco}: {motivo}", file=sys.stderr)
        return 1

    print("\nAPROVADO: todos os recursos com suporte a tags recebem as tags obrigatórias.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
