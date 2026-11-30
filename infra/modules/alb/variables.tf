variable "nome_base" {
  description = "Prefixo de nomes dos recursos (<prefixo>-<ambiente>). Máximo de 28 caracteres por causa do limite de 32 do ALB."
  type        = string

  validation {
    condition     = length(var.nome_base) <= 28
    error_message = "nome_base deve ter no máximo 28 caracteres."
  }
}

variable "vpc_id" {
  description = "ID da VPC."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR da VPC (destino permitido na saída do ALB)."
  type        = string
}

variable "subnets_publicas_ids" {
  description = "Subnets públicas (mínimo 2 AZs)."
  type        = list(string)
}

variable "cidrs_permitidos" {
  description = "CIDRs com acesso HTTP/HTTPS ao ALB. Restringir a faixas corporativas quando possível."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "certificado_arn" {
  description = "ARN do certificado ACM do listener HTTPS."
  type        = string
}

variable "politica_tls" {
  description = "Política TLS do listener HTTPS."
  type        = string
  default     = "ELBSecurityPolicy-TLS13-1-2-Res-2021-06"
}

variable "porta_aplicacao" {
  description = "Porta em que a aplicação escuta nas instâncias."
  type        = number
}

variable "caminho_health_check" {
  description = "Caminho HTTP de health check da aplicação (não deve exigir autenticação)."
  type        = string
  default     = "/health"
}

variable "tempo_ocioso_segundos" {
  description = "Idle timeout do ALB. Aumentar se houver requisições longas (ex.: geração síncrona de PDF)."
  type        = number
  default     = 120
}

variable "protecao_exclusao" {
  description = "Impede a exclusão acidental do ALB."
  type        = bool
  default     = true
}

variable "bucket_logs_nome" {
  description = "Bucket para access logs do ALB (SSE-S3). Nulo desabilita."
  type        = string
  default     = null
}

variable "oidc" {
  description = "Autenticação OIDC no IdP corporativo. Nulo = ALB sem autenticação (controlado pela stack)."
  type = object({
    emissor               = string
    endpoint_autorizacao  = string
    endpoint_token        = string
    endpoint_userinfo     = string
    client_id             = string
    client_secret_arn     = string # Secrets Manager; valor = client secret em texto puro
    escopo                = optional(string, "openid email profile")
    tempo_sessao_segundos = optional(number, 28800)
  })
  default = null
}
