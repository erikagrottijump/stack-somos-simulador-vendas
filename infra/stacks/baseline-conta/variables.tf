# ---------------------------------------------------------------- Conta e identificação (arquivo do ambiente, seções 1 e 2)

variable "conta_aws_id" {
  description = "ID da conta AWS de destino. O provider recusa operar em qualquer outra conta."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.conta_aws_id))
    error_message = "conta_aws_id deve ter 12 dígitos."
  }
}

variable "regiao" {
  description = "Região AWS principal."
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

# ---------------------------------------------------------------- Governança (arquivo do ambiente, seção 3)

variable "governanca_conta" {
  description = "Governança da conta (ADR-0008): orçamento, CloudTrail, GuardDuty, provedor OIDC do GitHub Actions e integração com o Datadog (ADR-0013)."
  type = object({
    orcamento = object({
      valor_mensal_usd   = number
      emails             = list(string)
      percentuais_alerta = optional(list(number), [50, 80, 100])
    })
    cloudtrail = optional(object({
      habilitar     = optional(bool, true)
      retencao_dias = optional(number, 365)
    }), {})
    habilitar_guardduty = optional(bool, false)
    # Um por conta: false se a conta já tiver o provedor token.actions.githubusercontent.com.
    criar_provedor_oidc_github = optional(bool, true)
    # Integração AWS do Datadog: role só de leitura de métricas. Nulo = sem integração. PEND-024.
    datadog = optional(object({
      external_id   = string                           # gerado no Datadog (Integrations -> AWS)
      conta_datadog = optional(string, "464622532012") # conta AWS do Datadog (sites comerciais)
    }))
  })

  validation {
    condition     = var.governanca_conta.orcamento.valor_mensal_usd > 0
    error_message = "governanca_conta.orcamento.valor_mensal_usd deve ser maior que zero."
  }

  validation {
    condition     = length(var.governanca_conta.orcamento.emails) > 0 && alltrue([for e in var.governanca_conta.orcamento.emails : can(regex("^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$", e))])
    error_message = "governanca_conta.orcamento.emails deve conter ao menos um e-mail válido."
  }
}
