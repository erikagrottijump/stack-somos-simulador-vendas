variable "conta_aws_id" {
  description = "ID da conta AWS de destino. O provider recusa operar em qualquer outra conta."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.conta_aws_id))
    error_message = "conta_aws_id deve ter 12 dígitos."
  }
}

variable "regiao" {
  description = "Região AWS do bucket de estado."
  type        = string
}

variable "prefixo" {
  description = "Prefixo de nomes de recursos (white label). Ver docs/padroes/convencoes.md."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,15}$", var.prefixo))
    error_message = "prefixo: 2 a 16 caracteres, começando por letra; minúsculas, números e hífen."
  }
}

variable "tags" {
  description = "Tags aplicadas a TODOS os recursos (ADR-0009). Devem conter todas as chaves de tags_obrigatorias, com valor definido."
  type        = map(string)

  validation {
    condition     = alltrue([for t in var.tags_obrigatorias : contains(keys(var.tags), t)])
    error_message = "tags deve conter todas as chaves de tags_obrigatorias."
  }

  validation {
    condition     = alltrue([for v in values(var.tags) : trimspace(v) != "" && !startswith(v, "PEND-")])
    error_message = "Toda tag precisa de valor definido (vazio ou PEND-NNN não é aceito)."
  }
}

variable "tags_obrigatorias" {
  description = "Chaves de tag exigidas em todo recurso (padrão do produto; pode seguir o padrão corporativo do cliente)."
  type        = list(string)
  default     = ["Projeto", "Cliente", "Responsavel"]

  validation {
    condition     = length(var.tags_obrigatorias) >= 3
    error_message = "tags_obrigatorias deve exigir ao menos 3 chaves (ex.: projeto, cliente e responsável)."
  }
}

variable "dias_retencao_versoes_antigas" {
  description = "Dias para manter versões antigas (não correntes) dos arquivos de estado antes de expirá-las."
  type        = number
  default     = 90

  validation {
    condition     = var.dias_retencao_versoes_antigas >= 30
    error_message = "Manter ao menos 30 dias de histórico de estado."
  }
}
