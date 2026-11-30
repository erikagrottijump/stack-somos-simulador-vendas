# ADR-0003: Terraform como ferramenta de IaC

- **Status:** Aceita. A organização de pastas (`infra/envs/`) foi substituída pela [ADR-0007](0007-codigo-white-label-e-implantacoes.md)
- **Data:** 2026-11-30
- **Autores:** Erika Grotti
- **Revisores/aprovadores:** Wesley
- **Relacionados:** [ADR-0004](0004-estado-remoto-terraform.md), diagrama v2 ("Infraestrutura como código")

## Contexto

O diagrama v2 prevê infraestrutura como código e ambientes segregados (dev, hml, prd). É preciso escolher a ferramenta.

## Alternativas consideradas

| Alternativa | Prós | Contras |
|---|---|---|
| **Terraform** | Declarativo, `plan` legível para revisão em PR, ecossistema amplo, conhecido pelo time | Gestão de estado é responsabilidade nossa |
| AWS CDK | Linguagem de programação, constructs de alto nível | Abstrações escondem detalhes na revisão; depende de CloudFormation |
| CloudFormation | Nativo, estado gerenciado pela AWS | Verboso, reuso limitado |

## Decisão

Usar **Terraform** (>= 1.10) com o provider `hashicorp/aws` (~> 6.0), organizado em:

- `infra/bootstrap`: recursos de suporte ao próprio Terraform (estado remoto).
- `infra/modules/<componente>`: módulos reutilizáveis, cada um com contrato documentado.
- `infra/envs/<ambiente>`: composição dos módulos por ambiente, com estado isolado.

## Consequências

- **Positivas:** o `plan` vira evidência revisável em cada PR, e os módulos podem ser reusados entre ambientes.
- **Negativas:** é preciso gerir o estado remoto e o lock ([ADR-0004](0004-estado-remoto-terraform.md)).
- **Ações decorrentes:** definir onde rodam `plan` e `apply` (PEND-013).
