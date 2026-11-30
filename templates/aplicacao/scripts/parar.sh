#!/bin/bash
# Hook ApplicationStop: remove o contêiner atual (se existir).
set -euo pipefail
docker rm -f aplicacao 2>/dev/null || true
