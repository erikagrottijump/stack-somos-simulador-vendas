variable "nome_base" {
  description = "Prefixo de nomes dos recursos (<prefixo>-<ambiente>)."
  type        = string
}

variable "retencao_logs_dias" {
  description = "Retenção do log group da aplicação."
  type        = number
  default     = 30
}

variable "emails_alarme" {
  description = "E-mails que recebem os alarmes (cada um precisa confirmar a inscrição no SNS)."
  type        = list(string)
  default     = []
}

variable "alb_arn_sufixo" {
  description = "Sufixo do ARN do ALB."
  type        = string
}

variable "target_group_arn_sufixo" {
  description = "Sufixo do ARN do target group."
  type        = string
}

variable "banco_identificador" {
  description = "Identificador da instância RDS."
  type        = string
}

variable "asg_nome" {
  description = "Nome do Auto Scaling Group (o alarme de aplicação fora do ar só dispara com capacidade desejada > 0)."
  type        = string
}

variable "limiares" {
  description = "Limiares dos alarmes."
  type = object({
    alb_5xx_por_5min           = optional(number, 10)
    alb_latencia_p95_segundos  = optional(number, 3)
    rds_cpu_percentual         = optional(number, 80)
    rds_armazenamento_livre_gb = optional(number, 5)
    rds_memoria_livre_mb       = optional(number, 256)
    sem_alvos_minutos          = optional(number, 10) # inclui o tempo de boot de uma instância nova
  })
  default = {}
}
