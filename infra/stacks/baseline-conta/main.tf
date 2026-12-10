# Baseline de governança da conta (ADR-0008). Aplicada UMA vez por conta, antes dos ambientes.

data "aws_caller_identity" "atual" {}
data "aws_partition" "atual" {}

locals {
  conta      = data.aws_caller_identity.atual.account_id
  particao   = data.aws_partition.atual.partition
  trilha     = "${var.prefixo}-conta"
  cloudtrail = var.governanca_conta.cloudtrail
}

# ---------------------------------------------------------------- Proteções de conta (sem custo)

resource "aws_ebs_encryption_by_default" "this" {
  enabled = true
}

resource "aws_s3_account_public_access_block" "this" {
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_accessanalyzer_analyzer" "this" {
  analyzer_name = "${var.prefixo}-conta"
  type          = "ACCOUNT"
}

# ---------------------------------------------------------------- CloudTrail (diagrama: auditoria AWS)

module "bucket_cloudtrail" {
  source = "../../modules/s3-bucket"
  count  = local.cloudtrail.habilitar ? 1 : 0

  nome                 = "${var.prefixo}-cloudtrail-${local.conta}-${var.regiao}"
  versionamento        = true
  dias_expirar_objetos = local.cloudtrail.retencao_dias
  # Ao expirar, o log vira versão antiga; sem esta regra ficaria guardado (e cobrado) para sempre.
  # 30 dias: janela para recuperar uma exclusão acidental.
  dias_expirar_versoes_antigas = 30
  politicas_adicionais         = [data.aws_iam_policy_document.cloudtrail_bucket[0].json]
}

data "aws_iam_policy_document" "cloudtrail_bucket" {
  count = local.cloudtrail.habilitar ? 1 : 0

  statement {
    sid       = "CloudTrailAcl"
    actions   = ["s3:GetBucketAcl"]
    resources = ["arn:${local.particao}:s3:::${var.prefixo}-cloudtrail-${local.conta}-${var.regiao}"]

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = ["arn:${local.particao}:cloudtrail:${var.regiao}:${local.conta}:trail/${local.trilha}"]
    }
  }

  statement {
    sid       = "CloudTrailEscrita"
    actions   = ["s3:PutObject"]
    resources = ["arn:${local.particao}:s3:::${var.prefixo}-cloudtrail-${local.conta}-${var.regiao}/AWSLogs/${local.conta}/*"]

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "s3:x-amz-acl"
      values   = ["bucket-owner-full-control"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = ["arn:${local.particao}:cloudtrail:${var.regiao}:${local.conta}:trail/${local.trilha}"]
    }
  }
}

resource "aws_cloudtrail" "this" {
  count = local.cloudtrail.habilitar ? 1 : 0

  name                          = local.trilha
  s3_bucket_name                = module.bucket_cloudtrail[0].nome
  is_multi_region_trail         = true
  include_global_service_events = true
  enable_log_file_validation    = true

  # A política do bucket precisa existir antes da criação da trilha.
  depends_on = [module.bucket_cloudtrail]
}

# ---------------------------------------------------------------- Detecção (opcional)

resource "aws_guardduty_detector" "this" {
  count  = var.governanca_conta.habilitar_guardduty ? 1 : 0
  enable = true
}

# ---------------------------------------------------------------- GitHub Actions (ADR-0013)
# Permite que os workflows do GitHub assumam roles na conta sem chaves de acesso.
# As roles (uma por ambiente, restritas a repositório e environment) ficam no módulo cicd.

resource "aws_iam_openid_connect_provider" "github" {
  count = var.governanca_conta.criar_provedor_oidc_github ? 1 : 0

  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

# ---------------------------------------------------------------- Datadog (ADR-0013)
# O Datadog assume esta role (com external ID) para ler métricas do CloudWatch e metadados
# dos recursos: ALB, RDS, WAF, NAT, EC2 e Auto Scaling. Só leitura, sem acesso a dados.

data "aws_iam_policy_document" "confianca_datadog" {
  count = var.governanca_conta.datadog != null ? 1 : 0

  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = ["arn:${local.particao}:iam::${var.governanca_conta.datadog.conta_datadog}:root"]
    }

    condition {
      test     = "StringEquals"
      variable = "sts:ExternalId"
      values   = [var.governanca_conta.datadog.external_id]
    }
  }
}

resource "aws_iam_role" "datadog" {
  count = var.governanca_conta.datadog != null ? 1 : 0

  name               = "${var.prefixo}-datadog-integracao"
  description        = "Integracao AWS do Datadog: leitura de metricas e metadados"
  assume_role_policy = data.aws_iam_policy_document.confianca_datadog[0].json
}

data "aws_iam_policy_document" "datadog" {
  statement {
    sid = "Metricas"
    actions = [
      "cloudwatch:DescribeAlarms",
      "cloudwatch:GetMetricData",
      "cloudwatch:GetMetricStatistics",
      "cloudwatch:ListMetrics",
      "tag:GetResources",
      "tag:GetTagKeys",
      "tag:GetTagValues",
    ]
    resources = ["*"]
  }

  statement {
    sid = "Metadados"
    actions = [
      "autoscaling:Describe*",
      "ec2:Describe*",
      "elasticloadbalancing:Describe*",
      "rds:Describe*",
      "rds:ListTagsForResource",
      "wafv2:ListWebACLs",
      "wafv2:GetWebACL",
      "wafv2:ListTagsForResource",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "datadog" {
  count = var.governanca_conta.datadog != null ? 1 : 0

  name   = "leitura-metricas"
  role   = aws_iam_role.datadog[0].id
  policy = data.aws_iam_policy_document.datadog.json
}

# ---------------------------------------------------------------- Custos (diagrama: AWS Budgets)

resource "aws_budgets_budget" "conta" {
  name         = "${var.prefixo}-conta-mensal"
  budget_type  = "COST"
  limit_amount = tostring(var.governanca_conta.orcamento.valor_mensal_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  dynamic "notification" {
    for_each = toset(var.governanca_conta.orcamento.percentuais_alerta)

    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value
      threshold_type             = "PERCENTAGE"
      notification_type          = "ACTUAL"
      subscriber_email_addresses = var.governanca_conta.orcamento.emails
    }
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = var.governanca_conta.orcamento.emails
  }
}
