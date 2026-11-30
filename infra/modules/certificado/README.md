# Módulo `certificado`

## Responsabilidade
Certificado público ACM validado por DNS em uma zona Route 53 da mesma conta.
**Não cria:** a zona hospedada. Se o domínio não estiver em uma zona desta conta, não use este módulo: informe `certificado_arn_existente` na stack.

## Rastreabilidade
Diagrama: "Acesso" (AWS Certificate Manager). PEND-007 (domínio e zona).

## Garantias
- O output `certificado_arn` só fica disponível **após a validação**, o que impede listener HTTPS com certificado pendente.
- Renovação automática pelo ACM, enquanto os registros de validação existirem.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
