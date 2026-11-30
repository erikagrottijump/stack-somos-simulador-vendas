# ADR-0009: Política de tags obrigatórias em todo recurso

- **Status:** Aceita. A tabela de tags obrigatórias foi revisada pela [ADR-0011](0011-revisao-das-tags-obrigatorias.md): `CentroDeCusto` passou a ser opcional
- **Data:** 2026-11-30
- **Autores:** Erika Grotti
- **Revisores/aprovadores:** Wesley
- **Relacionados:** [ADR-0007](0007-codigo-white-label-e-implantacoes.md), [ADR-0008](0008-baseline-de-governanca-da-conta.md), PEND-009, PEND-019, PEND-020

## Contexto

Todo recurso provisionado deve ser identificável por **projeto, cliente, centro de custo e responsável (owner)**, sem exceções, para rateio de custos, governança e operação. Só usar `default_tags` no provider não garante isso:
- alguns recursos não herdam `default_tags` (instâncias, volumes e interfaces de rede criados pelo Auto Scaling);
- a AWS cria recursos implícitos sem tags: route table principal e NACL padrão da VPC, log groups do RDS, segredo da senha mestre do RDS;
- recursos criados manualmente pelo runbook (ex.: segredo do OIDC) ficam fora do Terraform.

## Decisão

**Tags obrigatórias** (valor sempre definido; vazio ou `PEND-NNN` reprova o `plan`):

| Tag | Origem |
|---|---|
| `Projeto`, `Cliente`, `CentroDeCusto`, `Responsavel` | arquivo do ambiente, seção 2 ([ADR-0010](0010-arquivo-unico-por-ambiente.md)) (chaves configuráveis em `tags_obrigatorias`, para seguir o padrão corporativo de cada cliente) |
| `Ambiente`, `GerenciadoPor`, `Stack` | Automáticas, definidas pela stack |

**Mecanismos, em camadas:**

1. **Preventivo (código):**
   - `default_tags` em todos os providers;
   - validação das variáveis: chaves obrigatórias presentes, sem valor vazio ou `PEND-`.
2. **Cobertura dos recursos implícitos:**
   - instâncias, volumes e ENIs do ASG: `tag_specifications` do launch template e tags propagadas no ASG;
   - route table principal e NACL padrão: adotadas no Terraform (`aws_default_route_table`, `aws_default_network_acl`);
   - log groups do RDS: criados antes da instância, com tags e retenção;
   - segredo da senha mestre do RDS: tags aplicadas via API (`terraform_data` + AWS CLI), já que o segredo é criado pelo RDS;
   - snapshots do RDS: `copy_tags_to_snapshot = true`;
   - segredos manuais (runbook): criados com `--tags`.
3. **Verificação do plano (bloqueante):** `scripts/tf.sh ... plan -out=<arquivo>` roda `scripts/verificar_tags.py`. O script usa o **schema do provider** para saber quais tipos suportam tags, sem lista manual de exceções, e reprova se algum recurso, ou `tag_specification` do launch template, não tiver as tags. `scripts/tf.sh apply` só aceita plano salvo.
4. **Auditoria pós-apply (detectivo):** `scripts/auditar_tags.py` lista, na conta, recursos sem as tags. Cobre Tagging API, log groups e segredos, inclusive os criados fora do Terraform.

**Itens que não aceitam tags** (limitação da AWS, sem custo próprio ou com custo atribuído ao recurso pai): associações de route table, políticas IAM inline e anexos, configurações de bucket S3, políticas de ciclo de vida do ECR, ações de escalonamento do ASG, inscrições SNS, e ENIs gerenciadas pela AWS para ALB, NAT, RDS e VPC endpoint. O verificador lista esses tipos em toda execução, para transparência.

## Consequências

- **Positivas:** 100% dos recursos com suporte a tags do produto são verificáveis antes do apply. O custo pode ser rateado por cliente, projeto e centro de custo.
- **Negativas:**
  - o `terraform_data` que aplica tags no segredo do RDS exige **bash e AWS CLI** no ambiente que executa o Terraform;
  - definir as tags passa a ser **pré-requisito do bootstrap**: sem `CentroDeCusto` e `Responsavel`, nada é provisionado.
- **Fora do controle do projeto:**
  - recursos instalados pela organização na conta (ex.: stack `StackSet-hub-finops-cross-account-role-*`);
  - a VPC default (PEND-019).
  Tratamento: PEND-020 (Tag Policies da organização e ativação das tags de alocação de custo, na conta de gerenciamento).
