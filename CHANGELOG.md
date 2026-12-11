# Changelog

Formato baseado em [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/).
Mudanças em contratos de módulos (inputs/outputs) devem ser marcadas com **[CONTRATO]**.

## [Não publicado]

### Adicionado
- `implantacoes/somos/hml.tfvars`: ambiente de homologação separado do dev ([ADR-0013](docs/adr/0013-arquitetura-de-referencia-v4.md)), com o mesmo dimensionamento e o WAF bloqueando; o workflow modelo implanta o branch `release` no environment `hml`.
- Estrutura inicial do repositório, padrões de contribuição e rastreabilidade.
- ADRs:
  - 0001 (registro de decisões);
  - 0002 (arquitetura enxuta);
  - 0003 (Terraform);
  - 0004 e 0005 (estado remoto; contas e ambientes), com status `Proposta`;
  - 0006 (conta dedicada na organização Jump);
  - 0007 (código white label e implantações por cliente);
  - 0008 (baseline de governança).
- Levantamento somente leitura da conta 314448366971 ([docs/arquitetura/levantamento-conta-2026-11-30.md](docs/arquitetura/levantamento-conta-2026-11-30.md)).
- Módulos genéricos: `s3-bucket`, `rede`, `certificado`, `alb`, `computacao`, `banco-dados`, `ecr`, `segredos`, `cicd`, `observabilidade`.
- Stacks `baseline-conta` e `aplicacao`.
- `implantacoes/_modelo` e `implantacoes/somos`; `scripts/tf.sh`.
- Modelos para o repositório da aplicação em `templates/aplicacao`: buildspec, appspec e scripts de deploy.
- Contrato infra ↔ aplicação e runbook de implantação.
- Pendências PEND-001 a PEND-020.
- ADR-0009: política de tags obrigatórias (`Projeto`, `Cliente`, `CentroDeCusto`, `Responsavel` + automáticas), com `scripts/verificar_tags.py` (bloqueante no plan) e `scripts/auditar_tags.py` (auditoria na conta).
- Tags nos recursos implícitos: route table principal e NACL padrão da VPC, log groups do RDS, segredo mestre do RDS e ENIs das instâncias.

- ADR-0010: **arquivo único por ambiente** (`implantacoes/<cliente>/<ambiente>.tfvars`), lido pelas 3 stacks; `scripts/tf.sh <arquivo> <stack> <comando>` deriva o bucket e as chaves de estado.

- ADR-0011: `CentroDeCusto` deixou de ser tag obrigatória (`Projeto`, `Cliente`, `Responsavel`).
- `scripts/prontidao.py`: relatório do que falta antes de provisionar (bloqueante × provisório), por stack; executado antes de todo `plan`.
- `implantacoes/somos/prd.tfvars` e dimensionamento de `dev.tfvars` conforme a estimativa de custos ([docs/custos/estimativa-2026-11-30.md](docs/custos/estimativa-2026-11-30.md)).
- Módulo `banco-dados`: liga/desliga agendado opcional (EventBridge Scheduler).
- Orçamento de US$ 470/mês com alertas para Erika e Wesley; alarmes para os mesmos e-mails.
- `docs/estado-atual.md`: ponto de entrada do projeto.
- Pendência PEND-021 (divergência de custo D1).
- Pendência PEND-022 (AMI fixa de produção).
- ADR-0012 (`Proposta`): senha fixa do banco, gerada pelo Terraform e fora do plano e do estado (atributos write-only).
- Pendência PEND-023 (execução das migrações de banco), já resolvida pela ADR-0012.
- ADR-0013 (`Proposta`): arquitetura de referência v4.0, substituindo a ADR-0002, com o [diagrama v4.0](docs/arquitetura/diagramas/arquitetura-aws-v4.webp) e a [estimativa de custos de 2026-12-09](docs/custos/estimativa-2026-12-09.md).
- Pendências PEND-024 a PEND-028 (Datadog, Veracode, ambiente hml, orçamento e reservas da Cogna).

- Regras numeradas R1 a R11 (`CONTRIBUTING.md`), contrato do arquivo de ambiente, `scripts/verificar_repositorio.py`, CI de validação no GitHub, template de PR e CODEOWNERS.

### Alterado
- Documentação alinhada à revisão do desenho: IdP corporativo sem nome definido (PEND-006) e backend .NET com Java como alternativa (PEND-010). O WAF continua, embora não apareça no desenho.
- Documentação alinhada à arquitetura v4.0: visão geral (componentes, ambientes e riscos), README, estado atual e rastreabilidade dos módulos `alb`, `banco-dados`, `computacao` e `rede`.
- Ajustes da revisão:
  - `somos/dev.tfvars` e `hml.tfvars`: `maxima = 2` (também no agendamento da manhã), para o instance refresh subir a instância nova antes de tirar a antiga;
  - stack `conta`: versões antigas dos logs do CloudTrail expiram 30 dias depois de virarem não correntes;
  - módulo `banco-dados`: snapshot final com nome único por instância e logs de consultas lentas sem os valores dos parâmetros (`log_parameter_max_length = 0`);
  - módulo `computacao`: nomes e valores de `variaveis_ambiente` validados (sem quebra de linha);
  - `templates/aplicacao`: `iniciar.sh` e `validar.sh` leem o `ambiente.env` linha a linha, sem `source`.
- **[CONTRATO]** Datadog ([ADR-0013](docs/adr/0013-arquitetura-de-referencia-v4.md)), desligado até a PEND-024:
  - módulo `computacao`: nova entrada `datadog`; o agente é instalado no boot com a chave lida do Secrets Manager;
  - arquivo de ambiente: `observabilidade.datadog` (`habilitar`, `site`, `coletar_logs`), que cria o segredo `<prefixo>/<ambiente>/datadog`, e `governanca_conta.datadog` (`external_id`), que cria na stack `conta` a role de integração só de leitura (output `datadog_role_arn`);
  - aplicação: nova variável `APP_SERVICO`; o `iniciar.sh` aplica as tags `env`, `service` e `version` no contêiner.
- **[CONTRATO]** Módulo `observabilidade`: nova entrada obrigatória `asg_nome` e alarme `alb-sem-alvos-saudaveis` (nenhuma instância saudável por 10 min com o ASG ligado).
- **[CONTRATO]** Entrega pelo **GitHub Actions** no lugar do CodePipeline ([ADR-0013](docs/adr/0013-arquitetura-de-referencia-v4.md)):
  - módulo `cicd`: removidos CodePipeline, CodeBuild, CodeConnections e as entradas `repositorio`, `arquitetura`, `tipo_computacao_build`, `aprovacao_manual` e `retencao_logs_dias`; nova entrada `github` e role assumida por OIDC; outputs `pipeline_nome`, `conexao_arn` e `conexao_status` substituídos por `github_role_arn` e `prefixo_revisoes`;
  - arquivo de ambiente: `cicd` passa a ter `repositorio` e `github_environment` (saem `provedor_repositorio`, `repositorio_id`, `branch`, `conexao_arn`, `buildspec` e `aprovacao_manual`); aprovação manual e branch ficam no environment do GitHub;
  - stack `conta`: provedor OIDC do GitHub (`governanca_conta.criar_provedor_oidc_github`, padrão `true`); a stack `aplicacao` exige que ele exista;
  - stack `aplicacao`: output `pipeline` substituído por `github_actions`;
  - aplicação: `buildspec.yml` substituído por `.github/workflows/entrega.yml` em `templates/aplicacao`, com etapa reservada ao Veracode (PEND-025).
- Módulo `ecr`: a imagem implantada recebe a tag `implantado-*` e não expira pela contagem geral (nova entrada `manter_imagens_implantadas`, padrão 10).
- ADR-0013 aceita (2026-12-10): a ADR-0002 passa a `Substituída por ADR-0013` e a [estimativa de 2026-12-09](docs/custos/estimativa-2026-12-09.md) passa a valer.
- **[CONTRATO]** Novo módulo `waf` (AWS WAF no ALB: regras gerenciadas da AWS, limite por IP, logs com cookie e authorization ocultados) e campo `acesso.waf` no arquivo de ambiente, **ligado por padrão** ([ADR-0013](docs/adr/0013-arquitetura-de-referencia-v4.md)). `somos/dev.tfvars` em `modo = "contar"`; `somos/prd.tfvars` bloqueando. Novo output `waf` na stack `aplicacao`.
- `implantacoes/somos/prd.tfvars` conforme a arquitetura v4.0 ([ADR-0013](docs/adr/0013-arquitetura-de-referencia-v4.md)): RDS Multi-AZ, 2 instâncias fixas (1 por zona) e até 3 com escalonamento, 1 NAT Gateway por zona.
- **[CONTRATO]** Aplicação: a senha do banco (`BANCO_SEGREDO_ARN`, segredo `<prefixo>/<ambiente>/banco`) deixa de ser rotacionada pelo RDS. É fixa, gerada pelo Terraform, e só muda quando `banco.versao_senha` é incrementada.
- **[CONTRATO]** Arquivo de ambiente: novo campo `banco.versao_senha` (padrão `1`). Módulo `banco-dados`: novas entradas `versao_senha` e `nome_segredo`; o segredo mestre passa a ser criado pelo Terraform.
- Terraform mínimo: 1.11 (atributos write-only); novo provider `hashicorp/random` (>= 3.7).
- **[CONTRATO]** Stack `aplicacao`: `armazenamento.dias_retencao_artefatos` passa de 180 dias para `null` (nunca expira), para não apagar a revisão que as instâncias novas baixam.
- **[CONTRATO]** Módulo `computacao`: `capacidade` (`minima`, `maxima`, `desejada`) passa a valer só na criação do grupo, para um `apply` fora do horário não religar ambientes desligados pela agenda. Alteração posterior: ver runbook.
- Módulo `computacao`: o instance refresh sobe a instância nova antes de encerrar a antiga (100% a 200% de capacidade saudável), para não derrubar ambientes com 1 instância.
- README reescrito.
- Contrato de módulos movido para `docs/contratos/contrato-modulos.md`.
- `prd.tfvars`: a 2ª instância sobe **só sob demanda** (escalonamento por CPU), sem agendamento.
- Repositório normalizado para LF (`.gitattributes`).
- **[CONTRATO]** `baseline-conta`: as variáveis `orcamento`, `cloudtrail` e `habilitar_guardduty` foram agrupadas em `governanca_conta`.
- `comum.tfvars`, `backend.hcl` e `baseline.tfvars` foram removidos (substituídos pelo arquivo único).
- Bootstrap passou a usar estado local isolado por conta (`.estado-local/<conta>/`), executado via `scripts/tf.sh`.
- **[CONTRATO]** `banco-dados`: a variável `sg_origem_ids` (lista) foi substituída por `sg_origem` (mapa de chave fixa).
- **[CONTRATO]** Stacks e bootstrap: a variável `tags` passou a exigir `CentroDeCusto` e `Responsavel` (configurável por `tags_obrigatorias`).
- `scripts/tf.sh apply` só aceita plano salvo.
- `infra/bootstrap` passou a ser white label: prefixo e tags vêm das implantações; inclui `allowed_account_ids`.
- Organização de pastas `infra/envs/` substituída por `infra/stacks/` + `implantacoes/` (ADR-0007).
- `.gitignore` passou a versionar `implantacoes/**/*.tfvars` (sem segredos).

### Nada provisionado
- Nenhum `apply` foi executado. Validação feita só com `terraform validate` e `plan` de teste (estado local descartado).
