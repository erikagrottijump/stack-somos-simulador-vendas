# ADR-0008: Baseline de governança da conta e controles da aplicação

- **Status:** Aceita
- **Data:** 2026-11-30
- **Autores:** Erika Grotti
- **Revisores/aprovadores:** Wesley
- **Relacionados:** [ADR-0002](0002-arquitetura-enxuta-ec2-rds.md), [ADR-0006](0006-conta-dedicada-organizacao-jump.md), [levantamento da conta](../arquitetura/levantamento-conta-2026-11-30.md), PEND-016, PEND-017, PEND-018

## Contexto

O levantamento da conta `somos-simulador-vendas` (2026-11-30) mostrou que a organização **não** aplica controles na conta: não há trilha CloudTrail (nem da organização), GuardDuty, Config, Security Hub ou Access Analyzer; a criptografia padrão de EBS está desligada; não há Block Public Access de S3 no nível da conta. O diagrama v2 prevê IAM, Secrets Manager, CloudWatch, CloudTrail e Budgets, dentro de uma arquitetura enxuta em custo.

## Decisão

**Na conta (stack `baseline-conta`), apenas controles sem custo ou de custo desprezível:**

| Controle | Motivo |
|---|---|
| CloudTrail multi-região, com validação de integridade, em bucket dedicado | Previsto no diagrama; nenhuma trilha existente |
| AWS Budgets com alertas real (50/80/100%) e previsto (100%) | Previsto no diagrama |
| Criptografia padrão de EBS | Sem custo; evita volume sem criptografia |
| S3 Block Public Access na conta | Sem custo; última barreira contra exposição |
| IAM Access Analyzer (conta) | Sem custo; detecta acesso externo a recursos |
| GuardDuty | **Opcional, desligado.** Fora do diagrama; custo variável (PEND-018) |
| Config / Security Hub | **Não incluídos.** Custo recorrente, fora do diagrama |

**Na aplicação (stack `aplicacao`), boas práticas sem alterar a arquitetura:**
- Rede em 3 camadas; RDS em subnets sem rota para a internet; security group padrão sem regras; VPC Flow Logs.
- ALB: HTTPS com TLS 1.2+, redirecionamento HTTP→HTTPS, descarte de cabeçalhos inválidos, access logs em S3.
- EC2: sem SSH (Session Manager), IMDSv2 obrigatório, volumes criptografados, role com menor privilégio.
- RDS: senha gerenciada pelo RDS no Secrets Manager (fora do estado Terraform), TLS obrigatório, backups, snapshot final e proteção contra exclusão.
- S3: privado, TLS obrigatório, criptografado, versionado onde há dado de negócio.
- ECR: tags imutáveis e varredura no push.
- Alarmes CloudWatch de ALB e RDS com notificação por e-mail.
- `allowed_account_ids` em todos os providers e tags obrigatórias (`Projeto`, `Cliente`, `Ambiente`, `GerenciadoPor`).

## Consequências

- **Positivas:** trilha de auditoria e controle de custos desde o primeiro recurso; proteções de conta sem custo.
- **Negativas / riscos aceitos:** sem detecção de ameaças (GuardDuty) e sem avaliação contínua de conformidade (Config/Security Hub). Mitigação possível sob demanda.
- **Ações decorrentes:**
  - VPC default da conta: recomendada a remoção manual (PEND-019). Não é gerenciada por Terraform.
  - Tags de alocação de custo só podem ser ativadas na conta de gerenciamento da organização (PEND-009).
  - Se a conta passar a receber uma trilha da organização, desligar a trilha local (`cloudtrail.habilitar = false`).
