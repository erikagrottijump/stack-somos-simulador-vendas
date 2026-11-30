variable "nome_base" {
  description = "Prefixo de nomes dos recursos (<prefixo>-<ambiente>). Máximo de 27 caracteres (limite da conexão de repositório)."
  type        = string

  validation {
    condition     = length(var.nome_base) <= 27
    error_message = "nome_base deve ter no máximo 27 caracteres."
  }
}

variable "repositorio" {
  description = "Repositório Git da aplicação. PEND-002."
  type = object({
    provedor    = string           # GitHub | GitLab | Bitbucket | GitHubEnterpriseServer | GitLabSelfManaged
    id          = string           # ex.: "organizacao/repositorio"
    branch      = string           # branch que dispara o pipeline
    conexao_arn = optional(string) # conexão CodeConnections existente; nulo = criar
    buildspec   = optional(string, "buildspec.yml")
  })

  validation {
    condition     = contains(["GitHub", "GitLab", "Bitbucket", "GitHubEnterpriseServer", "GitLabSelfManaged"], var.repositorio.provedor)
    error_message = "provedor deve ser GitHub, GitLab, Bitbucket, GitHubEnterpriseServer ou GitLabSelfManaged."
  }
}

variable "arquitetura" {
  description = "Arquitetura da imagem: 'x86_64' ou 'arm64'. Deve ser igual à das instâncias."
  type        = string
  default     = "x86_64"
}

variable "tipo_computacao_build" {
  description = "Tamanho do ambiente CodeBuild."
  type        = string
  default     = "BUILD_GENERAL1_SMALL"
}

variable "ecr" {
  description = "Repositório de imagens."
  type = object({
    url = string
    arn = string
  })
}

variable "bucket_artefatos" {
  description = "Bucket de artefatos do pipeline e revisões do CodeDeploy."
  type = object({
    nome = string
    arn  = string
  })
}

variable "implantacao" {
  description = "Destino do deploy."
  type = object({
    asg_nome          = string
    target_group_nome = string
    configuracao      = optional(string, "CodeDeployDefault.OneAtATime")
  })
}

variable "aprovacao_manual" {
  description = "Inclui estágio de aprovação manual antes do deploy (recomendado em produção)."
  type        = bool
  default     = false
}

variable "retencao_logs_dias" {
  description = "Retenção dos logs de build."
  type        = number
  default     = 30
}
