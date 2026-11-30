output "nome" {
  description = "Nome do bucket."
  value       = aws_s3_bucket.this.bucket
}

output "arn" {
  description = "ARN do bucket."
  value       = aws_s3_bucket.this.arn
}

output "id" {
  description = "ID do bucket (igual ao nome)."
  value       = aws_s3_bucket.this.id
}
