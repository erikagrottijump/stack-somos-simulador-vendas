variable "nome_base" {
  description = "Prefixo de nomes dos recursos (<prefixo>-<ambiente>)."
  type        = string
}

variable "cidr_vpc" {
  description = "CIDR da VPC, de /16 a /22. Não pode sobrepor redes com as quais haverá conectividade."
  type        = string

  validation {
    condition     = can(cidrhost(var.cidr_vpc, 0)) && tonumber(split("/", var.cidr_vpc)[1]) >= 16 && tonumber(split("/", var.cidr_vpc)[1]) <= 22
    error_message = "cidr_vpc deve ser um CIDR IPv4 válido entre /16 e /22."
  }
}

variable "quantidade_azs" {
  description = "Número de zonas de disponibilidade. O ALB exige no mínimo 2."
  type        = number
  default     = 2

  validation {
    condition     = var.quantidade_azs >= 2 && var.quantidade_azs <= 3
    error_message = "quantidade_azs deve ser 2 ou 3."
  }
}

variable "nat_gateway_modo" {
  description = "Saída das subnets de aplicação para a internet: 'unico' (1 NAT, menor custo), 'por_az' (1 NAT por AZ, alta disponibilidade) ou 'nenhum'."
  type        = string
  default     = "unico"

  validation {
    condition     = contains(["unico", "por_az", "nenhum"], var.nat_gateway_modo)
    error_message = "nat_gateway_modo deve ser 'unico', 'por_az' ou 'nenhum'."
  }
}

variable "flow_logs" {
  description = "Configuração dos VPC Flow Logs. Nulo desabilita."
  type = object({
    tipo_trafego  = optional(string, "ALL")
    retencao_dias = optional(number, 30)
  })
  default = {}
}
