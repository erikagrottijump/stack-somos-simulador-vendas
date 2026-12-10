data "aws_partition" "atual" {}
data "aws_region" "atual" {}
data "aws_caller_identity" "atual" {}

locals {
  particao = data.aws_partition.atual.partition
  regiao   = data.aws_region.atual.region
  conta    = data.aws_caller_identity.atual.account_id

  # O GitHub emite o token com sub = repo:<organizacao>/<repositorio>:environment:<environment>.
  # Só jobs que declaram esse environment assumem a role; regras de aprovação e de branch
  # ficam na configuração do environment no GitHub (ADR-0013).
  github_sub = "repo:${var.github.repositorio}:environment:${var.github.environment}"
}

# ---------------------------------------------------------------- CodeDeploy

data "aws_iam_policy_document" "confianca_codedeploy" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["codedeploy.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.conta]
    }
  }
}

resource "aws_iam_role" "codedeploy" {
  name               = "${var.nome_base}-codedeploy"
  assume_role_policy = data.aws_iam_policy_document.confianca_codedeploy.json
}

resource "aws_iam_role_policy_attachment" "codedeploy" {
  role       = aws_iam_role.codedeploy.name
  policy_arn = "arn:${local.particao}:iam::aws:policy/service-role/AWSCodeDeployRole"
}

resource "aws_codedeploy_app" "this" {
  name             = "${var.nome_base}-aplicacao"
  compute_platform = "Server"
}

resource "aws_codedeploy_deployment_group" "this" {
  app_name               = aws_codedeploy_app.this.name
  deployment_group_name  = "${var.nome_base}-aplicacao"
  service_role_arn       = aws_iam_role.codedeploy.arn
  deployment_config_name = var.implantacao.configuracao
  autoscaling_groups     = [var.implantacao.asg_nome]

  # Novas instâncias do ASG recebem automaticamente a última revisão implantada.
  outdated_instances_strategy = "UPDATE"

  deployment_style {
    deployment_type   = "IN_PLACE"
    deployment_option = "WITH_TRAFFIC_CONTROL"
  }

  load_balancer_info {
    target_group_info {
      name = var.implantacao.target_group_nome
    }
  }

  auto_rollback_configuration {
    enabled = true
    events  = ["DEPLOYMENT_FAILURE"]
  }
}

# ---------------------------------------------------------------- GitHub Actions (ADR-0013)

data "aws_iam_policy_document" "confianca_github" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.github.provedor_oidc_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [local.github_sub]
    }
  }
}

resource "aws_iam_role" "github" {
  name                 = "${var.nome_base}-github-actions"
  description          = "Entrega da aplicacao pelo GitHub Actions: ${local.github_sub}"
  assume_role_policy   = data.aws_iam_policy_document.confianca_github.json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "github" {
  statement {
    sid       = "EcrToken"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  # Push da imagem e nova tag "implantado-*" na imagem em uso (protegida da expiração no ECR).
  statement {
    sid = "EcrImagem"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImages",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = [var.ecr.arn]
  }

  statement {
    sid       = "Revisoes"
    actions   = ["s3:PutObject"]
    resources = ["${var.bucket_artefatos.arn}/${var.prefixo_revisoes}/*"]
  }

  statement {
    sid = "Deploy"
    actions = [
      "codedeploy:CreateDeployment",
      "codedeploy:GetApplication",
      "codedeploy:GetApplicationRevision",
      "codedeploy:GetDeployment",
      "codedeploy:GetDeploymentConfig",
      "codedeploy:RegisterApplicationRevision",
    ]
    resources = [
      aws_codedeploy_app.this.arn,
      "arn:${local.particao}:codedeploy:${local.regiao}:${local.conta}:deploymentgroup:${aws_codedeploy_app.this.name}/${aws_codedeploy_deployment_group.this.deployment_group_name}",
      "arn:${local.particao}:codedeploy:${local.regiao}:${local.conta}:deploymentconfig:*",
    ]
  }
}

resource "aws_iam_role_policy" "github" {
  name   = "entrega-aplicacao"
  role   = aws_iam_role.github.id
  policy = data.aws_iam_policy_document.github.json
}
