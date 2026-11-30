#!/bin/bash
# Hook ValidateService: aguarda o health check responder. Falha => rollback automático do CodeDeploy.
set -euo pipefail

set -a
source /etc/aplicacao/ambiente.env
set +a

URL="http://localhost:${APP_PORTA}${APP_HEALTH_CHECK}"

for tentativa in $(seq 1 40); do
  if curl -fsS -o /dev/null --max-time 5 "$URL"; then
    echo "Aplicação saudável em $URL (tentativa $tentativa)"
    exit 0
  fi
  sleep 5
done

echo "Health check falhou: $URL" >&2
docker logs --tail 100 aplicacao >&2 || true
exit 1
