# Levantamento da conta AWS: 2026-11-30

- **Conta:** `somos-simulador-vendas` (314448366971)
- **Organização:** `o-bm07zkj2o2` (FeatureSet ALL), conta de gerenciamento 339712878137
- **Acesso:** IAM Identity Center, permission set `AdministratorAccess`
- **Método:** consultas somente leitura via AWS CLI (perfil `simvendas`), região us-east-1
- **Executado por:** Erika Grotti

## Resultado

| Item | Situação encontrada | Tratamento |
|---|---|---|
| VPC | Apenas a VPC default (172.31.0.0/16, 6 subnets) | VPC própria por ambiente (módulo `rede`); remoção da default: PEND-019 |
| CloudTrail | Nenhuma trilha (nem da organização) | Trilha da conta na `baseline-conta` |
| GuardDuty | Desabilitado | Opcional na `baseline-conta` (PEND-018) |
| AWS Config | Sem gravador | Fora do escopo enxuto (ADR-0008) |
| Security Hub | Não habilitado | Fora do escopo enxuto (ADR-0008) |
| IAM Access Analyzer | Nenhum | Criado na `baseline-conta` |
| Criptografia padrão EBS | **Desligada** | Ligada na `baseline-conta` |
| S3 Block Public Access (conta) | **Não configurado** | Configurado na `baseline-conta` |
| Buckets S3 | Nenhum | Bucket de estado no `bootstrap` |
| Budgets | Nenhum | Orçamento na `baseline-conta` (PEND-017) |
| Route 53 / ACM | Nenhuma zona, nenhum certificado | PEND-007 |
| CodeConnections / ECR | Nenhum | Módulos `cicd` e `ecr` |
| Roles IAM | Apenas de serviço/organização: `OrganizationAccountAccessRole`, `AWSReservedSSO_AdministratorAccess_*`, `HubFinOpsCrossAccountRole` (via StackSet), StackSets | Mantidas. Não gerenciadas por este repositório |
| StackSets da organização | `hub-finops-cross-account-role` (role de leitura FinOps) | Nenhum conflito |
| Cota de vCPU On-Demand (padrão) | 256 | Suficiente |
| Regiões habilitadas | 17 | — |
| Tags de alocação de custo | Não gerenciáveis pela conta-membro | PEND-009 (conta de gerenciamento) |
