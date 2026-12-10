# ================================================================ Conta e identificação (arquivo do ambiente, seções 1 e 2)

variable "conta_aws_id" {
  description = "ID da conta AWS de destino. O provider recusa operar em qualquer outra conta."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.conta_aws_id))
    error_message = "conta_aws_id deve ter 12 dígitos."
  }
}

variable "regiao" {
  description = "Região AWS."
  type        = string
}

variable "prefixo" {
  description = "Prefixo de nomes de recursos (white label)."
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

# ================================================================ Ambiente (arquivo do ambiente, seção 4)

variable "ambiente" {
  description = "Nome do ambiente (ex.: dev, hml, prd)."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,7}$", var.ambiente))
    error_message = "ambiente: 2 a 8 caracteres, minúsculas e números, começando por letra."
  }
}

variable "rede" {
  description = "Rede do ambiente. PEND-004 (CIDR), PEND-011 (NAT)."
  type = object({
    cidr_vpc         = string
    quantidade_azs   = optional(number, 2)
    nat_gateway_modo = optional(string, "unico")
    flow_logs = optional(object({
      tipo_trafego  = optional(string, "ALL")
      retencao_dias = optional(number, 30)
    }), {})
  })
}

variable "dominio" {
  description = <<-EOT
    Domínio da aplicação. PEND-007.
    - Com zona Route 53 nesta conta: informe zona_route53_id (certificado e registro DNS são criados).
    - Sem zona: informe certificado_arn_existente e crie o CNAME para o ALB fora do Terraform.
  EOT
  type = object({
    nome                      = string
    zona_route53_id           = optional(string)
    certificado_arn_existente = optional(string)
  })

  validation {
    condition     = (var.dominio.zona_route53_id == null) != (var.dominio.certificado_arn_existente == null)
    error_message = "Informe exatamente um entre dominio.zona_route53_id e dominio.certificado_arn_existente."
  }

  validation {
    condition     = can(regex("^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z]{2,}$", var.dominio.nome))
    error_message = "dominio.nome deve ser um FQDN válido (ex.: simulador.exemplo.com.br)."
  }

  validation {
    condition     = var.dominio.zona_route53_id == null || can(regex("^Z[A-Z0-9]{5,31}$", var.dominio.zona_route53_id))
    error_message = "dominio.zona_route53_id deve ser um ID de zona Route 53 (ex.: Z0123456789ABCDEFGHIJ)."
  }
}

variable "acesso" {
  description = "Controle de acesso de borda. PEND-006 (IdP), ADR-0013 (WAF)."
  type = object({
    cidrs_permitidos = optional(list(string), ["0.0.0.0/0"])
    oidc = optional(object({
      emissor               = string
      endpoint_autorizacao  = string
      endpoint_token        = string
      endpoint_userinfo     = string
      client_id             = string
      client_secret_arn     = string
      escopo                = optional(string, "openid email profile")
      tempo_sessao_segundos = optional(number, 28800)
    }))
    # Exige decisão explícita para expor a aplicação sem autenticação no ALB.
    permitir_sem_autenticacao = optional(bool, false)
    waf = optional(object({ # AWS WAF no ALB (ADR-0013)
      habilitar             = optional(bool, true)
      modo                  = optional(string, "bloquear")                      # bloquear | contar
      limite_requisicoes_ip = optional(number, 10000)                           # por IP, em 5 minutos
      regras_em_contagem    = optional(list(string), ["SizeRestrictions_BODY"]) # CommonRuleSet: só contam
    }), {})
  })
  default = {}

  validation {
    condition     = var.acesso.oidc != null || var.acesso.permitir_sem_autenticacao
    error_message = "Configure acesso.oidc ou declare explicitamente acesso.permitir_sem_autenticacao = true."
  }
}

variable "aplicacao" {
  description = "Contrato da aplicação. PEND-010."
  type = object({
    porta                = optional(number, 8080)
    caminho_health_check = optional(string, "/health")
    segredos             = optional(set(string), []) # ex.: ["crm"]
    variaveis_extras     = optional(map(string), {}) # variáveis não secretas adicionais
  })
  default = {}
}

variable "computacao" {
  description = "Instâncias da aplicação. PEND-012."
  type = object({
    arquitetura            = optional(string, "x86_64")
    tipo_instancia         = optional(string, "t3.medium")
    ami_id                 = optional(string)
    volume_gb              = optional(number, 30)
    minima                 = optional(number, 1)
    maxima                 = optional(number, 2)
    desejada               = optional(number, 1)
    cpu_alvo               = optional(number, 60)
    tipo_verificacao_saude = optional(string, "ELB")
    agendamentos = optional(list(object({
      nome        = string
      recorrencia = string
      minima      = number
      maxima      = number
      desejada    = number
    })), [])
  })
  default = {}
}

variable "banco" {
  description = "Banco de dados. PEND-008 (backup), PEND-012 (classe)."
  type = object({
    versao_motor            = optional(string, "17")
    classe_instancia        = optional(string, "db.t4g.medium")
    armazenamento_gb        = optional(number, 20)
    armazenamento_maximo_gb = optional(number, 100)
    multi_az                = optional(bool, false)
    nome_banco              = optional(string, "aplicacao")
    versao_senha            = optional(number, 1) # incrementar para trocar a senha (ADR-0012)
    retencao_backup_dias    = optional(number, 7)
    protecao_exclusao       = optional(bool, true)
    agenda = optional(object({ # liga/desliga agendado (ambientes não produtivos)
      iniciar = string         # ex.: "cron(0 8 ? * MON-FRI *)"
      parar   = string         # ex.: "cron(0 18 ? * MON-FRI *)"
      fuso    = optional(string, "America/Sao_Paulo")
    }))
  })
  default = {}
}

variable "armazenamento" {
  description = "Buckets S3 do ambiente."
  type = object({
    dias_expirar_versoes_documentos = optional(number, 90)
    dias_retencao_logs_alb          = optional(number, 90)
    dias_retencao_artefatos         = optional(number) # nulo = nunca expira: instâncias novas baixam daqui a última revisão
  })
  default = {}
}

variable "cicd" {
  description = "Entrega pelo GitHub Actions (ADR-0013). PEND-002."
  type = object({
    repositorio         = string           # repositório da APLICAÇÃO no GitHub: "organizacao/repositorio"
    github_environment  = optional(string) # environment do GitHub que pode implantar; nulo = nome do ambiente
    configuracao_deploy = optional(string, "CodeDeployDefault.OneAtATime")
  })
}

variable "observabilidade" {
  description = "Logs, alarmes e Datadog (ADR-0013). PEND-024."
  type = object({
    emails_alarme      = optional(list(string), [])
    retencao_logs_dias = optional(number, 30)
    datadog = optional(object({
      habilitar    = optional(bool, false)
      site         = optional(string, "datadoghq.com")
      coletar_logs = optional(bool, false) # logs também no Datadog (custo em dobro)
    }), {})
  })
  default = {}
}

variable "protecao_exclusao" {
  description = "Proteção contra exclusão de ALB. Desligar apenas em ambientes descartáveis."
  type        = bool
  default     = true
}
