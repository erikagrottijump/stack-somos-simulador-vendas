output "alb_arn" {
  description = "ARN do ALB."
  value       = aws_lb.this.arn
}

output "alb_arn_sufixo" {
  description = "Sufixo do ARN do ALB (dimensão de métricas CloudWatch)."
  value       = aws_lb.this.arn_suffix
}

output "alb_dns" {
  description = "DNS público do ALB."
  value       = aws_lb.this.dns_name
}

output "alb_zona_id" {
  description = "Zona hospedada do ALB (para registros alias)."
  value       = aws_lb.this.zone_id
}

output "sg_alb_id" {
  description = "Security group do ALB (origem permitida na aplicação)."
  value       = aws_security_group.alb.id
}

output "target_group_arn" {
  description = "ARN do target group da aplicação."
  value       = aws_lb_target_group.aplicacao.arn
}

output "target_group_nome" {
  description = "Nome do target group (usado pelo CodeDeploy)."
  value       = aws_lb_target_group.aplicacao.name
}

output "target_group_arn_sufixo" {
  description = "Sufixo do ARN do target group (dimensão de métricas CloudWatch)."
  value       = aws_lb_target_group.aplicacao.arn_suffix
}
