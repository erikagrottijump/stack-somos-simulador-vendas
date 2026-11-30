# Infraestrutura (Terraform)

Código **genérico** ([ADR-0007](../docs/adr/0007-codigo-white-label-e-implantacoes.md)): nenhum dado de cliente entra nesta pasta.

| Pasta | Escopo | Aplicado | Estado |
|---|---|---|---|
| [bootstrap/](bootstrap/) | Bucket de estado remoto | 1x por conta | local → migrado para o próprio bucket |
| [stacks/baseline-conta/](stacks/baseline-conta/) | Governança da conta | 1x por conta | `conta/baseline.tfstate` |
| [stacks/aplicacao/](stacks/aplicacao/) | Ambiente da aplicação | 1x por ambiente | `ambientes/<ambiente>/aplicacao.tfstate` |
| [modules/](modules/) | Blocos reutilizáveis | — | — |

Ordem: `bootstrap` → `baseline-conta` → `aplicacao` (por ambiente). Ver [runbook](../docs/operacao/runbook-implantacao.md).

Decisões: [ADR-0003](../docs/adr/0003-terraform-como-iac.md), [ADR-0004](../docs/adr/0004-estado-remoto-terraform.md), [ADR-0007](../docs/adr/0007-codigo-white-label-e-implantacoes.md), [ADR-0008](../docs/adr/0008-baseline-de-governanca-da-conta.md).
