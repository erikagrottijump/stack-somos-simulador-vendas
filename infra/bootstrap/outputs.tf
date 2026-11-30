output "bucket_estado_nome" {
  description = "Nome do bucket de estado remoto (derivado por scripts/tf.sh para as stacks conta e aplicacao)."
  value       = aws_s3_bucket.estado.bucket
}

output "bucket_estado_arn" {
  description = "ARN do bucket de estado, usado em políticas IAM de quem executa o Terraform."
  value       = aws_s3_bucket.estado.arn
}
