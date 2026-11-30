variable "dominio" {
  description = "FQDN principal do certificado (ex.: simulador.exemplo.com.br)."
  type        = string
}

variable "nomes_alternativos" {
  description = "Nomes alternativos (SANs) do certificado."
  type        = list(string)
  default     = []
}

variable "zona_route53_id" {
  description = "ID da zona hospedada Route 53 onde serão criados os registros de validação DNS."
  type        = string
}

resource "aws_acm_certificate" "this" {
  domain_name               = var.dominio
  subject_alternative_names = var.nomes_alternativos
  validation_method         = "DNS"
  key_algorithm             = "RSA_2048"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_record" "validacao" {
  for_each = {
    for o in aws_acm_certificate.this.domain_validation_options : o.domain_name => {
      nome  = o.resource_record_name
      tipo  = o.resource_record_type
      valor = o.resource_record_value
    }
  }

  zone_id         = var.zona_route53_id
  name            = each.value.nome
  type            = each.value.tipo
  records         = [each.value.valor]
  ttl             = 300
  allow_overwrite = true
}

resource "aws_acm_certificate_validation" "this" {
  certificate_arn         = aws_acm_certificate.this.arn
  validation_record_fqdns = [for r in aws_route53_record.validacao : r.fqdn]
}

output "certificado_arn" {
  description = "ARN do certificado já validado (seguro para uso no listener HTTPS)."
  value       = aws_acm_certificate_validation.this.certificate_arn
}
