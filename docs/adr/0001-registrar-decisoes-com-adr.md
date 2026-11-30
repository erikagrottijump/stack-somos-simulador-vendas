# ADR-0001: Registrar decisões de arquitetura com ADR

- **Status:** Aceita
- **Data:** 2026-11-30
- **Autores:** Erika Grotti
- **Revisores/aprovadores:** Wesley
- **Relacionados:** [CONTRIBUTING.md](../../CONTRIBUTING.md)

## Contexto

A arquitetura AWS é conduzida em conjunto por dois arquitetos, e o projeto tem escopo fechado com delimitadores contratuais. Decisões não registradas viram questionamento posterior, seja entre os arquitetos, com o time de desenvolvimento ou com o cliente.

## Alternativas consideradas

| Alternativa | Prós | Contras |
|---|---|---|
| ADRs em Markdown no repositório | Versionado junto ao código, revisado em PR, rastreável | Exige disciplina |
| Wiki/Confluence | Fácil de editar | Desacoplado do código, sem revisão formal |
| Sem registro formal | Rápido | Perda de contexto, retrabalho, conflitos |

## Decisão

Toda decisão que afete arquitetura, custo, segurança, operação ou contrato entre módulos é registrada como ADR em `docs/adr/`, revisada via PR pelo outro arquiteto. Decisões em aberto ficam em [docs/pendencias.md](../pendencias.md).

## Consequências

- **Positivas:** histórico auditável do "porquê"; onboarding mais rápido; base para alinhamento contratual feito pelo líder técnico e pelo agile.
- **Negativas:** overhead pequeno por decisão.
- **Ações decorrentes:** checklist de PR exige referência a ADR ou pendência.
