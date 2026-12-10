output "web_acl_arn" {
  description = "ARN da web ACL."
  value       = aws_wafv2_web_acl.this.arn
}

output "web_acl_nome" {
  description = "Nome da web ACL (dimensão WebACL das métricas AWS/WAFV2)."
  value       = aws_wafv2_web_acl.this.name
}

output "log_group_nome" {
  description = "Log group com as requisições avaliadas pelo WAF."
  value       = aws_cloudwatch_log_group.waf.name
}
