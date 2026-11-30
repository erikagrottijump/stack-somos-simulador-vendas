terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Configuração parcial: bucket, região e chave são derivados do arquivo do ambiente
  # por scripts/tf.sh (ADR-0010) (conta/baseline.tfstate).
  backend "s3" {}
}

provider "aws" {
  region              = var.regiao
  allowed_account_ids = [var.conta_aws_id] # trava contra aplicar na conta errada

  default_tags {
    tags = merge(var.tags, {
      Ambiente      = "conta"
      GerenciadoPor = "terraform"
      Stack         = "baseline-conta"
    })
  }
}
