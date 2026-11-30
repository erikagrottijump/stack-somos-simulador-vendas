output "pipeline_nome" {
  description = "Nome do pipeline."
  value       = aws_codepipeline.this.name
}

output "conexao_arn" {
  description = "ARN da conexão com o repositório."
  value       = local.conexao_arn
}

output "conexao_status" {
  description = "Status da conexão. PENDING exige aprovação no console (ver runbook)."
  value       = try(aws_codeconnections_connection.this[0].connection_status, "EXISTENTE")
}

output "codedeploy_aplicacao" {
  description = "Nome da aplicação CodeDeploy."
  value       = aws_codedeploy_app.this.name
}

output "codedeploy_grupo" {
  description = "Nome do deployment group."
  value       = aws_codedeploy_deployment_group.this.deployment_group_name
}
