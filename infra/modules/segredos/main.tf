variable "caminho" {
  description = "Caminho (prefixo) dos segredos, ex.: '<prefixo>/<ambiente>'."
  type        = string
}

variable "nomes" {
  description = "Nomes dos segredos da aplicação (ex.: ['crm']). Os valores são definidos fora do Terraform."
  type        = set(string)
  default     = []
}

variable "dias_recuperacao" {
  description = "Janela de recuperação após exclusão (7 a 30 dias)."
  type        = number
  default     = 7
}

variable "kms_chave_arn" {
  description = "Chave KMS do cliente. Nulo = aws/secretsmanager."
  type        = string
  default     = null
}

# Cria apenas o "contêiner" do segredo. O valor é gravado fora do Terraform (console/CLI)
# para nunca aparecer em código, plano ou estado. Ver runbook.
resource "aws_secretsmanager_secret" "this" {
  for_each = var.nomes

  name                    = "${var.caminho}/${each.key}"
  description             = "Segredo da aplicacao: ${each.key}. Valor definido fora do Terraform."
  recovery_window_in_days = var.dias_recuperacao
  kms_key_id              = var.kms_chave_arn
}

output "arns" {
  description = "Mapa nome -> ARN dos segredos."
  value       = { for k, s in aws_secretsmanager_secret.this : k => s.arn }
}

output "caminho" {
  description = "Prefixo dos segredos."
  value       = var.caminho
}
