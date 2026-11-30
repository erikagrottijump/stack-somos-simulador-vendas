output "vpc_id" {
  description = "ID da VPC."
  value       = aws_vpc.this.id
}

output "vpc_cidr" {
  description = "CIDR da VPC."
  value       = aws_vpc.this.cidr_block
}

output "azs" {
  description = "Zonas de disponibilidade utilizadas."
  value       = local.azs
}

output "subnets_publicas_ids" {
  description = "Subnets públicas (ALB e NAT)."
  value       = [for az in local.azs : aws_subnet.publica[az].id]
}

output "subnets_aplicacao_ids" {
  description = "Subnets privadas da aplicação (EC2), com saída via NAT."
  value       = [for az in local.azs : aws_subnet.aplicacao[az].id]
}

output "subnets_dados_ids" {
  description = "Subnets privadas de dados (RDS), sem rota para a internet."
  value       = [for az in local.azs : aws_subnet.dados[az].id]
}

output "nat_ips_publicos" {
  description = "IPs públicos de saída (para liberação em firewalls de terceiros, ex.: CRM)."
  value       = [for e in aws_eip.nat : e.public_ip]
}
