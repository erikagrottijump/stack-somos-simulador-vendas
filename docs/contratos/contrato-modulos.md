# Contrato dos módulos Terraform

Cada módulo em `infra/modules/` é uma unidade com **contrato explícito**. Quem consome um módulo depende somente do que está no contrato.

## O que compõe o contrato

Todo `infra/modules/<nome>/README.md` contém:

1. **Responsabilidade:** o que o módulo cria e o que ele **não** cria.
2. **Rastreabilidade:** bloco do diagrama, ADRs e pendências relacionadas.
3. **Garantias:** propriedades sempre verdadeiras (ex.: "bucket nunca é público").
4. **Atenção** (quando houver): comportamentos que exigem cuidado operacional.
5. **Entradas e saídas:** tabela gerada pelo `terraform-docs` entre `<!-- BEGIN_TF_DOCS -->` e `<!-- END_TF_DOCS -->`.

## Regras

- Toda `variable` tem `description` e `type`; use `validation` quando houver domínio restrito.
- Todo `output` tem `description`.
- **Quebra de contrato:** remover ou renomear um output, mudar o tipo de uma variável ou adicionar variável obrigatória. Exige registro com `[CONTRATO]` no CHANGELOG e aviso no PR.
- Módulos não leem estado de outros módulos (`terraform_remote_state`). A ligação entre eles é feita nas stacks.
- Módulos não contêm dados de cliente (white label, [ADR-0007](../adr/0007-codigo-white-label-e-implantacoes.md)).
- Tags padrão vêm do `default_tags` do provider ([convenções](../padroes/convencoes.md#tags)).

## Ligações na stack `aplicacao`

```
rede ─────────► alb ◄──── certificado
 │  │            │  ▲
 │  │            │  └── bucket_logs (s3-bucket)
 │  │            ▼
 │  └──────► computacao ◄── ecr, segredos, observabilidade (log group),
 │               │          bucket_documentos, bucket_artefatos
 │               ▼
 └──────► banco-dados (aceita apenas o SG da computacao)

cicd ◄── ecr, bucket_artefatos, computacao (ASG), alb (target group)
observabilidade ◄── alb (métricas), banco-dados (métricas)
waf ◄── alb (web ACL associada ao ALB)
```
