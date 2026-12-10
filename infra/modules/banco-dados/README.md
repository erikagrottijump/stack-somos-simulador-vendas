# Módulo `banco-dados`

## Responsabilidade
RDS PostgreSQL em subnets privadas de dados, com parameter group, subnet group e security group.
**Não cria:** schemas, usuários da aplicação nem migrações (responsabilidade da aplicação).

## Rastreabilidade
Diagrama v4.0: "RDS PostgreSQL" (primário e standby Multi-AZ, failover automático, backups automáticos). [ADR-0013](../../../docs/adr/0013-arquitetura-de-referencia-v4.md) (Multi-AZ no prd), [ADR-0012](../../../docs/adr/0012-senha-fixa-do-banco-fora-do-estado.md) (senha). PEND-008 (RTO/RPO), PEND-012 (classe).

## Garantias
- **Senha fixa, fora do plano e do estado** ([ADR-0012](../../../docs/adr/0012-senha-fixa-do-banco-fora-do-estado.md)): gerada por `ephemeral "random_password"` (40 letras e números), gravada no segredo com `secret_string_wo` e lida de volta do segredo para o RDS com `password_wo`. O segredo é a fonte única.
- Segredo em JSON `{"username", "password"}`, no mesmo formato do segredo gerenciado pelo RDS. Só muda quando `versao_senha` é incrementada.
- Criptografado em repouso; TLS obrigatório (`rds.force_ssl = 1`).
- Não acessível publicamente; entrada apenas dos security groups informados, na porta 5432.
- Backups automáticos (1 a 35 dias), snapshot final obrigatório e proteção contra exclusão.
- Snapshot final com nome único por instância (`<identificador>-final-<data de criação>`): recriar o banco não colide com o snapshot da instância anterior.
- Consultas acima de 2 s vão para o log **sem os valores dos parâmetros** (`log_parameter_max_length = 0`). Valores escritos direto no SQL, sem parâmetros, ainda aparecem: a aplicação deve usar consultas parametrizadas (LGPD).
- Upgrades de versão menor na janela de manutenção; upgrade de versão maior nunca é automático.
- Logs `postgresql` e `upgrade` exportados para o CloudWatch, em log groups **criados pelo módulo** (com tags e retenção, em vez de criados automaticamente pelo RDS).

## Agenda (opcional)
Com `agenda = { iniciar = "cron(...)", parar = "cron(...)" }`, o banco é ligado e desligado pelo EventBridge Scheduler (grupo, role e 2 schedules). Usado em dev/hml conforme a [estimativa de custos](../../../docs/custos/estimativa-2026-11-30.md). O RDS religa sozinho após 7 dias parado.

## Atenção
- Requer Terraform >= 1.11 e o provider `hashicorp/random` >= 3.7. Todo `plan` lê o segredo: quem executa precisa de `secretsmanager:GetSecretValue` nele.
- Sem rotação automática. Troca: incrementar `versao_senha` ([runbook](../../../docs/operacao/runbook-implantacao.md#trocar-a-senha-do-banco)).
- Trocar `multi_az` de false para true é uma alteração sem recriação, aplicada na janela de manutenção (ou imediatamente, se forçado).
- `versao_motor` aceita só a versão principal (ex.: `"17"`). Se o RDS atualizar a versão menor, o Terraform não acusa diferença.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
