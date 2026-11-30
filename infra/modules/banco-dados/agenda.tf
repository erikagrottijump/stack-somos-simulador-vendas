# Liga/desliga agendado do RDS (opcional). Usado em dev/hml para reduzir custo (estimativa de custos: 30% do mês).
# Observação: o RDS religa sozinho após 7 dias parado; a agenda semanal cobre esse limite.

data "aws_caller_identity" "atual" {}

resource "aws_scheduler_schedule_group" "banco" {
  count = var.agenda == null ? 0 : 1
  name  = "${local.identificador}-agenda"
}

data "aws_iam_policy_document" "agenda_confianca" {
  count = var.agenda == null ? 0 : 1

  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["scheduler.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.atual.account_id]
    }
  }
}

resource "aws_iam_role" "agenda" {
  count = var.agenda == null ? 0 : 1

  name               = "${local.identificador}-agenda"
  assume_role_policy = data.aws_iam_policy_document.agenda_confianca[0].json
}

data "aws_iam_policy_document" "agenda" {
  count = var.agenda == null ? 0 : 1

  statement {
    actions   = ["rds:StartDBInstance", "rds:StopDBInstance"]
    resources = [aws_db_instance.this.arn]
  }
}

resource "aws_iam_role_policy" "agenda" {
  count = var.agenda == null ? 0 : 1

  name   = "liga-desliga-banco"
  role   = aws_iam_role.agenda[0].id
  policy = data.aws_iam_policy_document.agenda[0].json
}

resource "aws_scheduler_schedule" "banco" {
  for_each = var.agenda == null ? {} : {
    iniciar = { expressao = var.agenda.iniciar, acao = "startDBInstance" }
    parar   = { expressao = var.agenda.parar, acao = "stopDBInstance" }
  }

  name                         = "${local.identificador}-${each.key}"
  group_name                   = aws_scheduler_schedule_group.banco[0].name
  schedule_expression          = each.value.expressao
  schedule_expression_timezone = var.agenda.fuso

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = "arn:aws:scheduler:::aws-sdk:rds:${each.value.acao}"
    role_arn = aws_iam_role.agenda[0].arn
    input    = jsonencode({ DbInstanceIdentifier = aws_db_instance.this.identifier })

    retry_policy {
      maximum_retry_attempts = 3
    }
  }
}
