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

output "orcamento_nome" {
  description = "Nome do orçamento mensal."
  value       = aws_budgets_budget.conta.name
}
