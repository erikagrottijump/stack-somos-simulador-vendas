terraform {
  # >= 1.10: lock nativo do backend S3 (use_lockfile). Ver ADR-0004.
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Estado LOCAL, isolado por conta: o caminho é definido por scripts/tf.sh
  # (.estado-local/<conta>/bootstrap.tfstate, fora do Git). O bucket é o pré-requisito de todo o resto.
  backend "local" {}
}

provider "aws" {
  region              = var.regiao
  allowed_account_ids = [var.conta_aws_id] # trava contra aplicar na conta errada

  default_tags {
    tags = merge(var.tags, {
      Ambiente      = "conta"
      GerenciadoPor = "terraform"
      Stack         = "bootstrap"
    })
  }
}
