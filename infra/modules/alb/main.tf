# ---------------------------------------------------------------- Security group

resource "aws_security_group" "alb" {
  name        = "${var.nome_base}-alb"
  description = "Entrada HTTP/HTTPS do ALB"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.nome_base}-alb" }
}

resource "aws_vpc_security_group_ingress_rule" "alb" {
  for_each = {
    for par in setproduct(var.cidrs_permitidos, [80, 443]) : "${par[0]}-${par[1]}" => {
      cidr  = par[0]
      porta = par[1]
    }
  }

  security_group_id = aws_security_group.alb.id
  description       = each.value.porta == 80 ? "HTTP (redirecionado para HTTPS)" : "HTTPS"
  cidr_ipv4         = each.value.cidr
  from_port         = each.value.porta
  to_port           = each.value.porta
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "alb_para_aplicacao" {
  security_group_id = aws_security_group.alb.id
  description       = "Encaminhamento e health check para a aplicação"
  cidr_ipv4         = var.vpc_cidr
  from_port         = var.porta_aplicacao
  to_port           = var.porta_aplicacao
  ip_protocol       = "tcp"
}

# Necessário para a autenticação OIDC: o ALB chama os endpoints de token e userinfo do IdP.
resource "aws_vpc_security_group_egress_rule" "alb_para_idp" {
  count = var.oidc == null ? 0 : 1

  security_group_id = aws_security_group.alb.id
  description       = "HTTPS para o IdP (OIDC)"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

# ---------------------------------------------------------------- Load balancer

resource "aws_lb" "this" {
  name                       = "${var.nome_base}-alb"
  load_balancer_type         = "application"
  internal                   = false
  subnets                    = var.subnets_publicas_ids
  security_groups            = [aws_security_group.alb.id]
  idle_timeout               = var.tempo_ocioso_segundos
  drop_invalid_header_fields = true
  enable_deletion_protection = var.protecao_exclusao

  dynamic "access_logs" {
    for_each = var.bucket_logs_nome == null ? [] : [var.bucket_logs_nome]

    content {
      bucket  = access_logs.value
      prefix  = "alb"
      enabled = true
    }
  }
}

resource "aws_lb_target_group" "aplicacao" {
  name                 = "${var.nome_base}-app"
  vpc_id               = var.vpc_id
  port                 = var.porta_aplicacao
  protocol             = "HTTP"
  target_type          = "instance"
  deregistration_delay = 30

  health_check {
    path                = var.caminho_health_check
    matcher             = "200-399"
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

# ---------------------------------------------------------------- Listeners

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"

    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

data "aws_secretsmanager_secret_version" "oidc" {
  count     = var.oidc == null ? 0 : 1
  secret_id = var.oidc.client_secret_arn
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.this.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = var.politica_tls
  certificate_arn   = var.certificado_arn

  dynamic "default_action" {
    for_each = var.oidc == null ? [] : [var.oidc]

    content {
      type  = "authenticate-oidc"
      order = 1

      authenticate_oidc {
        issuer                     = default_action.value.emissor
        authorization_endpoint     = default_action.value.endpoint_autorizacao
        token_endpoint             = default_action.value.endpoint_token
        user_info_endpoint         = default_action.value.endpoint_userinfo
        client_id                  = default_action.value.client_id
        client_secret              = data.aws_secretsmanager_secret_version.oidc[0].secret_string
        scope                      = default_action.value.escopo
        session_timeout            = default_action.value.tempo_sessao_segundos
        session_cookie_name        = "${var.nome_base}-sessao"
        on_unauthenticated_request = "authenticate"
      }
    }
  }

  default_action {
    type             = "forward"
    order            = var.oidc == null ? 1 : 2
    target_group_arn = aws_lb_target_group.aplicacao.arn
  }
}

# O health check do ALB não passa pelo listener, então não é afetado pela autenticação.
