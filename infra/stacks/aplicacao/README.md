# Stack `aplicacao`

## Responsabilidade
Compõe **um ambiente** completo da arquitetura v4.0 ([ADR-0013](../../../docs/adr/0013-arquitetura-de-referencia-v4.md)):

```
rede ─┬─ alb (+ certificado, registro DNS, waf) ── computacao (EC2/ASG) ── banco-dados (RDS)
      │                                         │
      └─ buckets: documentos, artefatos, logs   ├─ ecr, segredos, observabilidade
                                                └─ cicd (role do GitHub Actions → CodeDeploy)
```

## Execução
```bash
scripts/tf.sh implantacoes/<cliente>/<ambiente>.tfvars aplicacao init
scripts/tf.sh implantacoes/<cliente>/<ambiente>.tfvars aplicacao plan -out=aplicacao.tfplan
scripts/tf.sh implantacoes/<cliente>/<ambiente>.tfvars aplicacao apply aplicacao.tfplan
```
Variáveis: arquivo único do ambiente, seções 1, 2 e 4 ([ADR-0010](../../../docs/adr/0010-arquivo-unico-por-ambiente.md)). Estado: `ambientes/<ambiente>/aplicacao.tfstate`.

## Garantias da composição
- `allowed_account_ids`: a configuração de um cliente não pode ser aplicada em outra conta.
- Tags obrigatórias em todos os recursos, verificadas no plan (ADR-0009).
- Acesso sem autenticação no ALB só com `acesso.permitir_sem_autenticacao = true` explícito.
- Domínio: exatamente uma forma de certificado (zona Route 53 **ou** certificado existente).

## Validação
`plan` de teste em 2026-11-30, com valores fictícios na conta 314448366971 e estado local descartado: **98 recursos a criar**, verificação de tags APROVADA.
