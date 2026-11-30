# bootstrap: estado remoto do Terraform

## Responsabilidade

Cria o bucket S3 que guarda o estado Terraform de todos os ambientes da conta. É executado **uma vez por conta AWS**.

**Não cria:** recursos da aplicação, roles de execução do Terraform (PEND-013) nem tabela DynamoDB (o lock é nativo; ver ADR-0004).

## Rastreabilidade

- [ADR-0003](../../docs/adr/0003-terraform-como-iac.md): Terraform
- [ADR-0004](../../docs/adr/0004-estado-remoto-terraform.md): estado remoto (**Proposta**)
- [ADR-0007](../../docs/adr/0007-codigo-white-label-e-implantacoes.md): white label; [ADR-0010](../../docs/adr/0010-arquivo-unico-por-ambiente.md): arquivo único do ambiente
- PEND-001 (contas), PEND-003 (prefixo), PEND-009 (tags)

## Garantias

- Bucket nunca público (Block Public Access + ownership `BucketOwnerEnforced`).
- Acesso só via TLS (política nega `aws:SecureTransport = false`).
- Versionamento ativo; versões antigas expiram após `dias_retencao_versoes_antigas` (mínimo 30).
- Criptografia SSE-S3 em repouso.
- `prevent_destroy`: o Terraform recusa destruir o bucket.

## Como executar
```bash
A=implantacoes/<cliente>/<ambiente>.tfvars
scripts/tf.sh $A bootstrap init
scripts/tf.sh $A bootstrap plan -out=bootstrap.tfplan   # inclui a verificação de tags
scripts/tf.sh $A bootstrap apply bootstrap.tfplan
```

## Estado
O estado do bootstrap é **local e isolado por conta**: `.estado-local/<conta>/bootstrap.tfstate` (fora do Git, [ADR-0010](../../docs/adr/0010-arquivo-unico-por-ambiente.md)).
Ele contém apenas o bucket. Se se perder, recupere com:
```bash
scripts/tf.sh $A bootstrap import aws_s3_bucket.estado <prefixo>-tfstate-<conta>-<regiao>
```
Repita para os demais recursos `aws_s3_bucket_*`, usando o nome do bucket como ID.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
