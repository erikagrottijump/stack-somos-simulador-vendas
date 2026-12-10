# Contrato infraestrutura ↔ aplicação

O que a infraestrutura **garante** à aplicação e o que a aplicação **precisa cumprir** para rodar nela. Mudar qualquer item é quebra de contrato: exige alinhamento com o líder técnico e registro `[CONTRATO]` no CHANGELOG.

## 1. O que a aplicação entrega

| Item | Requisito |
|---|---|
| Imagem | `Dockerfile` na raiz do repositório. A imagem escuta HTTP na porta `APP_PORTA` (padrão 8080) |
| Arquitetura | Igual à configurada em `computacao.arquitetura` (`x86_64` ou `arm64`) |
| Health check | `GET ${APP_HEALTH_CHECK}` (padrão `/health`) responde 2xx/3xx **sem autenticação** e sem depender de serviços externos lentos |
| Estado | Sem estado local (stateless): arquivos em S3, dados no RDS. Instâncias podem ser substituídas a qualquer momento |
| Logs | Escritos em stdout/stderr (vão para o CloudWatch via driver `awslogs`) |
| Deploy | `.github/workflows/entrega.yml`, `appspec.yml` e `scripts/` conforme [templates/aplicacao](../../templates/aplicacao/), com um environment do GitHub por ambiente ([ADR-0013](../adr/0013-arquitetura-de-referencia-v4.md)) |
| Migrações de banco | Responsabilidade da aplicação, idempotentes (executadas no start ou em etapa própria) |

## 2. O que a infraestrutura fornece

### Variáveis de ambiente do contêiner
Origem: `/etc/aplicacao/ambiente.env`, gerado no boot da instância. São todas **não secretas**. Formato `CHAVE=valor`, um por linha, **sem aspas**: o mesmo arquivo é usado pelo `docker --env-file`, que não as remove. Os scripts de deploy leem o arquivo linha a linha, sem `source`, para que espaços e caracteres especiais não sejam interpretados pelo shell.

| Variável | Conteúdo |
|---|---|
| `AWS_REGION` | Região AWS |
| `APP_AMBIENTE` | Nome do ambiente (`dev`, `hml`, `prd`...) |
| `APP_SERVICO` | Nome do serviço (prefixo do projeto), usado na tag `service` do Datadog |
| `APP_PORTA` | Porta que a aplicação deve escutar |
| `APP_HEALTH_CHECK` | Caminho do health check |
| `APP_LOG_GROUP` | Log group do CloudWatch |
| `APP_BUCKET_DOCUMENTOS` | Bucket S3 de entradas, templates, PDFs e exportações |
| `APP_SEGREDOS_PREFIXO` | Prefixo dos segredos da aplicação no Secrets Manager (ex.: `<prefixo>/<ambiente>/`) |
| `BANCO_HOST`, `BANCO_PORTA`, `BANCO_NOME` | Conexão PostgreSQL |
| `BANCO_SEGREDO_ARN` | Segredo (JSON `username`/`password`) do usuário mestre. Senha **fixa**, gerada pelo Terraform ([ADR-0012](../adr/0012-senha-fixa-do-banco-fora-do-estado.md)) |
| *(extras)* | `aplicacao.variaveis_extras` do `.tfvars` do ambiente |

### Segredos
- A aplicação lê segredos **em tempo de execução** via SDK, usando a role da instância. Nunca devem ir para disco, imagem ou variável de ambiente fixa.
- A senha do banco só muda quando a infraestrutura a troca ([runbook](../operacao/runbook-implantacao.md#trocar-a-senha-do-banco)). Mesmo assim, a aplicação deve **reler o segredo ao falhar a autenticação**; se não reler, precisa ser reiniciada após a troca.
- Segredos da aplicação: `${APP_SEGREDOS_PREFIXO}<nome>`, com os nomes definidos em `aplicacao.segredos` (ex.: `crm`).

### Conexão com o banco
- TLS obrigatório (`sslmode=require` ou superior). O CA é `rds-ca-rsa2048-g1`.

### Autenticação (ALB + OIDC)
- Toda requisição chega **já autenticada** pelo ALB no IdP corporativo.
- Cabeçalhos: `x-amzn-oidc-identity` (sub), `x-amzn-oidc-accesstoken`, `x-amzn-oidc-data` (JWT).
- A aplicação **deve validar a assinatura** do `x-amzn-oidc-data` (chave pública regional do ELB, `kid` no cabeçalho do JWT) e conferir o `signer` (ARN do ALB) antes de confiar nas claims.
- Perfis e alçadas vêm do mapeamento das claims de grupo do IdP (PEND-006).
- Logout: limpar o cookie de sessão do ALB (`<prefixo>-<ambiente>-sessao-*`) e redirecionar para o logout do IdP.

### Permissões da role da instância
- ECR (pull), CloudWatch Logs (escrita), S3 de documentos (ler, gravar, apagar, listar), segredos listados (leitura).
- Qualquer outra necessidade (ex.: SQS, SES) é mudança de infraestrutura e exige ADR.

### Rede
- Saída para a internet via NAT (IPs fixos: output `nat_ips_publicos`), útil para liberação no CRM.
- Timeout de requisição no ALB: 120 s (`tempo_ocioso_segundos`).
