output "url_aplicacao" {
  description = "URL pública da aplicação."
  value       = "https://${var.dominio.nome}"
}

output "alb_dns" {
  description = "DNS do ALB (destino do CNAME quando o domínio não está no Route 53 desta conta)."
  value       = module.alb.alb_dns
}

output "waf" {
  description = "Web ACL do ALB e log group das requisições avaliadas (nulo se o WAF estiver desligado)."
  value = var.acesso.waf.habilitar ? {
    web_acl_arn    = module.waf[0].web_acl_arn
    log_group_nome = module.waf[0].log_group_nome
  } : null
}

output "nat_ips_publicos" {
  description = "IPs de saída da aplicação (liberação em firewalls de terceiros, ex.: CRM)."
  value       = module.rede.nat_ips_publicos
}

output "ecr_url" {
  description = "Repositório de imagens."
  value       = module.ecr.url
}

output "pipeline" {
  description = "Pipeline de entrega e status da conexão com o repositório."
  value = {
    nome           = module.cicd.pipeline_nome
    conexao_arn    = module.cicd.conexao_arn
    conexao_status = module.cicd.conexao_status
  }
}

output "banco" {
  description = "Endpoint e segredo do banco."
  value = {
    endereco    = module.banco_dados.endereco
    porta       = module.banco_dados.porta
    segredo_arn = module.banco_dados.segredo_mestre_arn
  }
}

output "segredos_aplicacao" {
  description = "Segredos criados sem valor: preencher fora do Terraform (runbook)."
  value       = module.segredos.arns
}

output "buckets" {
  description = "Buckets do ambiente."
  value = {
    documentos = module.bucket_documentos.nome
    artefatos  = module.bucket_artefatos.nome
    logs       = module.bucket_logs.nome
  }
}

output "asg_nome" {
  description = "Auto Scaling Group da aplicação."
  value       = module.computacao.asg_nome
}

output "topico_alarmes_arn" {
  description = "Tópico SNS de alarmes (confirmar as inscrições de e-mail)."
  value       = module.observabilidade.topico_alarmes_arn
}
