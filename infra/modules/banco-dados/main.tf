data "aws_default_tags" "atual" {}
data "aws_region" "atual" {}

locals {
  identificador   = "${var.nome_base}-banco"
  familia         = "postgres${split(".", var.versao_motor)[0]}"
  logs_exportados = ["postgresql", "upgrade"]

  parametros = merge(
    {
      "rds.force_ssl"              = "1"    # conexões somente com TLS
      "log_min_duration_statement" = "2000" # registra consultas acima de 2s
      "log_connections"            = "1"
      "log_disconnections"         = "1"
    },
    var.parametros,
  )
}

resource "aws_security_group" "banco" {
  name        = "${var.nome_base}-banco"
  description = "Banco de dados PostgreSQL"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.nome_base}-banco" }
}

resource "aws_vpc_security_group_ingress_rule" "banco" {
  for_each = var.sg_origem

  security_group_id            = aws_security_group.banco.id
  description                  = "PostgreSQL a partir de ${each.key}"
  referenced_security_group_id = each.value
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}

resource "aws_db_subnet_group" "this" {
  name       = "${var.nome_base}-banco"
  subnet_ids = var.subnets_ids
}

resource "aws_db_parameter_group" "this" {
  name   = "${var.nome_base}-${local.familia}"
  family = local.familia

  dynamic "parameter" {
    for_each = local.parametros

    content {
      name  = parameter.key
      value = parameter.value
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

# O RDS criaria estes log groups sozinho, sem tags e sem retenção. Criados antes para garantir ambos (ADR-0009).
resource "aws_cloudwatch_log_group" "rds" {
  for_each = toset(local.logs_exportados)

  name              = "/aws/rds/instance/${local.identificador}/${each.key}"
  retention_in_days = var.retencao_logs_dias
}

resource "aws_db_instance" "this" {
  identifier     = local.identificador
  engine         = "postgres"
  engine_version = var.versao_motor
  instance_class = var.classe_instancia

  db_name                     = var.nome_banco
  username                    = var.usuario_mestre
  manage_master_user_password = true # senha gerada e rotacionada pelo RDS no Secrets Manager

  allocated_storage     = var.armazenamento_gb
  max_allocated_storage = var.armazenamento_maximo_gb
  storage_type          = "gp3"
  storage_encrypted     = true
  kms_key_id            = var.kms_chave_arn

  multi_az               = var.multi_az
  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.banco.id]
  publicly_accessible    = false
  parameter_group_name   = aws_db_parameter_group.this.name
  ca_cert_identifier     = "rds-ca-rsa2048-g1"

  backup_retention_period   = var.backup.retencao_dias
  backup_window             = var.backup.janela_backup
  maintenance_window        = var.backup.janela_manutencao
  copy_tags_to_snapshot     = true
  delete_automated_backups  = false
  deletion_protection       = var.protecao_exclusao
  skip_final_snapshot       = false
  final_snapshot_identifier = "${local.identificador}-final"

  auto_minor_version_upgrade  = true
  allow_major_version_upgrade = false
  apply_immediately           = false

  enabled_cloudwatch_logs_exports       = local.logs_exportados
  performance_insights_enabled          = var.insights_desempenho
  performance_insights_retention_period = var.insights_desempenho ? 7 : null

  depends_on = [aws_cloudwatch_log_group.rds]
}

# O segredo da senha mestre é criado pelo próprio RDS, fora do Terraform, e não herda as tags do provider.
# Aplica as tags obrigatórias via API (idempotente). Requer AWS CLI e bash no ambiente que executa o Terraform.
resource "terraform_data" "tags_segredo_mestre" {
  triggers_replace = {
    segredo = aws_db_instance.this.master_user_secret[0].secret_arn
    tags    = jsonencode(local.tags_segredo)
  }

  provisioner "local-exec" {
    interpreter = ["bash", "-c"]
    command     = "aws secretsmanager tag-resource --region \"$REGIAO\" --secret-id \"$SEGREDO\" --tags \"$TAGS\""

    environment = {
      REGIAO  = data.aws_region.atual.region
      SEGREDO = aws_db_instance.this.master_user_secret[0].secret_arn
      TAGS    = jsonencode([for k, v in local.tags_segredo : { Key = k, Value = v }])
    }
  }
}

locals {
  tags_segredo = merge(data.aws_default_tags.atual.tags, { Name = "${local.identificador}-senha-mestre" })
}
