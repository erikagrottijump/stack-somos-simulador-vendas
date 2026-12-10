output "conta_aws_id" {
  description = "Conta em que a baseline foi aplicada."
  value       = local.conta
}

output "cloudtrail_arn" {
  description = "ARN da trilha CloudTrail (nulo se desabilitada)."
  value       = try(aws_cloudtrail.this[0].arn, null)
}

output "bucket_cloudtrail" {
  description = "Bucket dos logs do CloudTrail."
  value       = try(module.bucket_cloudtrail[0].nome, null)
}

output "provedor_oidc_github_arn" {
  description = "ARN do provedor OIDC do GitHub Actions (nulo se não criado por esta stack)."
  value       = try(aws_iam_openid_connect_provider.github[0].arn, null)
}

output "datadog_role_arn" {
  description = "Role da integração AWS do Datadog, a informar no Datadog (nulo se desabilitada)."
  value       = try(aws_iam_role.datadog[0].arn, null)
}

output "orcamento_nome" {
  description = "Nome do orçamento mensal."
  value       = aws_budgets_budget.conta.name
}
