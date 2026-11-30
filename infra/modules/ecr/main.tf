variable "nome" {
  description = "Nome do repositório ECR."
  type        = string
}

variable "manter_ultimas_imagens" {
  description = "Quantidade de imagens com tag mantidas (as mais antigas expiram)."
  type        = number
  default     = 30
}

variable "dias_expirar_sem_tag" {
  description = "Dias até expirar imagens sem tag."
  type        = number
  default     = 7
}

variable "kms_chave_arn" {
  description = "Chave KMS do cliente. Nulo = AES256."
  type        = string
  default     = null
}

resource "aws_ecr_repository" "this" {
  name                 = var.nome
  image_tag_mutability = "IMMUTABLE" # uma tag nunca aponta para outra imagem: rastreabilidade do deploy
  force_delete         = false

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = var.kms_chave_arn == null ? "AES256" : "KMS"
    kms_key         = var.kms_chave_arn
  }
}

resource "aws_ecr_lifecycle_policy" "this" {
  repository = aws_ecr_repository.this.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Expirar imagens sem tag"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = var.dias_expirar_sem_tag
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 2
        description  = "Manter as ultimas imagens"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = var.manter_ultimas_imagens
        }
        action = { type = "expire" }
      },
    ]
  })
}

output "url" {
  description = "URL do repositório (<conta>.dkr.ecr.<regiao>.amazonaws.com/<nome>)."
  value       = aws_ecr_repository.this.repository_url
}

output "arn" {
  description = "ARN do repositório."
  value       = aws_ecr_repository.this.arn
}

output "nome" {
  description = "Nome do repositório."
  value       = aws_ecr_repository.this.name
}
