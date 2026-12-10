output "identificador" {
  description = "Identificador da instância RDS (dimensão de métricas CloudWatch)."
  value       = aws_db_instance.this.identifier
}

output "endereco" {
  description = "Hostname do banco."
  value       = aws_db_instance.this.address
}

output "porta" {
  description = "Porta do banco."
  value       = aws_db_instance.this.port
}

output "nome_banco" {
  description = "Nome do banco inicial."
  value       = aws_db_instance.this.db_name
}

output "segredo_mestre_arn" {
  description = "ARN do segredo (JSON username/password) com o usuário e a senha mestre. Senha fixa, fora do estado."
  value       = aws_secretsmanager_secret.mestre.arn
}

output "sg_banco_id" {
  description = "Security group do banco."
  value       = aws_security_group.banco.id
}
