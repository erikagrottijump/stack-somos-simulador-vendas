# ADR-0007: Código white label: stacks genéricas e implantações por cliente

- **Status:** Aceita. Os itens 3 (configuração) e 4 (execução) foram substituídos pela [ADR-0010](0010-arquivo-unico-por-ambiente.md)
- **Data:** 2026-11-30
- **Autores:** Erika Grotti
- **Revisores/aprovadores:** Wesley
- **Relacionados:** [ADR-0003](0003-terraform-como-iac.md) (substitui a organização de pastas `infra/envs/`), [ADR-0004](0004-estado-remoto-terraform.md)

## Contexto

A solução será **produtizada**: o mesmo código deve atender outros clientes além da SOMOS. A ADR-0003 previa `infra/envs/<ambiente>/` com composição por ambiente, o que leva a duplicar código por cliente e por ambiente e a espalhar valores de cliente pelo código.

## Alternativas consideradas

| Alternativa | Prós | Contras |
|---|---|---|
| Pastas por ambiente com composição própria (`envs/dev`, `envs/prd`) | Simples para um cliente | Código duplicado; divergência entre ambientes; nomes de cliente no código |
| Terraform workspaces | Um só diretório | Estado e variáveis de cliente pouco explícitos; fácil aplicar no workspace errado |
| **Stacks genéricas + configuração por implantação** (`implantacoes/<cliente>/*.tfvars`) | Código único e testável; cliente = configuração; ambientes idênticos por construção | Exige script/convenção para combinar stack + variáveis + chave de estado |

## Decisão

1. **Código genérico (white label):** `infra/modules/` e `infra/stacks/` não contêm nome, domínio, conta, CIDR ou qualquer dado de cliente. Variáveis de cliente não têm valor padrão.
2. **Duas stacks:**
   - `infra/stacks/baseline-conta`: governança da conta, aplicada 1 vez por conta ([ADR-0008](0008-baseline-de-governanca-da-conta.md)).
   - `infra/stacks/aplicacao`: um ambiente da aplicação, aplicado 1 vez por ambiente.
3. **Configuração por implantação** em `implantacoes/<cliente>/`:
   - `comum.tfvars`: conta, região, prefixo e tags (usado por todas as stacks);
   - `backend.hcl`: bucket de estado do cliente;
   - `baseline.tfvars` e `<ambiente>.tfvars`.
   Esses arquivos **são versionados** (rastreabilidade) e **nunca contêm segredos**.
4. **Execução padronizada** por `scripts/tf.sh <cliente> <escopo> <comando>`, que fixa a chave de estado (`conta/baseline.tfstate` ou `ambientes/<ambiente>/aplicacao.tfstate`) e isola o diretório de trabalho por implantação.
5. **Proteções:**
   - `allowed_account_ids` em todos os providers: impossível aplicar a configuração de um cliente na conta de outro;
   - pendências na configuração são escritas como `PEND-NNN`, que reprovam nas validações e impedem `plan` com valor suposto.
6. `implantacoes/_modelo/` é o ponto de partida para um cliente novo.

## Consequências

- **Positivas:** novo cliente = nova pasta em `implantacoes/` e nova conta; correções e melhorias chegam a todos os clientes; ambientes de um mesmo cliente são idênticos, exceto pelo que está explícito no `.tfvars`.
- **Negativas:** mudanças nos módulos afetam todos os clientes, o que exige disciplina de contrato e CHANGELOG `[CONTRATO]`. Para muitos clientes, as configurações podem migrar para um repositório próprio.
- **Ações decorrentes:** a regra de `.gitignore` foi ajustada para versionar `implantacoes/**/*.tfvars`; nenhum valor de cliente pode entrar em `infra/`.
