locals {
  nome     = "${var.nome_base}-waf"
  bloquear = var.modo == "bloquear"

  # Grupos de regras gerenciados pela AWS, sem custo adicional além da regra (ADR-0013).
  grupos_gerenciados = {
    AWSManagedRulesAmazonIpReputationList = { prioridade = 10, excecoes = [] }
    AWSManagedRulesCommonRuleSet          = { prioridade = 20, excecoes = var.regras_em_contagem }
    AWSManagedRulesKnownBadInputsRuleSet  = { prioridade = 30, excecoes = [] }
  }
}

resource "aws_wafv2_web_acl" "this" {
  name        = local.nome
  description = "Protecao do ALB: regras gerenciadas da AWS e limite por IP"
  scope       = "REGIONAL"

  default_action {
    allow {}
  }

  dynamic "rule" {
    for_each = local.grupos_gerenciados

    content {
      name     = rule.key
      priority = rule.value.prioridade

      # none = usa a ação de cada regra do grupo (bloquear); count = só registra.
      override_action {
        dynamic "none" {
          for_each = local.bloquear ? [1] : []
          content {}
        }
        dynamic "count" {
          for_each = local.bloquear ? [] : [1]
          content {}
        }
      }

      statement {
        managed_rule_group_statement {
          vendor_name = "AWS"
          name        = rule.key

          dynamic "rule_action_override" {
            for_each = toset(rule.value.excecoes)

            content {
              name = rule_action_override.value
              action_to_use {
                count {}
              }
            }
          }
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        metric_name                = "${local.nome}-${rule.key}"
        sampled_requests_enabled   = true
      }
    }
  }

  rule {
    name     = "limite-por-ip"
    priority = 40

    action {
      dynamic "block" {
        for_each = local.bloquear ? [1] : []
        content {}
      }
      dynamic "count" {
        for_each = local.bloquear ? [] : [1]
        content {}
      }
    }

    statement {
      rate_based_statement {
        limit                 = var.limite_requisicoes_ip
        evaluation_window_sec = 300
        aggregate_key_type    = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${local.nome}-limite-por-ip"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = local.nome
    sampled_requests_enabled   = true
  }
}

resource "aws_wafv2_web_acl_association" "alb" {
  resource_arn = var.alb_arn
  web_acl_arn  = aws_wafv2_web_acl.this.arn
}

# ---------------------------------------------------------------- Logs
# O WAF exige o prefixo "aws-waf-logs-" no nome do log group.

resource "aws_cloudwatch_log_group" "waf" {
  name              = "aws-waf-logs-${var.nome_base}"
  retention_in_days = var.retencao_logs_dias
}

resource "aws_wafv2_web_acl_logging_configuration" "this" {
  resource_arn            = aws_wafv2_web_acl.this.arn
  log_destination_configs = [aws_cloudwatch_log_group.waf.arn]

  # Cookie de sessão do ALB (OIDC) e tokens não vão para os logs.
  redacted_fields {
    single_header {
      name = "cookie"
    }
  }

  redacted_fields {
    single_header {
      name = "authorization"
    }
  }
}
