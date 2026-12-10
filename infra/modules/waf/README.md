# Módulo `waf`

## Responsabilidade
AWS WAF regional associado ao Application Load Balancer: web ACL com regras gerenciadas da AWS, limite de requisições por IP e logs no CloudWatch.
**Não cria:** regras próprias da aplicação, lista de IPs permitidos (use `acesso.cidrs_permitidos` no security group do ALB) nem alarmes.

## Rastreabilidade
Diagrama v4.0: "AWS WAF · Regras gerenciadas no load balancer". [ADR-0013](../../../docs/adr/0013-arquitetura-de-referencia-v4.md) (elimina o risco R2 da [ADR-0002](../../../docs/adr/0002-arquitetura-enxuta-ec2-rds.md)). Custo: [estimativa v4.0](../../../docs/custos/estimativa-2026-12-09.md).

## Garantias
- Regras, em ordem: `AWSManagedRulesAmazonIpReputationList`, `AWSManagedRulesCommonRuleSet`, `AWSManagedRulesKnownBadInputsRuleSet` e limite por IP (`limite_requisicoes_ip` em 5 minutos).
- `modo = "contar"` troca todas as ações por contagem: nada é bloqueado, tudo é registrado.
- Regras do `CommonRuleSet` em `regras_em_contagem` só contam, mesmo em `modo = "bloquear"`. Padrão: `SizeRestrictions_BODY`, que bloquearia corpos acima de 8 KB (uploads e importações).
- Logs em `aws-waf-logs-<nome_base>`, com os cabeçalhos `cookie` (sessão OIDC do ALB) e `authorization` ocultados.
- Métricas no CloudWatch (namespace `AWS/WAFV2`) por regra e para a web ACL.

## Atenção
- **Limite por IP:** usuários atrás do mesmo NAT corporativo aparecem com um único IP. O padrão (10.000 em 5 minutos) considera um escritório inteiro; reduza só depois de observar o tráfego real.
- **Falsos positivos:** antes de bloquear em produção, rode em `modo = "contar"` no dev/hml e consulte as requisições com `action = COUNT` nos logs ou em *Sampled requests* no console. Se uma regra do `CommonRuleSet` atrapalhar a aplicação, inclua-a em `regras_em_contagem`.
- Trocar o modo é uma alteração no lugar, sem recriar a web ACL.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
