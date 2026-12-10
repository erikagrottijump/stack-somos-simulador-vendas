output "github_role_arn" {
  description = "Role assumida pelo GitHub Actions (variável AWS_ROLE_ARN do environment)."
  value       = aws_iam_role.github.arn
}

output "codedeploy_aplicacao" {
  description = "Nome da aplicação CodeDeploy."
  value       = aws_codedeploy_app.this.name
}

output "codedeploy_grupo" {
  description = "Nome do deployment group."
  value       = aws_codedeploy_deployment_group.this.deployment_group_name
}

output "prefixo_revisoes" {
  description = "Prefixo das revisões no bucket de artefatos."
  value       = var.prefixo_revisoes
}
