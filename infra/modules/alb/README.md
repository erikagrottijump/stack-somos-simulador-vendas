# Módulo `alb`

## Responsabilidade
Application Load Balancer público com:
- listener HTTP que redireciona para HTTPS;
- listener HTTPS (TLS 1.2/1.3) com autenticação OIDC opcional;
- target group da aplicação e security group de entrada.

**Não cria:** certificado (módulo `certificado`), registro DNS (stack) nem WAF (módulo [`waf`](../waf/), [ADR-0013](../../../docs/adr/0013-arquitetura-de-referencia-v4.md)).

## Rastreabilidade
Diagrama: "Acesso" (Application Load Balancer, entrada HTTPS e autenticação OIDC). PEND-006 (IdP), PEND-010 (porta e health check).

## Garantias
- HTTP sempre redireciona para HTTPS (301).
- Política TLS padrão `ELBSecurityPolicy-TLS13-1-2-Res-2021-06` (TLS 1.2+).
- Cabeçalhos HTTP inválidos são descartados (`drop_invalid_header_fields`).
- Saída do ALB restrita à porta da aplicação dentro da VPC, mais HTTPS para o IdP quando o OIDC está ativo.
- Com `oidc` informado, toda requisição passa pela autenticação antes de chegar à aplicação.

## Contrato com a aplicação (OIDC)
O ALB injeta os cabeçalhos `x-amzn-oidc-identity`, `x-amzn-oidc-accesstoken` e `x-amzn-oidc-data` (JWT assinado pelo ALB). A aplicação **deve validar a assinatura** do `x-amzn-oidc-data` e mapear grupos para perfis. Ver [contrato da aplicação](../../../docs/contratos/contrato-aplicacao.md).

## Atenção
- O client secret do OIDC é lido do Secrets Manager no `plan` e **fica gravado no estado Terraform**, que é criptografado e de acesso restrito ([ADR-0004](../../../docs/adr/0004-estado-remoto-terraform.md)). Esse é o comportamento do recurso `aws_lb_listener`.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
