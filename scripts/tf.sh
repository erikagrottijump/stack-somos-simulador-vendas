#!/usr/bin/env bash
# Executa o Terraform a partir do ARQUIVO ÚNICO do ambiente (ADR-0010).
#
# Uso:  scripts/tf.sh <arquivo-do-ambiente> <stack> <comando> [argumentos do terraform]
#   arquivo-do-ambiente : ex.: implantacoes/somos/dev.tfvars
#   stack               : bootstrap | conta | aplicacao
#   comando             : prontidao | init | plan | apply | output | state | ...
#
# Exemplos:
#   AWS_PROFILE=simvendas scripts/tf.sh implantacoes/somos/dev.tfvars bootstrap init
#   AWS_PROFILE=simvendas scripts/tf.sh implantacoes/somos/dev.tfvars bootstrap plan -out=bootstrap.tfplan
#   AWS_PROFILE=simvendas scripts/tf.sh implantacoes/somos/dev.tfvars aplicacao apply dev.tfplan
#
# Tudo o que muda entre ambientes vem do arquivo: conta, região, prefixo, ambiente, tags.
# Derivados automaticamente:
#   bucket de estado : <prefixo>-tfstate-<conta_aws_id>-<regiao>
#   chave de estado  : bootstrap -> local (.estado-local/<conta>/bootstrap.tfstate)
#                      conta     -> conta/baseline.tfstate
#                      aplicacao -> ambientes/<ambiente>/aplicacao.tfstate
set -euo pipefail

raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
command -v cygpath >/dev/null 2>&1 && raiz="$(cygpath -m "$raiz")" # Git Bash no Windows
# Python 3 que realmente executa (no Windows, "python3" pode ser só o atalho da Microsoft Store).
py=""
for candidato in python3 python py; do
  if command -v "$candidato" >/dev/null 2>&1 && "$candidato" -c "import sys; sys.exit(sys.version_info < (3, 8))" >/dev/null 2>&1; then
    py="$candidato"; break
  fi
done
[[ -n "$py" ]] || { echo "Python 3.8+ não encontrado (necessário para ler o arquivo e verificar tags)." >&2; exit 1; }

arquivo="${1:?informe o arquivo do ambiente (ex.: implantacoes/somos/dev.tfvars)}"
stack_nome="${2:?informe a stack: bootstrap | conta | aplicacao}"
comando="${3:?informe o comando terraform}"
shift 3

[[ -f "$arquivo" ]] || { echo "Arquivo não encontrado: $arquivo" >&2; exit 1; }
arquivo="$(cd "$(dirname "$arquivo")" && pwd)/$(basename "$arquivo")"
command -v cygpath >/dev/null 2>&1 && arquivo="$(cygpath -m "$arquivo")"

# Lê os identificadores do arquivo (atribuições simples de topo: chave = "valor").
ler() {
  "$py" - "$arquivo" "$1" <<'PY'
import re, sys
texto = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r'^' + re.escape(sys.argv[2]) + r'\s*=\s*"([^"]*)"', texto, re.M)
print(m.group(1) if m else "")
PY
}
conta="$(ler conta_aws_id)"; regiao="$(ler regiao)"; prefixo="$(ler prefixo)"; ambiente="$(ler ambiente)"
for par in "conta_aws_id:$conta" "regiao:$regiao" "prefixo:$prefixo" "ambiente:$ambiente"; do
  [[ -n "${par#*:}" ]] || { echo "Valor de '${par%%:*}' não encontrado em $arquivo" >&2; exit 1; }
done

if [[ ! "$conta" =~ ^[0-9]{12}$ && "$comando" != "prontidao" ]]; then
  echo "conta_aws_id ainda não definida em $arquivo (valor: $conta). Veja: $py scripts/prontidao.py $arquivo" >&2
  exit 1
fi

bucket="${prefixo}-tfstate-${conta}-${regiao}"
case "$stack_nome" in
  bootstrap) stack="$raiz/infra/bootstrap";            chave="" ;;
  conta)     stack="$raiz/infra/stacks/baseline-conta"; chave="conta/baseline.tfstate" ;;
  aplicacao) stack="$raiz/infra/stacks/aplicacao";      chave="ambientes/${ambiente}/aplicacao.tfstate" ;;
  *) echo "Stack inválida: $stack_nome (use bootstrap | conta | aplicacao)" >&2; exit 1 ;;
esac

# Diretório de trabalho separado por conta+ambiente+stack: nunca reaproveita estado de outro.
export TF_DATA_DIR="$stack/.terraform-${conta}-${ambiente}-${stack_nome}"

echo ">> arquivo=$(basename "$(dirname "$arquivo")")/$(basename "$arquivo") stack=$stack_nome conta=$conta ambiente=$ambiente perfil=${AWS_PROFILE:-<padrão>}" >&2

case "$comando" in
  init)
    if [[ "$stack_nome" == "bootstrap" ]]; then
      mkdir -p "$raiz/.estado-local/$conta"
      terraform -chdir="$stack" init -backend-config="path=$raiz/.estado-local/$conta/bootstrap.tfstate" "$@"
    else
      terraform -chdir="$stack" init \
        -backend-config="bucket=$bucket" \
        -backend-config="key=$chave" \
        -backend-config="region=$regiao" \
        -backend-config="encrypt=true" \
        -backend-config="use_lockfile=true" "$@"
    fi
    ;;
  prontidao)
    "$py" "$raiz/scripts/prontidao.py" "$arquivo" "$stack_nome"
    ;;
  plan)
    # Prontidão: com pendência bloqueante no arquivo, o plan nem é executado.
    if ! "$py" "$raiz/scripts/prontidao.py" "$arquivo" "$stack_nome" >"${TMPDIR:-/tmp}/prontidao.$$" 2>&1; then
      cat "${TMPDIR:-/tmp}/prontidao.$$" >&2; rm -f "${TMPDIR:-/tmp}/prontidao.$$"
      echo ">> plan cancelado: resolva as pendências BLOQUEANTES acima (docs/pendencias.md)." >&2
      exit 1
    fi
    rm -f "${TMPDIR:-/tmp}/prontidao.$$"
    terraform -chdir="$stack" plan -var-file="$arquivo" "$@"

    # Política de tags (ADR-0009): todo plano salvo é verificado; reprovado => não aplicar.
    arquivo_plano=""
    for arg in "$@"; do [[ "$arg" == -out=* ]] && arquivo_plano="${arg#-out=}"; done
    if [[ -n "$arquivo_plano" ]]; then
      tmp="$(mktemp -d)"
      terraform -chdir="$stack" show -json "$arquivo_plano" > "$tmp/plano.json"
      terraform -chdir="$stack" providers schema -json > "$tmp/schema.json"
      "$py" "$raiz/scripts/verificar_tags.py" "$tmp/plano.json" "$tmp/schema.json"
      rm -rf "$tmp"
    else
      echo ">> AVISO: use 'plan -out=<arquivo>' para verificar a política de tags antes do apply." >&2
    fi
    ;;
  apply)
    # Só aplica plano salvo (o Terraform recusa -var-file junto com plano salvo).
    if [[ $# -gt 0 && "${@: -1}" != -* ]]; then
      terraform -chdir="$stack" apply "$@"
    else
      echo "Recusado: aplique um plano salvo e verificado (scripts/tf.sh <arquivo> $stack_nome plan -out=<plano>)." >&2
      exit 1
    fi
    ;;
  destroy|import|refresh|console)
    terraform -chdir="$stack" "$comando" -var-file="$arquivo" "$@"
    ;;
  *)
    terraform -chdir="$stack" "$comando" "$@"
    ;;
esac
