# Composição de um ambiente da aplicação (arquitetura v2, ADR-0002).
# Genérica (white label): todo valor específico de cliente vem de implantacoes/<cliente>/ (ADR-0007).

data "aws_caller_identity" "atual" {}
data "aws_partition" "atual" {}
data "aws_elb_service_account" "regiao" {}

locals {
  nome_base = "${var.prefixo}-${var.ambiente}"
  conta     = data.aws_caller_identity.atual.account_id
  particao  = data.aws_partition.atual.partition
  sufixo_s3 = "${local.conta}-${var.regiao}" # unicidade global de buckets

  bucket_logs_nome = "${local.nome_base}-logs-${local.sufixo_s3}"

  certificado_arn = (
    var.dominio.certificado_arn_existente != null
    ? var.dominio.certificado_arn_existente
    : module.certificado[0].certificado_arn
  )
}

# ================================================================ Rede

module "rede" {
  source = "../../modules/rede"

  nome_base        = local.nome_base
  cidr_vpc         = var.rede.cidr_vpc
  quantidade_azs   = var.rede.quantidade_azs
  nat_gateway_modo = var.rede.nat_gateway_modo
  flow_logs        = var.rede.flow_logs
}

# ================================================================ Armazenamento

module "bucket_documentos" {
  source = "../../modules/s3-bucket"

  nome                         = "${local.nome_base}-docs-${local.sufixo_s3}"
  versionamento                = true
  dias_expirar_versoes_antigas = var.armazenamento.dias_expirar_versoes_documentos
}

# Guarda a revisão em uso: o CodeDeploy a baixa em toda instância nova do ASG. Por isso não expira por idade (padrão).
module "bucket_artefatos" {
  source = "../../modules/s3-bucket"

  nome                         = "${local.nome_base}-cicd-${local.sufixo_s3}"
  versionamento                = true
  dias_expirar_versoes_antigas = 30
  dias_expirar_objetos         = var.armazenamento.dias_retencao_artefatos
}

data "aws_iam_policy_document" "logs_alb" {
  statement {
    sid       = "EntregaLogsAlb"
    actions   = ["s3:PutObject"]
    resources = ["arn:${local.particao}:s3:::${local.bucket_logs_nome}/alb/AWSLogs/${local.conta}/*"]

    principals {
      type        = "AWS"
      identifiers = [data.aws_elb_service_account.regiao.arn]
    }
  }
}

module "bucket_logs" {
  source = "../../modules/s3-bucket"

  nome                 = local.bucket_logs_nome
  versionamento        = false
  dias_expirar_objetos = var.armazenamento.dias_retencao_logs_alb
  politicas_adicionais = [data.aws_iam_policy_document.logs_alb.json]
}

# ================================================================ Imagens e segredos

module "ecr" {
  source = "../../modules/ecr"

  nome = "${local.nome_base}-aplicacao"
}

module "segredos" {
  source = "../../modules/segredos"

  caminho = "${var.prefixo}/${var.ambiente}"
  # "datadog": chave de API do agente (valor gravado fora do Terraform, ver runbook).
  nomes = setunion(var.aplicacao.segredos, var.observabilidade.datadog.habilitar ? ["datadog"] : [])
}

# ================================================================ Acesso

module "certificado" {
  source = "../../modules/certificado"
  count  = var.dominio.zona_route53_id != null ? 1 : 0

  dominio         = var.dominio.nome
  zona_route53_id = var.dominio.zona_route53_id
}

module "alb" {
  source = "../../modules/alb"

  nome_base            = local.nome_base
  vpc_id               = module.rede.vpc_id
  vpc_cidr             = module.rede.vpc_cidr
  subnets_publicas_ids = module.rede.subnets_publicas_ids
  cidrs_permitidos     = var.acesso.cidrs_permitidos
  certificado_arn      = local.certificado_arn
  porta_aplicacao      = var.aplicacao.porta
  caminho_health_check = var.aplicacao.caminho_health_check
  protecao_exclusao    = var.protecao_exclusao
  bucket_logs_nome     = module.bucket_logs.nome
  oidc                 = var.acesso.oidc

  depends_on = [module.bucket_logs] # política de entrega de logs antes do ALB
}

module "waf" {
  source = "../../modules/waf"
  count  = var.acesso.waf.habilitar ? 1 : 0

  nome_base             = local.nome_base
  alb_arn               = module.alb.alb_arn
  modo                  = var.acesso.waf.modo
  limite_requisicoes_ip = var.acesso.waf.limite_requisicoes_ip
  regras_em_contagem    = var.acesso.waf.regras_em_contagem
  retencao_logs_dias    = var.observabilidade.retencao_logs_dias
}

resource "aws_route53_record" "aplicacao" {
  count = var.dominio.zona_route53_id != null ? 1 : 0

  zone_id = var.dominio.zona_route53_id
  name    = var.dominio.nome
  type    = "A"

  alias {
    name                   = module.alb.alb_dns
    zone_id                = module.alb.alb_zona_id
    evaluate_target_health = true
  }
}

# ================================================================ Observabilidade

module "observabilidade" {
  source = "../../modules/observabilidade"

  nome_base               = local.nome_base
  retencao_logs_dias      = var.observabilidade.retencao_logs_dias
  emails_alarme           = var.observabilidade.emails_alarme
  alb_arn_sufixo          = module.alb.alb_arn_sufixo
  target_group_arn_sufixo = module.alb.target_group_arn_sufixo
  banco_identificador     = module.banco_dados.identificador
  asg_nome                = module.computacao.asg_nome
}

# ================================================================ Dados

module "banco_dados" {
  source = "../../modules/banco-dados"

  nome_base               = local.nome_base
  vpc_id                  = module.rede.vpc_id
  subnets_ids             = module.rede.subnets_dados_ids
  sg_origem               = { aplicacao = module.computacao.sg_aplicacao_id }
  versao_motor            = var.banco.versao_motor
  classe_instancia        = var.banco.classe_instancia
  armazenamento_gb        = var.banco.armazenamento_gb
  armazenamento_maximo_gb = var.banco.armazenamento_maximo_gb
  multi_az                = var.banco.multi_az
  nome_banco              = var.banco.nome_banco
  versao_senha            = var.banco.versao_senha
  nome_segredo            = "${var.prefixo}/${var.ambiente}/banco"
  protecao_exclusao       = var.banco.protecao_exclusao
  backup                  = { retencao_dias = var.banco.retencao_backup_dias }
  agenda                  = var.banco.agenda
}

# ================================================================ Aplicação

module "computacao" {
  source = "../../modules/computacao"

  nome_base              = local.nome_base
  vpc_id                 = module.rede.vpc_id
  subnets_ids            = module.rede.subnets_aplicacao_ids
  sg_alb_id              = module.alb.sg_alb_id
  target_group_arns      = [module.alb.target_group_arn]
  porta_aplicacao        = var.aplicacao.porta
  arquitetura            = var.computacao.arquitetura
  tipo_instancia         = var.computacao.tipo_instancia
  ami_id                 = var.computacao.ami_id
  volume_gb              = var.computacao.volume_gb
  cpu_alvo               = var.computacao.cpu_alvo
  tipo_verificacao_saude = var.computacao.tipo_verificacao_saude
  agendamentos           = var.computacao.agendamentos

  datadog = var.observabilidade.datadog.habilitar ? {
    segredo_arn  = module.segredos.arns["datadog"]
    site         = var.observabilidade.datadog.site
    ambiente     = var.ambiente
    servico      = var.prefixo
    coletar_logs = var.observabilidade.datadog.coletar_logs
  } : null

  capacidade = {
    minima   = var.computacao.minima
    maxima   = var.computacao.maxima
    desejada = var.computacao.desejada
  }

  permissoes = {
    ecr_repositorio_arn   = module.ecr.arn
    log_group_arn         = module.observabilidade.log_group_arn
    bucket_documentos_arn = module.bucket_documentos.arn
    bucket_artefatos_arn  = module.bucket_artefatos.arn
    segredos_arns         = concat(values(module.segredos.arns), [module.banco_dados.segredo_mestre_arn])
  }

  # Contrato infra -> aplicação (docs/contratos/contrato-aplicacao.md).
  variaveis_ambiente = merge(
    {
      APP_AMBIENTE          = var.ambiente
      APP_SERVICO           = var.prefixo
      APP_HEALTH_CHECK      = var.aplicacao.caminho_health_check
      APP_LOG_GROUP         = module.observabilidade.log_group_nome
      APP_BUCKET_DOCUMENTOS = module.bucket_documentos.nome
      APP_SEGREDOS_PREFIXO  = "${module.segredos.caminho}/"
      BANCO_HOST            = module.banco_dados.endereco
      BANCO_PORTA           = tostring(module.banco_dados.porta)
      BANCO_NOME            = module.banco_dados.nome_banco
      BANCO_SEGREDO_ARN     = module.banco_dados.segredo_mestre_arn
    },
    var.aplicacao.variaveis_extras,
  )
}

# ================================================================ Entrega

# Provedor OIDC do GitHub, criado uma vez por conta na stack "conta" (ADR-0013).
data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

module "cicd" {
  source = "../../modules/cicd"

  nome_base = local.nome_base

  github = {
    provedor_oidc_arn = data.aws_iam_openid_connect_provider.github.arn
    repositorio       = var.cicd.repositorio
    environment       = coalesce(var.cicd.github_environment, var.ambiente)
  }

  ecr = {
    url = module.ecr.url
    arn = module.ecr.arn
  }

  bucket_artefatos = {
    nome = module.bucket_artefatos.nome
    arn  = module.bucket_artefatos.arn
  }

  implantacao = {
    asg_nome          = module.computacao.asg_nome
    target_group_nome = module.alb.target_group_nome
    configuracao      = var.cicd.configuracao_deploy
  }
}
