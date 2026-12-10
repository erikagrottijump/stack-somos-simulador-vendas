# Stack `baseline-conta`

## Responsabilidade
Governança mínima da **conta**, aplicada uma vez por conta e antes de qualquer ambiente:

| Controle | Recurso | Custo |
|---|---|---|
| Criptografia padrão de EBS | `aws_ebs_encryption_by_default` (região) | sem custo |
| Block Public Access de S3 na conta | `aws_s3_account_public_access_block` | sem custo |
| IAM Access Analyzer (acesso externo) | `aws_accessanalyzer_analyzer` | sem custo |
| CloudTrail multi-região com validação de integridade | `aws_cloudtrail` + bucket (logs expiram em `retencao_dias`; versões antigas, 30 dias depois) | 1ª trilha sem custo; apenas armazenamento S3 |
| Orçamento mensal com alertas (real e previsão) | `aws_budgets_budget` | sem custo (2 primeiros orçamentos) |
| GuardDuty | opcional, desligado por padrão | variável |

## Rastreabilidade
[ADR-0008](../../../docs/adr/0008-baseline-de-governanca-da-conta.md), [levantamento da conta](../../../docs/arquitetura/levantamento-conta-2026-11-30.md). Diagrama: "Controles transversais" (CloudTrail, AWS Budgets).

## Execução
```bash
scripts/tf.sh implantacoes/<cliente>/<ambiente>.tfvars conta init
scripts/tf.sh implantacoes/<cliente>/<ambiente>.tfvars conta plan -out=conta.tfplan
scripts/tf.sh implantacoes/<cliente>/<ambiente>.tfvars conta apply conta.tfplan
```
Variáveis: arquivo único do ambiente, seções 1, 2 e 3 (`governanca_conta`). Estado: `conta/baseline.tfstate`.

## Atenção
- **Uma baseline por conta.** Se vários ambientes compartilharem a conta, ela é aplicada uma única vez.
- Se a organização já tiver uma trilha CloudTrail cobrindo a conta, use `governanca_conta.cloudtrail = { habilitar = false }` no arquivo do ambiente para não duplicar custo.
