#!/bin/bash
# Hook ApplicationStart: inicia a versão da imagem gerada pelo build.
set -euo pipefail

# Contrato da infraestrutura (gerado pelo Terraform no boot da instância). Lido linha a linha,
# sem interpretação do shell: o mesmo arquivo serve ao "docker --env-file", que não remove aspas.
while IFS='=' read -r chave valor; do
  [ -n "$chave" ] && export "$chave=$valor"
done < /etc/aplicacao/ambiente.env

# Imagem gerada pelo workflow de entrega (.github/workflows/entrega.yml).
source /opt/aplicacao/revisao/imagem.env

REGISTRO="${IMAGEM_URI%%/*}"
aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$REGISTRO"
docker pull "$IMAGEM_URI"

docker rm -f aplicacao 2>/dev/null || true
# Tags unificadas do Datadog (env, service, version): sem agente na instância, são ignoradas.
VERSAO="${IMAGEM_URI##*:}"
docker run -d \
  --name aplicacao \
  --restart unless-stopped \
  --label com.datadoghq.tags.env="$APP_AMBIENTE" \
  --label com.datadoghq.tags.service="${APP_SERVICO:-aplicacao}" \
  --label com.datadoghq.tags.version="$VERSAO" \
  -e DD_ENV="$APP_AMBIENTE" -e DD_SERVICE="${APP_SERVICO:-aplicacao}" -e DD_VERSION="$VERSAO" \
  -p "${APP_PORTA}:${APP_PORTA}" \
  --env-file /etc/aplicacao/ambiente.env \
  --log-driver awslogs \
  --log-opt awslogs-region="$AWS_REGION" \
  --log-opt awslogs-group="$APP_LOG_GROUP" \
  --log-opt awslogs-stream="$(hostname)" \
  "$IMAGEM_URI"

# Limpa imagens antigas para não esgotar o disco.
docker image prune -af --filter "until=72h" >/dev/null || true
