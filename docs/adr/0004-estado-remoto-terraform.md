# ADR-0004: Estado remoto do Terraform em S3 com lock nativo

- **Status:** Proposta
- **Data:** 2026-11-30
- **Autores:** Erika Grotti
- **Revisores/aprovadores:** Wesley
- **Relacionados:** [ADR-0003](0003-terraform-como-iac.md), [ADR-0005](0005-estrategia-de-contas-e-ambientes.md), PEND-001, PEND-003

## Contexto

Dois arquitetos (e futuramente um pipeline) vão aplicar Terraform. O estado precisa ser compartilhado, versionado, criptografado e protegido contra execuções concorrentes.

## Alternativas consideradas

| Alternativa | Prós | Contras |
|---|---|---|
| **S3 com `use_lockfile = true`** (lock nativo, Terraform >= 1.10) | Um único recurso; sem DynamoDB | Exige Terraform >= 1.10 |
| S3 + tabela DynamoDB para lock | Padrão antigo, amplamente conhecido | Recurso extra; abordagem descontinuada pelo Terraform |
| HCP Terraform / Terraform Cloud | Estado e execução gerenciados | Custo, ferramenta de terceiros, dados fora da AWS do cliente |

## Decisão (proposta)

- Um bucket S3 de estado **por conta AWS**, criado por `infra/bootstrap`.
- Nome: `<prefixo>-tfstate-<account_id>-<regiao>` (prefixo depende de PEND-003).
- Versionamento ativo, criptografia SSE-S3, Block Public Access, política que nega acesso sem TLS e `prevent_destroy`.
- Lock nativo via `use_lockfile = true`.
- Chaves: `bootstrap/terraform.tfstate`, `conta/baseline.tfstate` e `ambientes/<ambiente>/aplicacao.tfstate` (definidas por `scripts/tf.sh`, [ADR-0007](0007-codigo-white-label-e-implantacoes.md)).

## Consequências

- **Positivas:** estado protegido e auditável; histórico de versões permite recuperar estado corrompido.
- **Negativas:** o bootstrap tem estado local inicial, que deve ser migrado para o próprio bucket (procedimento em [infra/bootstrap/README.md](../../infra/bootstrap/README.md)).
- **Pendente para aceite:** depende da estratégia de contas (ADR-0005 / PEND-001).
