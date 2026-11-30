# ADR-0010: Arquivo único por ambiente

- **Status:** Aceita
- **Data:** 2026-11-30
- **Autores:** Erika Grotti
- **Revisores/aprovadores:** Wesley
- **Relacionados:** substitui o item 3 (configuração por implantação) e o item 4 (execução) da [ADR-0007](0007-codigo-white-label-e-implantacoes.md); [ADR-0009](0009-politica-de-tags-obrigatorias.md)

## Contexto

Na ADR-0007, a configuração de um cliente ficava em 4 arquivos: `comum.tfvars`, `backend.hcl`, `baseline.tfvars` e `<ambiente>.tfvars`. Para o produto ser **100% replicável**, provisionar um ambiente novo, do mesmo cliente ou de outro, deve exigir a edição de **um único arquivo**.

## Alternativas consideradas

| Alternativa | Prós | Contras |
|---|---|---|
| Vários arquivos por cliente (ADR-0007) | Separação por escopo | Vários arquivos a editar; valores repetidos (bucket no backend.hcl) |
| Uma stack única com tudo | Um arquivo e uma execução | Recursos de conta duplicados quando há vários ambientes na mesma conta |
| **Arquivo único por ambiente, lido pelas 3 stacks** | Um arquivo; nada derivado à mão; stacks continuam separadas | Variáveis de outras stacks precisam ser declaradas (sem uso) em cada stack |

## Decisão

1. Cada ambiente tem **um arquivo**: `implantacoes/<cliente>/<ambiente>.tfvars`. Ele é organizado em seções:
   1. conta e identificação (`conta_aws_id`, `regiao`, `prefixo`);
   2. tags (`tags`, opcional `tags_obrigatorias`);
   3. governança da conta (`governanca_conta`);
   4. ambiente (`ambiente`, `rede`, `dominio`, `acesso`, `aplicacao`, `computacao`, `banco`, `cicd`, `observabilidade`).
2. As 3 stacks (`bootstrap`, `conta`, `aplicacao`) recebem o **mesmo arquivo**. As variáveis que pertencem a outra stack são declaradas em `variaveis_outras_stacks.tf`, sem uso, para não gerar avisos.
3. `scripts/tf.sh <arquivo> <stack> <comando>` **deriva** tudo o que não é decisão humana:
   - bucket de estado: `<prefixo>-tfstate-<conta_aws_id>-<regiao>`;
   - chaves de estado: `conta/baseline.tfstate`, `ambientes/<ambiente>/aplicacao.tfstate`;
   - estado do bootstrap: local, em `.estado-local/<conta>/` (fora do Git);
   - diretório de trabalho do Terraform isolado por conta, ambiente e stack.
4. `implantacoes/_modelo/ambiente.tfvars` é o ponto de partida para qualquer ambiente novo.

## Consequências

- **Positivas:**
  - replicar = copiar um arquivo, preencher e executar 3 stacks;
  - revisão de PR de um ambiente novo = revisão de um arquivo;
  - nenhum valor repetido entre arquivos.
- **Negativas:**
  - ambientes na mesma conta repetem `governanca_conta` e devem mantê-la igual (a stack `conta` é aplicada uma vez por conta);
  - `scripts/tf.sh` lê `conta_aws_id`, `regiao`, `prefixo` e `ambiente` como atribuições simples (`chave = "valor"`), então esses 4 campos não podem usar expressões;
  - o estado do bootstrap é local. Se ele se perder, o bucket é reimportado com `terraform import`, e o bucket tem `prevent_destroy`.
