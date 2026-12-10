#!/bin/bash
# Hook ApplicationStart: inicia a versão da imagem gerada pelo build.
set -euo pipefail

# Contrato da infraestrutura (gerado pelo Terraform no boot da instância).
set -a
source /etc/aplicacao/ambiente.env
set +a

# Imagem gerada pelo workflow de entrega (.github/workflows/entrega.yml).
source /opt/aplicacao/revisao/imagem.env

REGISTRO="${IMAGEM_URI%%/*}"
aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$REGISTRO"
docker pull "$IMAGEM_URI"

docker rm -f aplicacao 2>/dev/null || true
docker run -d \
  --name aplicacao \
  --restart unless-stopped \
  -p "${APP_PORTA}:${APP_PORTA}" \
  --env-file /etc/aplicacao/ambiente.env \
  --log-driver awslogs \
  --log-opt awslogs-region="$AWS_REGION" \
  --log-opt awslogs-group="$APP_LOG_GROUP" \
  --log-opt awslogs-stream="$(hostname)" \
  "$IMAGEM_URI"

# Limpa imagens antigas para não esgotar o disco.
docker image prune -af --filter "until=72h" >/dev/null || true
