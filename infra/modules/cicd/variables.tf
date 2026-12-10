variable "nome_base" {
  description = "Prefixo de nomes dos recursos (<prefixo>-<ambiente>)."
  type        = string
}

variable "github" {
  description = "Origem das entregas: repositório da aplicação e environment do GitHub que podem assumir a role. PEND-002."
  type = object({
    provedor_oidc_arn = string # provedor token.actions.githubusercontent.com da conta (stack conta)
    repositorio       = string # "organizacao/repositorio"
    environment       = string # environment do GitHub declarado no job de entrega
  })

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github.repositorio))
    error_message = "github.repositorio deve estar no formato organizacao/repositorio."
  }

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+$", var.github.environment))
    error_message = "github.environment deve conter só letras, números, '.', '_' ou '-'."
  }
}

variable "ecr" {
  description = "Repositório de imagens."
  type = object({
    url = string
    arn = string
  })
}

variable "bucket_artefatos" {
  description = "Bucket das revisões do CodeDeploy."
  type = object({
    nome = string
    arn  = string
  })
}

variable "prefixo_revisoes" {
  description = "Prefixo, no bucket de artefatos, onde o workflow grava as revisões (a role do GitHub só grava nele)."
  type        = string
  default     = "revisoes"
}

variable "implantacao" {
  description = "Destino do deploy."
  type = object({
    asg_nome          = string
    target_group_nome = string
    configuracao      = optional(string, "CodeDeployDefault.OneAtATime")
  })
}
