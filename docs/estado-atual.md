# Estado atual do projeto

> Atualizado em **2026-12-10**. Este é o ponto de partida para quem entra no projeto.
> Responsáveis pela arquitetura AWS: Erika Grotti e Wesley Anjos.

## Resumo

| Item | Situação |
|---|---|
| Arquitetura | Arquitetura de referência v4.0 ([ADR-0013](adr/0013-arquitetura-de-referencia-v4.md), substitui a [ADR-0002](adr/0002-arquitetura-enxuta-ec2-rds.md)), com [diagrama](arquitetura/diagramas/arquitetura-aws-v4.webp) e [custos](custos/estimativa-2026-12-09.md). Implementado: Multi-AZ, WAF, GitHub Actions, Datadog (desligado até a PEND-024) e ambiente hml |
| Conta AWS | `somos-simulador-vendas` (314448366971), criada na organização Jump ([ADR-0006](adr/0006-conta-dedicada-organizacao-jump.md)), [levantamento inicial](arquitetura/levantamento-conta-2026-11-30.md) |
| Código Terraform | Completo para toda a arquitetura, white label ([ADR-0007](adr/0007-codigo-white-label-e-implantacoes.md)) |
| Configuração | Um arquivo por ambiente ([ADR-0010](adr/0010-arquivo-unico-por-ambiente.md)): [dev](../implantacoes/somos/dev.tfvars), [hml](../implantacoes/somos/hml.tfvars) e [prd](../implantacoes/somos/prd.tfvars) |
| Tags | Obrigatórias em todo recurso, verificadas no plan ([ADR-0009](adr/0009-politica-de-tags-obrigatorias.md), [ADR-0011](adr/0011-revisao-das-tags-obrigatorias.md)) |
| Custos | Estimativa de ~US$ 982/mês com os 3 ambientes ([estimativa](custos/estimativa-2026-12-09.md)); orçamento ainda em US$ 470, a revisar (PEND-027) |
| Provisionado na AWS | **Nada.** Só `validate` e `plan` de teste (estado local descartado) |

## Prontidão por ambiente e stack

Gerado por `python3 scripts/prontidao.py <arquivo> <stack>`:

| Arquivo | bootstrap | conta | aplicacao |
|---|---|---|---|
| [somos/dev.tfvars](../implantacoes/somos/dev.tfvars) | ✅ **pronto** | ✅ **pronto** | ⛔ PEND-002, 004, 006, 007 |
| [somos/hml.tfvars](../implantacoes/somos/hml.tfvars) | feito pelo dev (mesma conta, PEND-026) | feito pelo dev | ⛔ PEND-002, 004, 006, 007 |
| [somos/prd.tfvars](../implantacoes/somos/prd.tfvars) | ⛔ PEND-015 (conta) | ⛔ PEND-015 | ⛔ PEND-002, 004, 006, 007, 015 |

### O que falta para provisionar o ambiente dev
| Pendência | O que falta | Quem responde |
|---|---|---|
| [PEND-002](pendencias.md) | Organização e repositório da **aplicação** no GitHub | Líder técnico / Cogna |
| [PEND-004](pendencias.md) | CIDR da VPC sem sobreposição com a rede Cogna | Redes Cogna |
| [PEND-006](pendencias.md) | Microsoft Entra ID para OIDC (endpoints, client ID/secret, grupos) | TI / Identidade Cogna |
| [PEND-007](pendencias.md) | Domínio da aplicação (zona Route 53 nesta conta ou certificado existente) | TI Cogna |

Valores **provisórios**, já preenchidos mas a confirmar: prefixo `simvendas` (PEND-003, não muda após o bootstrap), backup de 7 dias (PEND-008), porta 8080 e `/health` (PEND-010), NAT único (PEND-011), tamanhos da estimativa (PEND-012), hml na mesma conta do dev e branch `release` (PEND-026), GuardDuty desligado (PEND-018), Datadog desligado (PEND-024), Veracode só reservado no workflow (PEND-025).

## Verificações já feitas (2026-11-30)

> Feitas antes da v4.0. Os `plan` da stack aplicacao precisam ser refeitos: Multi-AZ, WAF, GitHub Actions, Datadog, senha do banco e o ambiente hml mudaram os recursos. Desde então, só `fmt`, `validate` e o verificador do repositório foram executados.

| Verificação | Resultado |
|---|---|
| `terraform fmt` e `validate` (bootstrap, conta, aplicacao) | ✅ |
| `plan` real do bootstrap com `somos/dev.tfvars` | ✅ 7 recursos, tags aprovadas |
| `plan` da stack conta com `somos/dev.tfvars` (estado local) | ✅ 12 recursos, orçamento US$ 470, alertas para os 2 e-mails |
| `plan` aplicacao dev (pendências trocadas por valores fictícios) | ✅ 107 recursos, 68 com tags verificadas |
| `plan` aplicacao prd (pendências trocadas por valores fictícios) | ✅ 102 recursos (m7i.xlarge, 2ª instância só sob demanda, db.m7g.large, aprovação manual) |
| Verificador de tags reprova recurso sem tag (teste negativo) | ✅ |
| `scripts/verificar_repositorio.py` (regras R2 a R8, scripts, links) | ✅ sem violações |
| Código white label (nenhum dado de cliente em `infra/`) | ✅ |
| Auditoria de tags na conta | ⚠️ stack da organização (FinOps) sem tags do projeto: PEND-020 |

## Próximos passos

1. **Aprovar a [ADR-0012](adr/0012-senha-fixa-do-banco-fora-do-estado.md)** (senha fixa do banco), ainda `Proposta`.
2. **Configurar o GitHub:** proteger a `main` (PR obrigatório com 1 aprovação de Code Owner e checagem "Validação" obrigatória) e incluir o usuário GitHub do Wesley no [CODEOWNERS](../.github/CODEOWNERS).
3. **Decidir as pendências em análise** dentro da arquitetura: ADR-0004 e ADR-0005 (ainda `Proposta`), PEND-003 (prefixo) e PEND-027 (orçamento da v4.0).
4. **Bootstrap e governança da conta** (prontos): aplicar com as duas pessoas presentes, seguindo o [runbook](operacao/runbook-implantacao.md). A stack `conta` cria também o provedor OIDC do GitHub, necessário antes da stack aplicacao.
5. **Levar ao líder técnico** as pendências que dependem da Cogna: PEND-002, 004, 006, 007, 015, 024, 025, 026 e 028.
6. Com as respostas: `plan` revisado e `apply` da stack aplicacao dev, configuração do GitHub Actions e primeiro deploy; depois hml e prd.

## Como começar (para quem chega)

```bash
git clone https://github.com/erikagrottijump/stack-somos-simulador-vendas.git
cd stack-somos-simulador-vendas

# Acesso à conta via IAM Identity Center (portal de acesso da Jump)
aws configure sso          # conta 314448366971, role AdministratorAccess, região us-east-1, perfil "simvendas"
aws sso login --profile simvendas
export AWS_PROFILE=simvendas

# O que falta para provisionar
python3 scripts/prontidao.py implantacoes/somos/dev.tfvars

# Plan (nunca apply sem revisão conjunta)
scripts/tf.sh implantacoes/somos/dev.tfvars bootstrap init
scripts/tf.sh implantacoes/somos/dev.tfvars bootstrap plan -out=bootstrap.tfplan
```

Ferramentas: Terraform >= 1.11, AWS CLI v2, bash (Git Bash no Windows) e Python 3.8+.

**Antes de qualquer mudança, leia as [regras R1 a R11](../CONTRIBUTING.md)** e os [contratos](contratos/README.md). Antes de abrir PR: `python3 scripts/verificar_repositorio.py`.
