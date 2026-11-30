# ADR-0011: Revisão das tags obrigatórias: sem centro de custo

- **Status:** Aceita
- **Data:** 2026-11-30
- **Autores:** Erika Grotti
- **Revisores/aprovadores:** Wesley
- **Relacionados:** altera a tabela de tags obrigatórias da [ADR-0009](0009-politica-de-tags-obrigatorias.md); PEND-009

## Contexto

A ADR-0009 exigia `Projeto`, `Cliente`, `CentroDeCusto` e `Responsavel`. O projeto não tem um centro de custo definido, e a identificação por projeto, cliente e responsável atende ao rateio e à governança. Manter uma tag obrigatória sem valor real bloquearia todo provisionamento ou induziria valores artificiais.

## Decisão

- Tags obrigatórias padrão do produto: **`Projeto`, `Cliente`, `Responsavel`** (owner), mais as automáticas `Ambiente`, `GerenciadoPor` e `Stack`.
- `CentroDeCusto` passa a ser **opcional**. Um cliente que exigir a tag a inclui em `tags_obrigatorias` no arquivo do ambiente.
- Continuam valendo todos os mecanismos da ADR-0009: validação, cobertura de recursos implícitos, verificação do plano e auditoria.
- A exigência mínima de 3 chaves obrigatórias continua validada.

## Consequências

- **Positivas:** o bootstrap e a governança da conta da SOMOS não dependem mais de um dado inexistente.
- **Negativas:** sem centro de custo, o rateio contábil é feito por `Projeto` e `Cliente`. Se a Jump ou a Cogna exigir centro de custo no futuro, basta incluir a chave em `tags_obrigatorias` e o valor em `tags`; o próximo `apply` aplica a tag em todos os recursos.
