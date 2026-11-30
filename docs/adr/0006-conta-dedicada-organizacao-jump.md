# ADR-0006: Conta AWS dedicada na organização Jump para início do projeto

- **Status:** Aceita
- **Data:** 2026-11-30
- **Autores:** Erika Grotti
- **Revisores/aprovadores:** Wesley
- **Relacionados:** [ADR-0005](0005-estrategia-de-contas-e-ambientes.md), [ADR-0004](0004-estado-remoto-terraform.md), PEND-001, PEND-014, PEND-015

## Contexto

A proposta prevê que a Cogna/SOMOS provisione os ambientes AWS sob sua titularidade e arque com os custos. Essas contas ainda não estão disponíveis (PEND-001), e a construção da infraestrutura não deve esperar por elas.

## Alternativas consideradas

| Alternativa | Prós | Contras |
|---|---|---|
| Aguardar as contas da Cogna | Nenhuma migração depois | Bloqueia o início da construção |
| Usar uma conta Jump já existente | Imediato | Mistura com outros projetos, risco de conflito de permissões e custos |
| **Criar uma conta dedicada na organização Jump** | Isolamento, custos rastreáveis por conta, início imediato | Migração futura para as contas da Cogna, se exigida |

## Decisão

Criar **uma conta AWS dedicada a este projeto** dentro da AWS Organizations da Jump e iniciar a construção nela.

## Consequências

- **Positivas:** início imediato; o isolamento por conta facilita a apuração de custo e uma eventual entrega ou migração.
- **Negativas / riscos:**
  - Se a produção precisar ficar em conta da Cogna, será necessário reaplicar o Terraform na conta de destino e migrar dados. O código deve ser **agnóstico de conta**: nenhum ID de conta fixo no código, apenas variáveis e `aws_caller_identity`.
  - Os custos AWS nesta fase ficam com a Jump até haver definição contrária (alinhamento com líder técnico e agile).
- **Ações decorrentes:**
  - Definir nome, e-mail raiz e OU da conta (PEND-014).
  - Definir quais ambientes ficam nesta conta e se a produção será aqui ou na Cogna (PEND-015).
  - ADR-0005 segue `Proposta` para o desenho de destino; esta ADR cobre a fase inicial.
