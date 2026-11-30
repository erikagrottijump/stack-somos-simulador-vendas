# Modelos para o repositório da aplicação

Arquivos que o **repositório da aplicação** deve conter para ser entregue pelo pipeline do módulo [`cicd`](../../infra/modules/cicd/).
Copie para a raiz do repositório da aplicação e ajuste só o necessário. O contrato completo está em [docs/contratos/contrato-aplicacao.md](../../docs/contratos/contrato-aplicacao.md).

| Arquivo | Executado por | Função |
|---|---|---|
| `buildspec.yml` | CodeBuild | Gera a imagem Docker, publica no ECR com tag imutável e empacota a revisão de deploy |
| `appspec.yml` | Agente CodeDeploy (EC2) | Define os hooks do deploy |
| `scripts/parar.sh` | hook `ApplicationStop` | Remove o contêiner em execução |
| `scripts/iniciar.sh` | hook `ApplicationStart` | Baixa a imagem e inicia o contêiner com o ambiente e os logs da infraestrutura |
| `scripts/validar.sh` | hook `ValidateService` | Aguarda o health check responder; falha dispara rollback |

Pré-requisito: um `Dockerfile` na raiz do repositório da aplicação, gerando uma imagem que escuta em `APP_PORTA`.
