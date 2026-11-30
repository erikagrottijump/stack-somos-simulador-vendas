output "asg_nome" {
  description = "Nome do Auto Scaling Group (usado pelo CodeDeploy)."
  value       = aws_autoscaling_group.aplicacao.name
}

output "asg_arn" {
  description = "ARN do Auto Scaling Group."
  value       = aws_autoscaling_group.aplicacao.arn
}

output "sg_aplicacao_id" {
  description = "Security group das instâncias (origem permitida no banco)."
  value       = aws_security_group.aplicacao.id
}

output "role_aplicacao_arn" {
  description = "ARN da role IAM das instâncias."
  value       = aws_iam_role.aplicacao.arn
}

output "ami_id" {
  description = "AMI efetivamente usada no launch template."
  value       = local.ami_id
}
