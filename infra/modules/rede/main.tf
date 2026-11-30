data "aws_availability_zones" "disponiveis" {
  state = "available"

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

data "aws_region" "atual" {}

locals {
  azs = slice(data.aws_availability_zones.disponiveis.names, 0, var.quantidade_azs)

  # A VPC é dividida em 16 blocos iguais: 0-3 públicas, 4-7 aplicação, 8-11 dados, 12-15 reserva.
  subnets_publicas  = { for i, az in local.azs : az => cidrsubnet(var.cidr_vpc, 4, i) }
  subnets_aplicacao = { for i, az in local.azs : az => cidrsubnet(var.cidr_vpc, 4, i + 4) }
  subnets_dados     = { for i, az in local.azs : az => cidrsubnet(var.cidr_vpc, 4, i + 8) }

  azs_com_nat = (
    var.nat_gateway_modo == "por_az" ? local.azs :
    var.nat_gateway_modo == "unico" ? [local.azs[0]] : []
  )
}

# ---------------------------------------------------------------- VPC

resource "aws_vpc" "this" {
  cidr_block           = var.cidr_vpc
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "${var.nome_base}-vpc" }
}

# Remove todas as regras do security group padrão (nenhum recurso deve usá-lo).
resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.nome_base}-sg-padrao-nao-usar" }
}

# A VPC nasce com route table principal e NACL padrão criadas pela AWS (sem tags).
# Adotá-las no Terraform garante as tags obrigatórias (ADR-0009).
resource "aws_default_route_table" "this" {
  default_route_table_id = aws_vpc.this.default_route_table_id

  tags = { Name = "${var.nome_base}-rt-principal-nao-usar" }
}

# Mantém as regras padrão da AWS (tudo liberado; o controle é feito por security groups).
resource "aws_default_network_acl" "this" {
  default_network_acl_id = aws_vpc.this.default_network_acl_id

  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = { Name = "${var.nome_base}-nacl-padrao" }

  lifecycle {
    # As subnets são associadas automaticamente à NACL padrão.
    ignore_changes = [subnet_ids]
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.nome_base}-igw" }
}

# ---------------------------------------------------------------- Subnets

resource "aws_subnet" "publica" {
  for_each = local.subnets_publicas

  vpc_id                  = aws_vpc.this.id
  availability_zone       = each.key
  cidr_block              = each.value
  map_public_ip_on_launch = false

  tags = { Name = "${var.nome_base}-subnet-publica-${each.key}", Camada = "publica" }
}

resource "aws_subnet" "aplicacao" {
  for_each = local.subnets_aplicacao

  vpc_id            = aws_vpc.this.id
  availability_zone = each.key
  cidr_block        = each.value

  tags = { Name = "${var.nome_base}-subnet-aplicacao-${each.key}", Camada = "aplicacao" }
}

resource "aws_subnet" "dados" {
  for_each = local.subnets_dados

  vpc_id            = aws_vpc.this.id
  availability_zone = each.key
  cidr_block        = each.value

  tags = { Name = "${var.nome_base}-subnet-dados-${each.key}", Camada = "dados" }
}

# ---------------------------------------------------------------- NAT

resource "aws_eip" "nat" {
  for_each = toset(local.azs_com_nat)

  domain = "vpc"

  tags = { Name = "${var.nome_base}-eip-nat-${each.key}" }

  depends_on = [aws_internet_gateway.this]
}

resource "aws_nat_gateway" "this" {
  for_each = toset(local.azs_com_nat)

  allocation_id = aws_eip.nat[each.key].id
  subnet_id     = aws_subnet.publica[each.key].id

  tags = { Name = "${var.nome_base}-nat-${each.key}" }
}

# ---------------------------------------------------------------- Rotas

resource "aws_route_table" "publica" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  tags = { Name = "${var.nome_base}-rt-publica" }
}

resource "aws_route_table_association" "publica" {
  for_each = aws_subnet.publica

  subnet_id      = each.value.id
  route_table_id = aws_route_table.publica.id
}

resource "aws_route_table" "aplicacao" {
  for_each = aws_subnet.aplicacao

  vpc_id = aws_vpc.this.id

  dynamic "route" {
    for_each = var.nat_gateway_modo == "nenhum" ? [] : [1]

    content {
      cidr_block     = "0.0.0.0/0"
      nat_gateway_id = aws_nat_gateway.this[var.nat_gateway_modo == "por_az" ? each.key : local.azs[0]].id
    }
  }

  tags = { Name = "${var.nome_base}-rt-aplicacao-${each.key}" }
}

resource "aws_route_table_association" "aplicacao" {
  for_each = aws_subnet.aplicacao

  subnet_id      = each.value.id
  route_table_id = aws_route_table.aplicacao[each.key].id
}

# Camada de dados sem rota para a internet.
resource "aws_route_table" "dados" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "${var.nome_base}-rt-dados" }
}

resource "aws_route_table_association" "dados" {
  for_each = aws_subnet.dados

  subnet_id      = each.value.id
  route_table_id = aws_route_table.dados.id
}

# Endpoint gateway S3: gratuito, e o tráfego S3 não passa pelo NAT.
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.atual.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = concat([for rt in aws_route_table.aplicacao : rt.id], [aws_route_table.dados.id])

  tags = { Name = "${var.nome_base}-vpce-s3" }
}

# ---------------------------------------------------------------- Flow logs

resource "aws_cloudwatch_log_group" "flow_logs" {
  count = var.flow_logs == null ? 0 : 1

  name              = "/${var.nome_base}/vpc/flow-logs"
  retention_in_days = var.flow_logs.retencao_dias
}

data "aws_iam_policy_document" "flow_logs_confianca" {
  count = var.flow_logs == null ? 0 : 1

  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [aws_vpc.this.owner_id]
    }
  }
}

resource "aws_iam_role" "flow_logs" {
  count = var.flow_logs == null ? 0 : 1

  name               = "${var.nome_base}-vpc-flow-logs"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_confianca[0].json
}

data "aws_iam_policy_document" "flow_logs" {
  count = var.flow_logs == null ? 0 : 1

  statement {
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams",
    ]
    resources = ["${aws_cloudwatch_log_group.flow_logs[0].arn}:*"]
  }
}

resource "aws_iam_role_policy" "flow_logs" {
  count = var.flow_logs == null ? 0 : 1

  name   = "entrega-flow-logs"
  role   = aws_iam_role.flow_logs[0].id
  policy = data.aws_iam_policy_document.flow_logs[0].json
}

resource "aws_flow_log" "this" {
  count = var.flow_logs == null ? 0 : 1

  vpc_id                   = aws_vpc.this.id
  traffic_type             = var.flow_logs.tipo_trafego
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.flow_logs[0].arn
  iam_role_arn             = aws_iam_role.flow_logs[0].arn
  max_aggregation_interval = 600

  tags = { Name = "${var.nome_base}-flow-logs" }
}
