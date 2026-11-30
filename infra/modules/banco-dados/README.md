# Módulo `banco-dados`

## Responsabilidade
RDS PostgreSQL em subnets privadas de dados, com parameter group, subnet group e security group.
**Não cria:** schemas, usuários da aplicação nem migrações (responsabilidade da aplicação).

## Rastreabilidade
Diagrama: "Persistência e documentos" (Amazon RDS PostgreSQL, Single-AZ, backups automáticos). [ADR-0002](../../../docs/adr/0002-arquitetura-enxuta-ec2-rds.md) (risco R1). PEND-008 (RTO/RPO), PEND-012 (classe).

## Garantias
- **Senha nunca passa pelo Terraform:** `manage_master_user_password` faz o RDS gerar e rotacionar a senha no Secrets Manager, e o estado não contém a senha.
- Criptografado em repouso; TLS obrigatório (`rds.force_ssl = 1`).
- Não acessível publicamente; entrada apenas dos security groups informados, na porta 5432.
- Backups automáticos (1 a 35 dias), snapshot final obrigatório e proteção contra exclusão.
- Upgrades de versão menor na janela de manutenção; upgrade de versão maior nunca é automático.
- Logs `postgresql` e `upgrade` exportados para o CloudWatch, em log groups **criados pelo módulo** (com tags e retenção, em vez de criados automaticamente pelo RDS).
- Segredo da senha mestre (criado pelo RDS) recebe as tags obrigatórias via API ([ADR-0009](../../../docs/adr/0009-politica-de-tags-obrigatorias.md)). **Requer bash e AWS CLI** no ambiente de execução do Terraform.

## Agenda (opcional)
Com `agenda = { iniciar = "cron(...)", parar = "cron(...)" }`, o banco é ligado e desligado pelo EventBridge Scheduler (grupo, role e 2 schedules). Usado em dev/hml conforme a [estimativa de custos](../../../docs/custos/estimativa-2026-11-30.md). O RDS religa sozinho após 7 dias parado.

## Atenção
- Trocar `multi_az` de false para true é uma alteração sem recriação, aplicada na janela de manutenção (ou imediatamente, se forçado).
- `versao_motor` aceita só a versão principal (ex.: `"17"`). Se o RDS atualizar a versão menor, o Terraform não acusa diferença.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
