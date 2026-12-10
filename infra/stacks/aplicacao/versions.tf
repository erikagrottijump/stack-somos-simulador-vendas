terraform {
  required_version = ">= 1.11.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }

  # Configuração parcial: bucket, região e chave são derivados do arquivo do ambiente
  # por scripts/tf.sh (ADR-0010) (ambientes/<ambiente>/aplicacao.tfstate).
  backend "s3" {}
}

provider "aws" {
  region              = var.regiao
  allowed_account_ids = [var.conta_aws_id] # trava contra aplicar na conta errada

  default_tags {
    tags = merge(var.tags, {
      Ambiente      = var.ambiente
      GerenciadoPor = "terraform"
      Stack         = "aplicacao"
    })
  }
}
