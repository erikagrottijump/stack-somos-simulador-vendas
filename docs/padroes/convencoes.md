# Convenções

> O **valor** do prefixo de cada cliente é definido no arquivo do ambiente (`implantacoes/<cliente>/<ambiente>.tfvars`, [ADR-0010](../adr/0010-arquivo-unico-por-ambiente.md)). Para a SOMOS, o valor proposto é `simvendas` (PEND-003).

## Nomes de recursos

Padrão: `<prefixo>-<ambiente>-<componente>[-<qualificador>]`

| Parte | Regra | Exemplo |
|---|---|---|
| prefixo | 2 a 16 caracteres, `^[a-z][a-z0-9-]{1,15}$` | `simvendas` |
| ambiente | 2 a 8 caracteres, `^[a-z][a-z0-9]{1,7}$` | `dev`, `hml`, `prd` |
| componente | definido no módulo | `alb`, `aplicacao`, `banco`, `pipeline` |

Os limites existem porque ALB e target group aceitam até 32 caracteres e a conexão CodeConnections também. Com prefixo 16 + ambiente 8, todos os nomes cabem.

Exemplos: `simvendas-dev-alb`, `simvendas-prd-banco`, `simvendas-hml-subnet-aplicacao-us-east-1a`.

Buckets S3 incluem conta e região, para unicidade global: `<prefixo>-<ambiente>-<uso>-<conta>-<regiao>`, ex.: `simvendas-dev-docs-314448366971-us-east-1`.
Segredos: `<prefixo>/<ambiente>/<nome>`. Log groups: `/<prefixo>-<ambiente>/<uso>`.

## Tags

Política completa: [ADR-0009](../adr/0009-politica-de-tags-obrigatorias.md). **Todo recurso que aceita tags recebe todas as obrigatórias.** A verificação reprova o `plan` se faltar alguma.

| Tag | Origem | Obrigatória |
|---|---|---|
| `Projeto` | arquivo do ambiente | Sim |
| `Cliente` | arquivo do ambiente | Sim |
| `Responsavel` (owner) | arquivo do ambiente | Sim |
| `CentroDeCusto` | arquivo do ambiente | Opcional ([ADR-0011](../adr/0011-revisao-das-tags-obrigatorias.md)) |
| `Ambiente` | stack (`dev`/`hml`/`prd`, ou `conta`) | Automática |
| `GerenciadoPor` | stack (`terraform`) | Automática |
| `Stack` | stack (`bootstrap`, `baseline-conta`, `aplicacao`) | Automática |
| `Repositorio` | arquivo do ambiente | Recomendada |
| `Name` | módulo | Onde aplicável |

As chaves exigidas são configuráveis por cliente em `tags_obrigatorias` (ex.: `Project`, `CostCenter`, `Owner`), mas o produto sempre exige ao menos 3 chaves (validado).

## Código Terraform

- Arquivos por módulo: `versions.tf`, `variables.tf`, `main.tf`, `outputs.tf`, `README.md` (módulos pequenos podem ter tudo em `main.tf`).
- Variáveis, outputs e nomes lógicos em português; argumentos de recursos AWS no original.
- Módulos: `required_providers` com limite inferior (`>= 6.0`). Raízes (`bootstrap`, `stacks/*`): versão fixada (`~> 6.0`) e `.terraform.lock.hcl` versionado.
- Variáveis de cliente **sem valor padrão** (white label).
- `for_each` sempre com chaves conhecidas no `plan`: use mapas de chave fixa quando os valores vêm de outros recursos.
- Valor pendente de decisão: `"PEND-NNN"` no `.tfvars`, que deve reprovar alguma validação.
