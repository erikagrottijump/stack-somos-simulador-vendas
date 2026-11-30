data "aws_partition" "atual" {}
data "aws_region" "atual" {}
data "aws_caller_identity" "atual" {}

locals {
  particao = data.aws_partition.atual.partition
  regiao   = data.aws_region.atual.region
  conta    = data.aws_caller_identity.atual.account_id

  conexao_arn = coalesce(var.repositorio.conexao_arn, try(aws_codeconnections_connection.this[0].arn, null))

  imagem_build = var.arquitetura == "arm64" ? "aws/codebuild/amazonlinux-aarch64-standard:3.0" : "aws/codebuild/amazonlinux-x86_64-standard:5.0"
  tipo_build   = var.arquitetura == "arm64" ? "ARM_CONTAINER" : "LINUX_CONTAINER"
}

# ---------------------------------------------------------------- Conexão com o repositório

# Criada como PENDING: precisa de aprovação manual no console (handshake com o provedor Git). Ver runbook.
resource "aws_codeconnections_connection" "this" {
  count = var.repositorio.conexao_arn == null ? 1 : 0

  name          = "${var.nome_base}-repo"
  provider_type = var.repositorio.provedor
}

# ---------------------------------------------------------------- CodeBuild

resource "aws_cloudwatch_log_group" "build" {
  name              = "/aws/codebuild/${var.nome_base}-build"
  retention_in_days = var.retencao_logs_dias
}

data "aws_iam_policy_document" "confianca_codebuild" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["codebuild.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.conta]
    }
  }
}

resource "aws_iam_role" "codebuild" {
  name               = "${var.nome_base}-codebuild"
  assume_role_policy = data.aws_iam_policy_document.confianca_codebuild.json
}

data "aws_iam_policy_document" "codebuild" {
  statement {
    sid       = "Logs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.build.arn}:*"]
  }

  statement {
    sid       = "Artefatos"
    actions   = ["s3:GetObject", "s3:GetObjectVersion", "s3:PutObject"]
    resources = ["${var.bucket_artefatos.arn}/*"]
  }

  statement {
    sid       = "EcrToken"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "EcrPush"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
    ]
    resources = [var.ecr.arn]
  }
}

resource "aws_iam_role_policy" "codebuild" {
  name   = "build-aplicacao"
  role   = aws_iam_role.codebuild.id
  policy = data.aws_iam_policy_document.codebuild.json
}

resource "aws_codebuild_project" "this" {
  name          = "${var.nome_base}-build"
  description   = "Build da imagem da aplicacao e pacote de deploy"
  service_role  = aws_iam_role.codebuild.arn
  build_timeout = 30

  artifacts {
    type = "CODEPIPELINE"
  }

  source {
    type      = "CODEPIPELINE"
    buildspec = var.repositorio.buildspec
  }

  environment {
    compute_type    = var.tipo_computacao_build
    image           = local.imagem_build
    type            = local.tipo_build
    privileged_mode = true # necessário para docker build

    environment_variable {
      name  = "REPOSITORIO_ECR"
      value = var.ecr.url
    }
  }

  logs_config {
    cloudwatch_logs {
      group_name = aws_cloudwatch_log_group.build.name
    }
  }
}

# ---------------------------------------------------------------- CodeDeploy

data "aws_iam_policy_document" "confianca_codedeploy" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["codedeploy.amazonaws.com"]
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

# ---------------------------------------------------------------- CodePipeline

data "aws_iam_policy_document" "confianca_codepipeline" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["codepipeline.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.conta]
    }
  }
}

resource "aws_iam_role" "codepipeline" {
  name               = "${var.nome_base}-codepipeline"
  assume_role_policy = data.aws_iam_policy_document.confianca_codepipeline.json
}

data "aws_iam_policy_document" "codepipeline" {
  statement {
    sid       = "Artefatos"
    actions   = ["s3:GetObject", "s3:GetObjectVersion", "s3:PutObject", "s3:GetBucketVersioning"]
    resources = [var.bucket_artefatos.arn, "${var.bucket_artefatos.arn}/*"]
  }

  statement {
    sid       = "Conexao"
    actions   = ["codeconnections:UseConnection", "codestar-connections:UseConnection"]
    resources = [local.conexao_arn]
  }

  statement {
    sid       = "Build"
    actions   = ["codebuild:BatchGetBuilds", "codebuild:StartBuild"]
    resources = [aws_codebuild_project.this.arn]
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
      "arn:${local.particao}:codedeploy:${local.regiao}:${local.conta}:deploymentgroup:${aws_codedeploy_app.this.name}/*",
      "arn:${local.particao}:codedeploy:${local.regiao}:${local.conta}:deploymentconfig:*",
    ]
  }
}

resource "aws_iam_role_policy" "codepipeline" {
  name   = "pipeline-aplicacao"
  role   = aws_iam_role.codepipeline.id
  policy = data.aws_iam_policy_document.codepipeline.json
}

resource "aws_codepipeline" "this" {
  name          = "${var.nome_base}-pipeline"
  role_arn      = aws_iam_role.codepipeline.arn
  pipeline_type = "V2"

  artifact_store {
    location = var.bucket_artefatos.nome
    type     = "S3"
  }

  stage {
    name = "Origem"

    action {
      name             = "Codigo"
      category         = "Source"
      owner            = "AWS"
      provider         = "CodeStarSourceConnection"
      version          = "1"
      output_artifacts = ["codigo"]

      configuration = {
        ConnectionArn        = local.conexao_arn
        FullRepositoryId     = var.repositorio.id
        BranchName           = var.repositorio.branch
        OutputArtifactFormat = "CODE_ZIP"
        DetectChanges        = "true"
      }
    }
  }

  stage {
    name = "Build"

    action {
      name             = "Imagem"
      category         = "Build"
      owner            = "AWS"
      provider         = "CodeBuild"
      version          = "1"
      input_artifacts  = ["codigo"]
      output_artifacts = ["pacote"]

      configuration = {
        ProjectName = aws_codebuild_project.this.name
      }
    }
  }

  dynamic "stage" {
    for_each = var.aprovacao_manual ? [1] : []

    content {
      name = "Aprovacao"

      action {
        name     = "AprovacaoManual"
        category = "Approval"
        owner    = "AWS"
        provider = "Manual"
        version  = "1"
      }
    }
  }

  stage {
    name = "Deploy"

    action {
      name            = "Instancias"
      category        = "Deploy"
      owner           = "AWS"
      provider        = "CodeDeploy"
      version         = "1"
      input_artifacts = ["pacote"]

      configuration = {
        ApplicationName     = aws_codedeploy_app.this.name
        DeploymentGroupName = aws_codedeploy_deployment_group.this.deployment_group_name
      }
    }
  }
}
