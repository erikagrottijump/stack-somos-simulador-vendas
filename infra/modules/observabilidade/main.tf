resource "aws_cloudwatch_log_group" "aplicacao" {
  name              = "/${var.nome_base}/aplicacao"
  retention_in_days = var.retencao_logs_dias
}

# Tópico sem criptografia KMS: a chave gerenciada aws/sns não permite publicação pelo CloudWatch,
# e o conteúdo dos alarmes não é sensível. Usar CMK se exigido pela política do cliente.
resource "aws_sns_topic" "alarmes" {
  name = "${var.nome_base}-alarmes"
}

resource "aws_sns_topic_subscription" "email" {
  for_each = toset(var.emails_alarme)

  topic_arn = aws_sns_topic.alarmes.arn
  protocol  = "email"
  endpoint  = each.value
}

locals {
  dim_alb = { LoadBalancer = var.alb_arn_sufixo }
  dim_tg  = { LoadBalancer = var.alb_arn_sufixo, TargetGroup = var.target_group_arn_sufixo }
  dim_rds = { DBInstanceIdentifier = var.banco_identificador }

  alarmes = {
    alb-5xx-balanceador = {
      descricao = "Erros 5xx gerados pelo ALB (ex.: sem alvos saudáveis)"
      namespace = "AWS/ApplicationELB", metrica = "HTTPCode_ELB_5XX_Count", estatistica = "Sum"
      dimensoes = local.dim_alb, comparacao = "GreaterThanThreshold", limiar = var.limiares.alb_5xx_por_5min
      periodo   = 300, avaliacoes = 1
    }
    alb-5xx-aplicacao = {
      descricao = "Erros 5xx retornados pela aplicação"
      namespace = "AWS/ApplicationELB", metrica = "HTTPCode_Target_5XX_Count", estatistica = "Sum"
      dimensoes = local.dim_tg, comparacao = "GreaterThanThreshold", limiar = var.limiares.alb_5xx_por_5min
      periodo   = 300, avaliacoes = 1
    }
    alb-alvos-nao-saudaveis = {
      descricao = "Instâncias reprovadas no health check"
      namespace = "AWS/ApplicationELB", metrica = "UnHealthyHostCount", estatistica = "Maximum"
      dimensoes = local.dim_tg, comparacao = "GreaterThanOrEqualToThreshold", limiar = 1
      periodo   = 60, avaliacoes = 3
    }
    rds-cpu = {
      descricao = "CPU alta no banco"
      namespace = "AWS/RDS", metrica = "CPUUtilization", estatistica = "Average"
      dimensoes = local.dim_rds, comparacao = "GreaterThanThreshold", limiar = var.limiares.rds_cpu_percentual
      periodo   = 300, avaliacoes = 3
    }
    rds-armazenamento-livre = {
      descricao = "Pouco armazenamento livre no banco"
      namespace = "AWS/RDS", metrica = "FreeStorageSpace", estatistica = "Minimum"
      dimensoes = local.dim_rds, comparacao = "LessThanThreshold", limiar = var.limiares.rds_armazenamento_livre_gb * 1024 * 1024 * 1024
      periodo   = 300, avaliacoes = 1
    }
    rds-memoria-livre = {
      descricao = "Pouca memória livre no banco"
      namespace = "AWS/RDS", metrica = "FreeableMemory", estatistica = "Average"
      dimensoes = local.dim_rds, comparacao = "LessThanThreshold", limiar = var.limiares.rds_memoria_livre_mb * 1024 * 1024
      periodo   = 300, avaliacoes = 3
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "this" {
  for_each = local.alarmes

  alarm_name          = "${var.nome_base}-${each.key}"
  alarm_description   = each.value.descricao
  namespace           = each.value.namespace
  metric_name         = each.value.metrica
  statistic           = each.value.estatistica
  dimensions          = each.value.dimensoes
  comparison_operator = each.value.comparacao
  threshold           = each.value.limiar
  period              = each.value.periodo
  evaluation_periods  = each.value.avaliacoes
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alarmes.arn]
  ok_actions          = [aws_sns_topic.alarmes.arn]
}

# Aplicação fora do ar: nenhuma instância saudável enquanto o ASG deveria ter alguma.
# Com o ASG em 0 (ex.: dev desligado à noite) o alarme não dispara.
resource "aws_cloudwatch_metric_alarm" "sem_alvos_saudaveis" {
  alarm_name          = "${var.nome_base}-alb-sem-alvos-saudaveis"
  alarm_description   = "Nenhuma instância saudável no target group com o Auto Scaling Group ligado: aplicação fora do ar"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 1
  evaluation_periods  = var.limiares.sem_alvos_minutos
  datapoints_to_alarm = var.limiares.sem_alvos_minutos
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alarmes.arn]
  ok_actions          = [aws_sns_topic.alarmes.arn]

  metric_query {
    id          = "fora_do_ar"
    expression  = "IF(desejada > 0 AND FILL(saudaveis, 0) < 1, 1, 0)"
    label       = "Fora do ar"
    return_data = true
  }

  metric_query {
    id = "saudaveis"
    metric {
      namespace   = "AWS/ApplicationELB"
      metric_name = "HealthyHostCount"
      dimensions  = local.dim_tg
      stat        = "Minimum"
      period      = 60
    }
  }

  metric_query {
    id = "desejada"
    metric {
      namespace   = "AWS/AutoScaling"
      metric_name = "GroupDesiredCapacity"
      dimensions  = { AutoScalingGroupName = var.asg_nome }
      stat        = "Maximum"
      period      = 60
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "alb_latencia" {
  alarm_name          = "${var.nome_base}-alb-latencia-p95"
  alarm_description   = "Tempo de resposta p95 da aplicação acima do limiar"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "TargetResponseTime"
  extended_statistic  = "p95"
  dimensions          = local.dim_tg
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.limiares.alb_latencia_p95_segundos
  period              = 300
  evaluation_periods  = 2
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alarmes.arn]
  ok_actions          = [aws_sns_topic.alarmes.arn]
}
