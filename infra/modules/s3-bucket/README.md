# Módulo `s3-bucket`

## Responsabilidade
Bucket S3 com o padrão de segurança do produto. É usado por todos os outros buckets: documentos, logs, artefatos de CI/CD e CloudTrail.
**Não cria:** chaves KMS, replicação nem notificações.

## Rastreabilidade
Diagrama: "Persistência e documentos" (S3). [ADR-0008](../../../docs/adr/0008-baseline-de-governanca-da-conta.md).

## Garantias
- Nunca público: Block Public Access completo e `BucketOwnerEnforced` (ACLs desabilitadas).
- Aceita acesso apenas via TLS.
- Sempre criptografado: SSE-S3 por padrão ou SSE-KMS se `kms_chave_arn` for informado.
- Uploads multipart incompletos são abortados após 7 dias.
- `force_destroy = false` por padrão.

## Dependências
Nenhuma. Quem chama informa políticas extras em `politicas_adicionais`, montando o ARN como `arn:<partição>:s3:::<nome>`.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
