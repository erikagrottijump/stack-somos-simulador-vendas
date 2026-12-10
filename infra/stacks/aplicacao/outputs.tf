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

output "github_actions" {
  description = "Variáveis do environment do GitHub usado pelo workflow de entrega (templates/aplicacao/.github/workflows/entrega.yml)."
  value = {
    environment          = coalesce(var.cicd.github_environment, var.ambiente)
    AWS_REGION           = var.regiao
    AWS_ROLE_ARN         = module.cicd.github_role_arn
    ECR_REPOSITORIO      = module.ecr.url
    BUCKET_ARTEFATOS     = module.bucket_artefatos.nome
    PREFIXO_REVISOES     = module.cicd.prefixo_revisoes
    CODEDEPLOY_APLICACAO = module.cicd.codedeploy_aplicacao
    CODEDEPLOY_GRUPO     = module.cicd.codedeploy_grupo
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
