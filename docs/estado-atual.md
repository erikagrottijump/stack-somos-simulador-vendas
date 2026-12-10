# Estado atual do projeto

> Atualizado em **2026-11-30**. Este é o ponto de partida para quem entra no projeto.
> Responsáveis pela arquitetura AWS: Erika Grotti e Wesley Anjos.

## Resumo

| Item | Situação |
|---|---|
| Arquitetura | Arquitetura de referência v4.0 ([ADR-0013](adr/0013-arquitetura-de-referencia-v4.md), substitui a [ADR-0002](adr/0002-arquitetura-enxuta-ec2-rds.md)), com [diagrama](arquitetura/diagramas/arquitetura-aws-v4.webp) e [custos](custos/estimativa-2026-12-09.md). Implementado: Multi-AZ, WAF, GitHub Actions, Datadog (desligado até a PEND-024) e ambiente hml |
| Conta AWS | `somos-simulador-vendas` (314448366971), criada na organização Jump ([ADR-0006](adr/0006-conta-dedicada-organizacao-jump.md)), [levantamento inicial](arquitetura/levantamento-conta-2026-11-30.md) |
| Código Terraform | Completo para toda a arquitetura, white label ([ADR-0007](adr/0007-codigo-white-label-e-implantacoes.md)) |
| Configuração | Um arquivo por ambiente ([ADR-0010](adr/0010-arquivo-unico-por-ambiente.md)): [dev](../implantacoes/somos/dev.tfvars) e [prd](../implantacoes/somos/prd.tfvars) |
| Tags | Obrigatórias em todo recurso, verificadas no plan ([ADR-0009](adr/0009-politica-de-tags-obrigatorias.md), [ADR-0011](adr/0011-revisao-das-tags-obrigatorias.md)) |
| Custos | Estimativa de US$ 468,02/mês alinhada ao código ([estimativa](custos/estimativa-2026-11-30.md)); orçamento de US$ 470 com alertas |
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
| [PEND-002](pendencias.md) | Repositório Git da **aplicação** (provedor, repositório, branch) | Líder técnico / Cogna |
| [PEND-004](pendencias.md) | CIDR da VPC sem sobreposição com a rede Cogna | Redes Cogna |
| [PEND-006](pendencias.md) | IdP corporativo para OIDC (endpoints, client ID/secret, grupos) | TI / Identidade Cogna |
| [PEND-007](pendencias.md) | Domínio da aplicação (zona Route 53 nesta conta ou certificado existente) | TI Cogna |

Valores **provisórios**, já preenchidos mas a confirmar: prefixo `simvendas` (PEND-003, não muda após o bootstrap), backup de 7 dias (PEND-008), porta 8080 e `/health` (PEND-010), NAT único (PEND-011), tamanhos da estimativa (PEND-012), dev como ambiente único de dev+hml (PEND-015), GuardDuty desligado (PEND-018).

## Verificações já feitas (2026-11-30)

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

1. **Revisão do Wesley** deste repositório (regras, contratos, ADRs 0001 a 0011, código, `dev.tfvars` e `prd.tfvars`).
2. **Configurar o GitHub:** proteger a `main` (PR obrigatório com 1 aprovação de Code Owner e checagem "Validação" obrigatória) e incluir o usuário GitHub do Wesley no [CODEOWNERS](../.github/CODEOWNERS).
3. **Decidir as pendências em análise** dentro da arquitetura: ADR-0004 e ADR-0005 (ainda `Proposta`), PEND-003 (prefixo) e PEND-021 (custo de rede por ambiente; [recomendação](custos/estimativa-2026-11-30.md#d1-explicada-entrada-e-saída-de-rede-por-ambiente)).
4. **Bootstrap e governança da conta** (já prontos): aplicar com as duas pessoas presentes, seguindo o [runbook](operacao/runbook-implantacao.md).
5. **Levar ao líder técnico** as pendências que dependem da Cogna: PEND-002, 004, 006, 007, 015.
6. Com as respostas: `plan` e `apply` da stack aplicacao dev, seguidos do primeiro deploy.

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
