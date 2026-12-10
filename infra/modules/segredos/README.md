# Módulo `segredos`

## Responsabilidade
Cria os segredos da aplicação no Secrets Manager (ex.: credenciais do CRM), **sem valor**.
**Não cria:** o segredo do banco (criado pelo módulo `banco-dados`) nem o client secret do OIDC (pré-requisito manual, ver runbook).

## Rastreabilidade
Diagrama: "Controles transversais" (Secrets Manager: credenciais).

## Garantias
- Valores de segredos **nunca** passam por código, `plan` ou estado do Terraform.
- Exclusão com janela de recuperação (padrão de 7 dias).

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
