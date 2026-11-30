variable "nome" {
  description = "Nome globalmente único do bucket (3 a 63 caracteres)."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.nome))
    error_message = "Nome de bucket inválido: 3 a 63 caracteres, minúsculas, números, ponto e hífen."
  }
}

variable "versionamento" {
  description = "Habilita versionamento de objetos."
  type        = bool
  default     = true
}

variable "kms_chave_arn" {
  description = "ARN de chave KMS gerenciada pelo cliente. Nulo = SSE-S3 (sem custo). Buckets de logs de ALB exigem SSE-S3."
  type        = string
  default     = null
}

variable "dias_expirar_versoes_antigas" {
  description = "Dias até expirar versões não correntes. Nulo = nunca expira."
  type        = number
  default     = null
}

variable "dias_expirar_objetos" {
  description = "Dias até expirar objetos correntes (útil para logs). Nulo = nunca expira."
  type        = number
  default     = null
}

variable "politicas_adicionais" {
  description = "Documentos de política (JSON) somados à política base do bucket, ex.: entrega de logs de ALB/CloudTrail."
  type        = list(string)
  default     = []
}

variable "forcar_destruicao" {
  description = "Permite destruir o bucket com objetos. Manter false fora de ambientes descartáveis."
  type        = bool
  default     = false
}
