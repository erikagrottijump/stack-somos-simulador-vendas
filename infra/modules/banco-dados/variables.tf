variable "nome_base" {
  description = "Prefixo de nomes dos recursos (<prefixo>-<ambiente>)."
  type        = string
}

variable "vpc_id" {
  description = "ID da VPC."
  type        = string
}

variable "subnets_ids" {
  description = "Subnets privadas de dados (mínimo 2 AZs, exigência do DB subnet group)."
  type        = list(string)
}

variable "sg_origem" {
  description = "Security groups autorizados a conectar no banco: mapa nome lógico -> ID (chaves fixas, ex.: { aplicacao = sg-... })."
  type        = map(string)
}

variable "versao_motor" {
  description = "Versão principal do PostgreSQL (ex.: '17'). Versões menores são atualizadas automaticamente na janela de manutenção."
  type        = string
  default     = "17"
}

variable "classe_instancia" {
  description = "Classe da instância RDS. PEND-012."
  type        = string
  default     = "db.t4g.medium"
}

variable "armazenamento_gb" {
  description = "Armazenamento inicial (GB, gp3)."
  type        = number
  default     = 20
}

variable "armazenamento_maximo_gb" {
  description = "Limite do autoscaling de armazenamento (GB)."
  type        = number
  default     = 100
}

variable "multi_az" {
  description = "Instância standby em outra AZ. A arquitetura enxuta usa false (ADR-0002, risco R1)."
  type        = bool
  default     = false
}

variable "nome_banco" {
  description = "Nome do banco de dados inicial."
  type        = string
  default     = "aplicacao"
}

variable "usuario_mestre" {
  description = "Usuário mestre, usado também pela aplicação (ADR-0012). A senha é gerada pelo Terraform e gravada no segredo."
  type        = string
  default     = "app_admin"
}

variable "versao_senha" {
  description = "Versão da senha mestre. Incrementar gera uma senha nova e a grava no segredo e no RDS (a aplicação precisa reler o segredo)."
  type        = number
  default     = 1
}

variable "nome_segredo" {
  description = "Nome do segredo da senha mestre no Secrets Manager. Nulo = '<nome_base>-banco-mestre'."
  type        = string
  default     = null
}

variable "backup" {
  description = "Backup e manutenção. Horários em UTC. PEND-008 (RTO/RPO)."
  type = object({
    retencao_dias     = optional(number, 7)
    janela_backup     = optional(string, "06:00-07:00")         # 03:00-04:00 BRT
    janela_manutencao = optional(string, "sun:07:00-sun:08:00") # dom 04:00-05:00 BRT
  })
  default = {}

  validation {
    condition     = var.backup.retencao_dias >= 1 && var.backup.retencao_dias <= 35
    error_message = "retencao_dias deve estar entre 1 e 35 (0 desabilitaria backups)."
  }
}

variable "protecao_exclusao" {
  description = "Impede a exclusão da instância."
  type        = bool
  default     = true
}

variable "kms_chave_arn" {
  description = "Chave KMS do cliente para criptografia. Nulo = chave gerenciada aws/rds."
  type        = string
  default     = null
}

variable "insights_desempenho" {
  description = "Performance Insights (retenção de 7 dias sem custo)."
  type        = bool
  default     = true
}

variable "retencao_logs_dias" {
  description = "Retenção dos logs do PostgreSQL exportados para o CloudWatch."
  type        = number
  default     = 30
}

variable "parametros" {
  description = "Parâmetros adicionais do PostgreSQL (somados aos padrões de segurança)."
  type        = map(string)
  default     = {}
}

variable "agenda" {
  description = <<-EOT
    Liga/desliga o banco por agenda (EventBridge Scheduler), para ambientes não produtivos.
    Expressões no formato do EventBridge, ex.: "cron(0 8 ? * MON-FRI *)". Nulo = sempre ligado.
  EOT
  type = object({
    iniciar = string
    parar   = string
    fuso    = optional(string, "America/Sao_Paulo")
  })
  default = null
}
