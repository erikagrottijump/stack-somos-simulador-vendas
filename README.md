# Simulador Integrado de Vendas: infraestrutura AWS

[![Validação](https://github.com/erikagrottijump/stack-somos-simulador-vendas/actions/workflows/validacao.yml/badge.svg)](.github/workflows/validacao.yml)

Infraestrutura como código (Terraform) do **Simulador Integrado de Vendas**: a aplicação web que substitui o simulador Excel/VBA na construção de cenários comerciais B2B/B2C, DRE e propostas.

O código é **white label** e **replicável**:
- `infra/` é genérico, sem nenhum dado de cliente;
- cada ambiente é descrito por **um único arquivo**;
- toda decisão está registrada.

Primeiro cliente: **SOMOS Educação (Cogna)**.

> **Chegou agora?** Leia o **[estado atual do projeto](docs/estado-atual.md)** e depois as **[regras do repositório](CONTRIBUTING.md)**.

---

## Sumário

- [Arquitetura](#arquitetura)
- [Como funciona](#como-funciona)
- [Início rápido](#início-rápido)
- [Estrutura do repositório](#estrutura-do-repositório)
- [Regras](#regras)
- [Contratos](#contratos)
- [Ferramentas do repositório](#ferramentas-do-repositório)
- [Segurança e governança](#segurança-e-governança)
- [Custos](#custos)
- [Documentação](#documentação)
- [Responsáveis](#responsáveis)

---

## Arquitetura

Arquitetura de referência **v4.0** (Multi-AZ com ferramentas corporativas), aprovada na [ADR-0013](docs/adr/0013-arquitetura-de-referencia-v4.md):

![Arquitetura AWS v4.0](docs/arquitetura/diagramas/arquitetura-aws-v4.webp)

| Camada | Serviços | Módulo |
|---|---|---|
| Acesso | Route 53, ACM, AWS WAF, Application Load Balancer com autenticação OIDC no Microsoft Entra ID | [`certificado`](infra/modules/certificado), [`waf`](infra/modules/waf), [`alb`](infra/modules/alb) |
| Aplicação | EC2 em Auto Scaling Group (no prd, mínimo de 2, 1 por zona), contêiner com frontend, APIs e motor de cálculo | [`computacao`](infra/modules/computacao) |
| Dados | RDS PostgreSQL (Multi-AZ no prd), S3 (documentos, PDFs, exportações) | [`banco-dados`](infra/modules/banco-dados), [`s3-bucket`](infra/modules/s3-bucket) |
| Rede | VPC em 3 camadas (pública, aplicação, dados) em 2 AZs, NAT (1 por zona no prd), flow logs | [`rede`](infra/modules/rede) |
| Entrega | GitHub Actions (OIDC) → ECR → CodeDeploy | [`cicd`](infra/modules/cicd), [`ecr`](infra/modules/ecr) |
| Controles | IAM, Secrets Manager, CloudWatch, CloudTrail, Budgets, Datadog (fora da AWS) | [`segredos`](infra/modules/segredos), [`observabilidade`](infra/modules/observabilidade), stack `conta` |

Detalhes e rastreabilidade de cada bloco do diagrama até o código: [visão geral](docs/arquitetura/visao-geral.md).

## Como funciona

Um **arquivo de ambiente** alimenta **três stacks** Terraform. Tudo o que não é decisão humana (bucket de estado, chaves, diretórios) é derivado automaticamente pelo `scripts/tf.sh`.

```
                implantacoes/<cliente>/<ambiente>.tfvars      ← o ÚNICO arquivo editado
                                   │
             ┌─────────────────────┼──────────────────────┐
             ▼                     ▼                      ▼
     ┌──────────────┐     ┌────────────────┐     ┌─────────────────┐
     │  bootstrap   │ ──► │     conta      │ ──► │    aplicacao    │
     │ bucket de    │     │ CloudTrail,    │     │ rede, ALB, EC2, │
     │ estado       │     │ Budgets,       │     │ RDS, S3, CI/CD, │
     │ (1x/conta)   │     │ proteções      │     │ alarmes         │
     └──────────────┘     │ (1x/conta)     │     │ (1x/ambiente)   │
                          └────────────────┘     └─────────────────┘
```

Antes de cada `plan`, o `tf.sh` roda duas verificações:
- **prontidão:** se há algo pendente no arquivo, o plan é cancelado;
- **tags:** depois do plan, todo recurso precisa ter as tags obrigatórias.

O `apply` só aceita um plano salvo e verificado.

| Ambiente | Arquivo | Situação |
|---|---|---|
| SOMOS dev (desenvolvimento) | [`implantacoes/somos/dev.tfvars`](implantacoes/somos/dev.tfvars) | bootstrap e conta **prontos**; aplicação aguarda Git, CIDR, IdP e domínio |
| SOMOS hml (homologação) | [`implantacoes/somos/hml.tfvars`](implantacoes/somos/hml.tfvars) | mesma conta do dev (provisório, PEND-026); aplicação aguarda as mesmas pendências do dev |
| SOMOS prd (produção) | [`implantacoes/somos/prd.tfvars`](implantacoes/somos/prd.tfvars) | aguarda a definição da conta de produção, além das pendências do dev |

## Início rápido

**Pré-requisitos:**
- Terraform >= 1.11 (atributos write-only, ADR-0012);
- AWS CLI v2;
- Python 3.8+;
- bash (Git Bash no Windows);
- acesso à conta pelo IAM Identity Center.

```bash
# 1. Acesso à conta (uma vez)
aws configure sso                      # conta 314448366971, role AdministratorAccess, região us-east-1, perfil "simvendas"
aws sso login --profile simvendas
export AWS_PROFILE=simvendas

# 2. O que falta para provisionar o ambiente
A=implantacoes/somos/dev.tfvars
python3 scripts/prontidao.py $A

# 3. Plano (sem aplicar nada)
scripts/tf.sh $A bootstrap init
scripts/tf.sh $A bootstrap plan -out=bootstrap.tfplan
```

Provisionamento completo, com `apply` e primeiro deploy: **[runbook de implantação](docs/operacao/runbook-implantacao.md)**.

**Novo ambiente ou cliente:** copie [`implantacoes/_modelo/ambiente.tfvars`](implantacoes/_modelo/ambiente.tfvars) e preencha conforme o [contrato do arquivo de ambiente](docs/contratos/contrato-arquivo-ambiente.md).

## Estrutura do repositório

```
.
├── infra/                          CÓDIGO GENÉRICO (white label, sem dados de cliente)
│   ├── bootstrap/                  bucket de estado remoto
│   ├── stacks/
│   │   ├── baseline-conta/         stack "conta": governança da conta
│   │   └── aplicacao/              stack "aplicacao": um ambiente completo
│   └── modules/                    10 módulos, cada um com contrato no README
├── implantacoes/                   CONFIGURAÇÃO: um arquivo por ambiente
│   ├── _modelo/ambiente.tfvars     modelo para qualquer ambiente novo
│   └── somos/                      dev.tfvars, hml.tfvars, prd.tfvars
├── scripts/                        execução e verificações (ver "Ferramentas")
├── templates/aplicacao/            workflow do GitHub Actions, appspec e scripts para o repositório da APLICAÇÃO
├── docs/
│   ├── estado-atual.md             COMECE AQUI: situação, prontidão, próximos passos
│   ├── adr/                        decisões de arquitetura (ADR-0001 a 0013)
│   ├── contratos/                  contratos: arquivo de ambiente, módulos, aplicação
│   ├── arquitetura/                visão geral, diagrama, levantamento da conta
│   ├── operacao/                   runbook de implantação
│   ├── custos/                     estimativa × configuração no código
│   ├── padroes/                    convenções de nomes e tags
│   └── pendencias.md               tudo o que ainda não foi decidido (PEND-NNN)
├── .github/                        CI de validação, template de PR, CODEOWNERS
├── CONTRIBUTING.md                 REGRAS (R1 a R11) e fluxo de trabalho
└── CHANGELOG.md
```

## Regras

Resumo. A versão completa, com a forma de verificação e as receitas, está no **[CONTRIBUTING.md](CONTRIBUTING.md)**.

| # | Regra |
|---|---|
| R1 | Decisão antes de código: mudança relevante exige ADR |
| R2 | White label: nenhum dado de cliente em `infra/` |
| R3 | Sem segredos e sem estado no Git |
| R4 | Nada implícito: valor indefinido é `"PEND-NNN"` registrado |
| R5 | ADR aceita não se edita; é substituída por outra |
| R6 | Contratos explícitos; quebra de contrato marcada no CHANGELOG |
| R7 | Tags obrigatórias em todo recurso |
| R8 | `fmt`/`validate` e boas práticas de Terraform |
| R9 | Provisionamento só com prontidão, plano salvo e revisão conjunta |
| R10 | Um arquivo por ambiente |
| R11 | Revisão cruzada: `main` protegida, PR aprovado pela outra pessoa |

R2 a R8 são verificadas automaticamente por `scripts/verificar_repositorio.py`, localmente e no CI de todo PR.

## Contratos

| Contrato | Define |
|---|---|
| [Arquivo de ambiente](docs/contratos/contrato-arquivo-ambiente.md) | Todos os campos de configuração: tipo, obrigatoriedade, padrão e quem decide |
| [Módulos](docs/contratos/contrato-modulos.md) | Como módulos se comportam e se conectam; o que é quebra de contrato |
| [Aplicação](docs/contratos/contrato-aplicacao.md) | O que a infraestrutura entrega à aplicação (variáveis, segredos, autenticação, deploy) e o que exige dela |

## Ferramentas do repositório

| Script | Para quê | Acessa a AWS |
|---|---|---|
| [`scripts/tf.sh`](scripts/tf.sh) | Executa o Terraform a partir do arquivo de ambiente: `tf.sh <arquivo> <bootstrap\|conta\|aplicacao> <comando>` | Sim |
| [`scripts/prontidao.py`](scripts/prontidao.py) | Lista o que falta antes de provisionar: **bloqueantes** e **provisórios**, com linha e responsável | Não |
| [`scripts/verificar_tags.py`](scripts/verificar_tags.py) | Reprova o plano se algum recurso ficar sem tag obrigatória | Não |
| [`scripts/auditar_tags.py`](scripts/auditar_tags.py) | Audita a conta e lista recursos sem as tags | Sim (leitura) |
| [`scripts/verificar_repositorio.py`](scripts/verificar_repositorio.py) | Verifica as regras R2 a R8, scripts e links (o mesmo que o CI roda) | Não |

## Segurança e governança

- **Conta:** CloudTrail multi-região, criptografia padrão de EBS, bloqueio de acesso público ao S3, IAM Access Analyzer e orçamento com alertas ([ADR-0008](docs/adr/0008-baseline-de-governanca-da-conta.md)).
- **Rede:** banco em subnets sem rota para a internet; security group padrão sem regras; flow logs.
- **Acesso:** AWS WAF no ALB, HTTPS com TLS 1.2+ e autenticação OIDC; sem SSH (Session Manager); IMDSv2 obrigatório; GitHub Actions sem chaves de acesso (OIDC).
- **Dados:** RDS e S3 criptografados, TLS obrigatório no banco, senha do banco gerada pelo Terraform e fora do plano e do estado ([ADR-0012](docs/adr/0012-senha-fixa-do-banco-fora-do-estado.md)).
- **Proteções do Terraform:** cada provider só opera na conta do arquivo (`allowed_account_ids`); o `apply` só aceita plano salvo e verificado.
- **Rastreabilidade:** tags obrigatórias em todo recurso ([ADR-0009](docs/adr/0009-politica-de-tags-obrigatorias.md)); ECR com tags de imagem imutáveis.

## Custos

Estimativa da v4.0: **~US$ 982/mês** On-Demand com dev, hml e prd (~US$ 817 com 2× `m7i.large` no prd), sem as licenças de GitHub, Veracode e Datadog. Orçamento configurado: **US$ 470/mês**, a revisar quando os 3 ambientes existirem (PEND-027).

Dev e hml só ficam ligados em dias úteis, das 08h às 18h. No prd, a terceira instância só sobe sob demanda.

Mapeamento linha a linha e divergências: [estimativa de custos](docs/custos/estimativa-2026-12-09.md).

## Documentação

| Documento | Conteúdo |
|---|---|
| [Estado atual](docs/estado-atual.md) | Situação, prontidão, verificações feitas, próximos passos |
| [Decisões (ADRs)](docs/adr/README.md) | Por que as coisas são como são |
| [Pendências](docs/pendencias.md) | O que ainda não foi decidido, por quem e de onde vem a resposta |
| [Runbook de implantação](docs/operacao/runbook-implantacao.md) | Passo a passo de provisionamento e primeiro deploy |
| [Visão geral da arquitetura](docs/arquitetura/visao-geral.md) | Diagrama → código, riscos aceitos |
| [Convenções](docs/padroes/convencoes.md) | Nomes, tags e padrões de código |
| [Modelos para a aplicação](templates/aplicacao/README.md) | workflow do GitHub Actions, appspec e scripts de deploy |
| [CHANGELOG](CHANGELOG.md) | Histórico de mudanças |

## Responsáveis

| Papel | Responsável |
|---|---|
| Arquitetura AWS | Erika Grotti, Wesley Anjos |
| Contrato e alinhamento com o cliente | Líder técnico e Agile do projeto |
