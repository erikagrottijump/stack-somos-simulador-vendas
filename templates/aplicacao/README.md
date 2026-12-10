# Modelos para o repositório da aplicação

Arquivos que o **repositório da aplicação** (no GitHub) deve conter para ser entregue nos ambientes da AWS ([ADR-0013](../../docs/adr/0013-arquitetura-de-referencia-v4.md)).
Copie para a raiz do repositório da aplicação, mantendo os caminhos, e ajuste só o necessário. O contrato completo está em [docs/contratos/contrato-aplicacao.md](../../docs/contratos/contrato-aplicacao.md).

| Arquivo | Executado por | Função |
|---|---|---|
| `.github/workflows/entrega.yml` | GitHub Actions | Testes, análise do Veracode, imagem no ECR com tag imutável, revisão no S3, deploy pelo CodeDeploy e marcação da imagem implantada |
| `appspec.yml` | Agente CodeDeploy (EC2) | Define os hooks do deploy |
| `scripts/parar.sh` | hook `ApplicationStop` | Remove o contêiner em execução |
| `scripts/iniciar.sh` | hook `ApplicationStart` | Baixa a imagem e inicia o contêiner com o ambiente e os logs da infraestrutura |
| `scripts/validar.sh` | hook `ValidateService` | Aguarda o health check responder; falha dispara rollback |

Pré-requisitos no repositório da aplicação:
- `Dockerfile` na raiz, gerando uma imagem que escuta em `APP_PORTA`.
- Opcional: `scripts/testes.sh`, executado pelo job `testes`.
- Um environment do GitHub por ambiente da AWS, com as variáveis do output `github_actions` da stack `aplicacao` ([runbook](../../docs/operacao/runbook-implantacao.md#configurar-o-github-actions)).

Fluxo: push em `develop` implanta no environment `dev`; em `release`, no `hml`; em `main`, no `prd` (após aprovação, se configurada). Ajuste o mapeamento no campo `environment` do job `entrega` se os branches forem outros.
