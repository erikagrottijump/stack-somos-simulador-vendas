variable "nome_base" {
  description = "Prefixo de nomes dos recursos (<prefixo>-<ambiente>)."
  type        = string
}

variable "alb_arn" {
  description = "ARN do Application Load Balancer protegido pela web ACL."
  type        = string
}

variable "modo" {
  description = "'bloquear' aplica as regras; 'contar' só registra o que seria bloqueado (para avaliar falsos positivos antes de bloquear)."
  type        = string
  default     = "bloquear"

  validation {
    condition     = contains(["bloquear", "contar"], var.modo)
    error_message = "modo deve ser 'bloquear' ou 'contar'."
  }
}

variable "limite_requisicoes_ip" {
  description = "Máximo de requisições por IP em 5 minutos. Usuários atrás do mesmo NAT corporativo compartilham o IP: dimensione pelo escritório inteiro."
  type        = number
  default     = 10000

  validation {
    condition     = var.limite_requisicoes_ip >= 10 && var.limite_requisicoes_ip <= 2000000000
    error_message = "limite_requisicoes_ip deve ficar entre 10 e 2.000.000.000."
  }
}

variable "regras_em_contagem" {
  description = "Regras do AWSManagedRulesCommonRuleSet que só contam, sem bloquear. SizeRestrictions_BODY bloquearia uploads acima de 8 KB."
  type        = list(string)
  default     = ["SizeRestrictions_BODY"]
}

variable "retencao_logs_dias" {
  description = "Retenção dos logs do WAF no CloudWatch."
  type        = number
  default     = 30
}
