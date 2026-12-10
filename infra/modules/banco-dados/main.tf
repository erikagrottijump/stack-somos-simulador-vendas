
locals {
  identificador   = "${var.nome_base}-banco"
  familia         = "postgres${split(".", var.versao_motor)[0]}"
  logs_exportados = ["postgresql", "upgrade"]

  parametros = merge(
    {
      "rds.force_ssl"              = "1"    # conexões somente com TLS
      "log_min_duration_statement" = "2000" # registra consultas acima de 2s
      "log_parameter_max_length"   = "0"    # sem valores de parâmetros nos logs (LGPD)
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

  db_name  = var.nome_banco
  username = var.usuario_mestre
  # Senha fixa, lida do segredo abaixo. Write-only: não fica no plano nem no estado (ADR-0012).
  password_wo         = jsondecode(ephemeral.aws_secretsmanager_secret_version.mestre.secret_string)["password"]
  password_wo_version = var.versao_senha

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

  backup_retention_period  = var.backup.retencao_dias
  backup_window            = var.backup.janela_backup
  maintenance_window       = var.backup.janela_manutencao
  copy_tags_to_snapshot    = true
  delete_automated_backups = false
  deletion_protection      = var.protecao_exclusao
  skip_final_snapshot      = false
  # Nome único por instância: recriar o banco não colide com o snapshot final da anterior.
  final_snapshot_identifier = "${local.identificador}-final-${formatdate("YYYYMMDDhhmmss", timestamp())}"

  auto_minor_version_upgrade  = true
  allow_major_version_upgrade = false
  apply_immediately           = false

  enabled_cloudwatch_logs_exports       = local.logs_exportados
  performance_insights_enabled          = var.insights_desempenho
  performance_insights_retention_period = var.insights_desempenho ? 7 : null

  depends_on = [aws_cloudwatch_log_group.rds]

  lifecycle {
    # O nome do snapshot final é fixado na criação; timestamp() mudaria a cada plan.
    ignore_changes = [final_snapshot_identifier]
  }
}

# ---------------------------------------------------------------- Senha mestre (ADR-0012)
# Fixa: só muda quando versao_senha é incrementada. Nunca fica no plano nem no estado:
# a senha é gerada por recurso efêmero, gravada no segredo com atributo write-only e lida
# de volta do segredo para o RDS. Assim o segredo é a fonte única e os dois nunca divergem,
# mesmo se um apply falhar no meio.

ephemeral "random_password" "mestre" {
  length  = 40
  special = false # só letras e números: dispensa escape em URLs de conexão
}

resource "aws_secretsmanager_secret" "mestre" {
  name                    = coalesce(var.nome_segredo, "${local.identificador}-mestre")
  description             = "Usuario e senha mestre do banco ${local.identificador}. Senha gerada pelo Terraform, fora do estado."
  recovery_window_in_days = 7

  tags = { Name = "${local.identificador}-senha-mestre" }
}

resource "aws_secretsmanager_secret_version" "mestre" {
  secret_id                = aws_secretsmanager_secret.mestre.id
  secret_string_wo         = jsonencode({ username = var.usuario_mestre, password = ephemeral.random_password.mestre.result })
  secret_string_wo_version = var.versao_senha
}

ephemeral "aws_secretsmanager_secret_version" "mestre" {
  secret_id  = aws_secretsmanager_secret.mestre.id
  version_id = aws_secretsmanager_secret_version.mestre.version_id
}
