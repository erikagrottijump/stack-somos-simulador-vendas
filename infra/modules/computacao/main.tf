data "aws_region" "atual" {}
data "aws_partition" "atual" {}
data "aws_default_tags" "atual" {}

data "aws_ssm_parameter" "ami_al2023" {
  count = var.ami_id == null ? 1 : 0
  name  = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-${var.arquitetura}"
}

locals {
  ami_id = var.ami_id != null ? var.ami_id : data.aws_ssm_parameter.ami_al2023[0].insecure_value

  variaveis_ambiente = merge(
    {
      AWS_REGION = data.aws_region.atual.region
      APP_PORTA  = tostring(var.porta_aplicacao)
    },
    var.variaveis_ambiente,
  )

  # O ASG não herda default_tags do provider; as tags são propagadas explicitamente.
  tags_instancia = merge(data.aws_default_tags.atual.tags, { Name = "${var.nome_base}-app" })
}

# ---------------------------------------------------------------- Security group

resource "aws_security_group" "aplicacao" {
  name        = "${var.nome_base}-aplicacao"
  description = "Instancias da aplicacao"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.nome_base}-aplicacao" }
}

resource "aws_vpc_security_group_ingress_rule" "do_alb" {
  security_group_id            = aws_security_group.aplicacao.id
  description                  = "Trafego do ALB"
  referenced_security_group_id = var.sg_alb_id
  from_port                    = var.porta_aplicacao
  to_port                      = var.porta_aplicacao
  ip_protocol                  = "tcp"
}

# Saída: ECR, Secrets Manager, SSM, CloudWatch, CodeDeploy e integrações externas (CRM) via NAT; RDS na VPC.
resource "aws_vpc_security_group_egress_rule" "saida" {
  security_group_id = aws_security_group.aplicacao.id
  description       = "Saida geral"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ---------------------------------------------------------------- IAM

data "aws_iam_policy_document" "confianca_ec2" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "aplicacao" {
  name               = "${var.nome_base}-aplicacao-ec2"
  assume_role_policy = data.aws_iam_policy_document.confianca_ec2.json
}

# Acesso administrativo via Session Manager (sem SSH, sem chave, sem porta 22).
resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.aplicacao.name
  policy_arn = "arn:${data.aws_partition.atual.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

data "aws_iam_policy_document" "aplicacao" {
  statement {
    sid       = "EcrToken"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "EcrPull"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
    ]
    resources = [var.permissoes.ecr_repositorio_arn]
  }

  statement {
    sid       = "LogsAplicacao"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents", "logs:DescribeLogStreams"]
    resources = ["${var.permissoes.log_group_arn}:*"]
  }

  statement {
    sid       = "DocumentosListar"
    actions   = ["s3:ListBucket"]
    resources = [var.permissoes.bucket_documentos_arn]
  }

  statement {
    sid       = "DocumentosObjetos"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${var.permissoes.bucket_documentos_arn}/*"]
  }

  # O agente do CodeDeploy baixa a revisão do bucket de artefatos.
  statement {
    sid       = "RevisoesCodeDeploy"
    actions   = ["s3:GetObject", "s3:GetObjectVersion"]
    resources = ["${var.permissoes.bucket_artefatos_arn}/*"]
  }

  dynamic "statement" {
    for_each = length(var.permissoes.segredos_arns) > 0 ? [1] : []

    content {
      sid       = "Segredos"
      actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
      resources = var.permissoes.segredos_arns
    }
  }
}

resource "aws_iam_role_policy" "aplicacao" {
  name   = "acesso-aplicacao"
  role   = aws_iam_role.aplicacao.id
  policy = data.aws_iam_policy_document.aplicacao.json
}

resource "aws_iam_instance_profile" "aplicacao" {
  name = "${var.nome_base}-aplicacao-ec2"
  role = aws_iam_role.aplicacao.name
}

# ---------------------------------------------------------------- Launch template

resource "aws_launch_template" "aplicacao" {
  name                   = "${var.nome_base}-aplicacao"
  image_id               = local.ami_id
  instance_type          = var.tipo_instancia
  update_default_version = true
  vpc_security_group_ids = [aws_security_group.aplicacao.id]

  user_data = base64encode(templatefile("${path.module}/templates/user-data.sh.tftpl", {
    regiao    = data.aws_region.atual.region
    variaveis = local.variaveis_ambiente
    datadog   = var.datadog
  }))

  iam_instance_profile {
    arn = aws_iam_instance_profile.aplicacao.arn
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required" # IMDSv2 obrigatório
    http_put_response_hop_limit = 2          # contêineres acessam o IMDS
    instance_metadata_tags      = "disabled"
  }

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = var.volume_gb
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  monitoring {
    enabled = var.monitoramento_detalhado
  }

  tag_specifications {
    resource_type = "instance"
    tags          = local.tags_instancia
  }

  tag_specifications {
    resource_type = "volume"
    tags          = local.tags_instancia
  }

  tag_specifications {
    resource_type = "network-interface"
    tags          = local.tags_instancia
  }
}

# ---------------------------------------------------------------- Auto Scaling

resource "aws_autoscaling_group" "aplicacao" {
  name                      = "${var.nome_base}-aplicacao"
  vpc_zone_identifier       = var.subnets_ids
  min_size                  = var.capacidade.minima
  max_size                  = var.capacidade.maxima
  desired_capacity          = var.capacidade.desejada
  target_group_arns         = var.target_group_arns
  health_check_type         = var.tipo_verificacao_saude
  health_check_grace_period = 300
  default_instance_warmup   = 300

  enabled_metrics = [
    "GroupDesiredCapacity",
    "GroupInServiceInstances",
    "GroupMaxSize",
    "GroupMinSize",
    "GroupPendingInstances",
    "GroupTerminatingInstances",
    "GroupTotalInstances",
  ]

  launch_template {
    id      = aws_launch_template.aplicacao.id
    version = aws_launch_template.aplicacao.latest_version
  }

  instance_refresh {
    strategy = "Rolling"

    # Sobe a instância nova antes de encerrar a antiga: com 1 instância, evita indisponibilidade.
    # A AWS limita a diferença entre os dois percentuais a 100.
    preferences {
      min_healthy_percentage = 100
      max_healthy_percentage = 200
    }
  }

  dynamic "tag" {
    for_each = local.tags_instancia

    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }

  lifecycle {
    # O escalonamento ajusta a capacidade desejada; os agendamentos ajustam as três.
    # Sem isto, um apply fora do horário religaria um ambiente desligado pela agenda.
    # Consequência: var.capacidade só vale na criação do grupo (ver README, Atenção).
    ignore_changes = [min_size, max_size, desired_capacity]
  }
}

resource "aws_autoscaling_policy" "cpu" {
  name                   = "${var.nome_base}-cpu-alvo"
  autoscaling_group_name = aws_autoscaling_group.aplicacao.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    target_value = var.cpu_alvo

    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
  }
}

resource "aws_autoscaling_schedule" "this" {
  for_each = { for a in var.agendamentos : a.nome => a }

  scheduled_action_name  = each.key
  autoscaling_group_name = aws_autoscaling_group.aplicacao.name
  recurrence             = each.value.recorrencia
  time_zone              = var.fuso_horario
  min_size               = each.value.minima
  max_size               = each.value.maxima
  desired_capacity       = each.value.desejada
}
