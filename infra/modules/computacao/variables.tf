variable "nome_base" {
  description = "Prefixo de nomes dos recursos (<prefixo>-<ambiente>)."
  type        = string
}

variable "vpc_id" {
  description = "ID da VPC."
  type        = string
}

variable "subnets_ids" {
  description = "Subnets privadas da aplicação."
  type        = list(string)
}

variable "sg_alb_id" {
  description = "Security group do ALB (única origem permitida na porta da aplicação)."
  type        = string
}

variable "target_group_arns" {
  description = "Target groups em que as instâncias serão registradas."
  type        = list(string)
}

variable "porta_aplicacao" {
  description = "Porta em que o contêiner da aplicação escuta."
  type        = number
}

variable "arquitetura" {
  description = "Arquitetura de CPU: 'x86_64' ou 'arm64' (Graviton, menor custo). Deve casar com a imagem gerada no CI."
  type        = string
  default     = "x86_64"

  validation {
    condition     = contains(["x86_64", "arm64"], var.arquitetura)
    error_message = "arquitetura deve ser 'x86_64' ou 'arm64'."
  }
}

variable "tipo_instancia" {
  description = "Tipo de instância EC2 (compatível com a arquitetura). PEND-012."
  type        = string
  default     = "t3.medium"
}

variable "ami_id" {
  description = "AMI fixa. Nulo = Amazon Linux 2023 mais recente (cada nova AMI gera instance refresh no apply; fixe em produção)."
  type        = string
  default     = null
}

variable "volume_gb" {
  description = "Tamanho do volume raiz (GB)."
  type        = number
  default     = 30
}

variable "capacidade" {
  description = "Capacidade do Auto Scaling Group na criação. Mudanças posteriores não são aplicadas pelo Terraform (ver README)."
  type = object({
    minima   = number
    maxima   = number
    desejada = number
  })
  default = { minima = 1, maxima = 2, desejada = 1 }

  validation {
    condition     = var.capacidade.minima <= var.capacidade.desejada && var.capacidade.desejada <= var.capacidade.maxima
    error_message = "Requer minima <= desejada <= maxima."
  }
}

variable "cpu_alvo" {
  description = "Utilização média de CPU alvo para escalonamento (%)."
  type        = number
  default     = 60
}

variable "agendamentos" {
  description = "Ações agendadas de capacidade (ex.: horário comercial). Recorrência em cron."
  type = list(object({
    nome        = string
    recorrencia = string
    minima      = number
    maxima      = number
    desejada    = number
  }))
  default = []
}

variable "fuso_horario" {
  description = "Fuso horário das ações agendadas."
  type        = string
  default     = "America/Sao_Paulo"
}

variable "tipo_verificacao_saude" {
  description = "'ELB' (padrão) ou 'EC2'. Usar 'EC2' apenas até o primeiro deploy da aplicação (ver runbook)."
  type        = string
  default     = "ELB"

  validation {
    condition     = contains(["ELB", "EC2"], var.tipo_verificacao_saude)
    error_message = "tipo_verificacao_saude deve ser 'ELB' ou 'EC2'."
  }
}

variable "datadog" {
  description = "Agente Datadog nas instâncias (ADR-0013). Nulo = sem agente. O segredo guarda só a chave de API e precisa estar em permissoes.segredos_arns."
  type = object({
    segredo_arn  = string
    site         = string # ex.: datadoghq.com (US1), us5.datadoghq.com (US5)
    ambiente     = string # tag env
    servico      = string # tag service
    coletar_logs = bool   # logs dos contêineres pelo agente, além do CloudWatch
  })
  default = null
}

variable "monitoramento_detalhado" {
  description = "Métricas EC2 em 1 minuto (custo adicional)."
  type        = bool
  default     = false
}

variable "permissoes" {
  description = "Recursos que a aplicação pode acessar (menor privilégio)."
  type = object({
    ecr_repositorio_arn   = string
    log_group_arn         = string
    bucket_documentos_arn = string
    bucket_artefatos_arn  = string
    segredos_arns         = list(string)
  })
}

variable "variaveis_ambiente" {
  description = "Variáveis não secretas gravadas em /etc/aplicacao/ambiente.env (contrato infra → aplicação)."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for k, v in var.variaveis_ambiente : can(regex("^[A-Za-z_][A-Za-z0-9_]*$", k)) && !strcontains(v, "\n")])
    error_message = "variaveis_ambiente: nomes só com letras, números e '_' (sem começar por número), e valores sem quebra de linha."
  }
}
