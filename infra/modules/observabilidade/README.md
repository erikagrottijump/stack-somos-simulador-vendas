# Módulo `observabilidade`

## Responsabilidade
Log group da aplicação, tópico SNS de alarmes com inscrições por e-mail e alarmes de ALB e RDS.
**Não cria:** CloudTrail nem Budgets, que são da conta e ficam na stack `baseline-conta`.

## Rastreabilidade
Diagrama: "Controles transversais" (CloudWatch: logs e métricas).

## Alarmes
| Alarme | Métrica | Padrão |
|---|---|---|
| alb-5xx-balanceador | HTTPCode_ELB_5XX_Count | > 10 em 5 min |
| alb-5xx-aplicacao | HTTPCode_Target_5XX_Count | > 10 em 5 min |
| alb-alvos-nao-saudaveis | UnHealthyHostCount | >= 1 por 3 min |
| alb-latencia-p95 | TargetResponseTime p95 | > 3 s por 10 min |
| rds-cpu | CPUUtilization | > 80% por 15 min |
| rds-armazenamento-livre | FreeStorageSpace | < 5 GB |
| rds-memoria-livre | FreeableMemory | < 256 MB por 15 min |

## Garantias
- Todos os alarmes notificam no alarme **e** na normalização (`ok_actions`).
- Ausência de dados não dispara alarme (`notBreaching`).

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
