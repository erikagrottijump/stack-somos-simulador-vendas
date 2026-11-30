output "log_group_nome" {
  description = "Log group da aplicação."
  value       = aws_cloudwatch_log_group.aplicacao.name
}

output "log_group_arn" {
  description = "ARN do log group da aplicação."
  value       = aws_cloudwatch_log_group.aplicacao.arn
}

output "topico_alarmes_arn" {
  description = "Tópico SNS dos alarmes."
  value       = aws_sns_topic.alarmes.arn
}
