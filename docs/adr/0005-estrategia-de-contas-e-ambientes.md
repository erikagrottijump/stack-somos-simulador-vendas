# ADR-0005: Estratégia de contas AWS e ambientes

- **Status:** Proposta
- **Data:** 2026-11-30
- **Autores:** Erika Grotti
- **Revisores/aprovadores:** Wesley; confirmação da Cogna/SOMOS (titular das contas)
- **Relacionados:** PEND-001, [ADR-0004](0004-estado-remoto-terraform.md)

## Contexto

O diagrama v2 prevê desenvolvimento, homologação e produção segregados, mas não define se a segregação é por conta AWS ou dentro de uma única conta. Pela proposta, a Cogna/SOMOS é responsável pelo provisionamento das contas e pelos custos.

## Alternativas consideradas

| Alternativa | Prós | Contras |
|---|---|---|
| A. Uma conta, 3 ambientes (VPCs/tags separadas) | Simples de provisionar | Mesmo limite de blast radius; IAM complexo para isolar prod; custos misturados |
| B. Conta por ambiente (dev, hml, prd) | Isolamento forte; custos e permissões separados por conta | Exige 3 contas no AWS Organizations da Cogna |
| C. Duas contas: não-prod (dev + hml) e prd | Isola produção com menos contas | Dev e hml compartilham limites |

## Decisão (proposta)

Preferência por **B**, com **C** como alternativa aceitável. A decisão final depende do padrão corporativo da Cogna e da disponibilidade das contas (PEND-001).

## Consequências

- Define quantos buckets de estado existirão (ADR-0004) e como os providers são configurados por ambiente (perfil/role por conta).
- **Ações decorrentes:** obter, via líder técnico, o padrão de contas e landing zone da Cogna (Organizations, Control Tower, SCPs existentes).
