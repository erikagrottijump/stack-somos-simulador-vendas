# ADR-0013: Adotar a arquitetura de referência v4.0 (Multi-AZ e ferramentas corporativas)

- **Status:** Proposta
- **Data:** 2026-12-09
- **Autores:** Wesley Anjos
- **Revisores/aprovadores:** Erika Grotti (pendente); alinhamento contratual a cargo do líder técnico e do agile
- **Relacionados:** substitui a [ADR-0002](0002-arquitetura-enxuta-ec2-rds.md); [diagrama v4.0](../arquitetura/diagramas/arquitetura-aws-v4.webp); [estimativa de custos 2026-12-09](../custos/estimativa-2026-12-09.md); PEND-002, PEND-006, PEND-008, PEND-012, PEND-015, PEND-021, PEND-024 a PEND-028

## Contexto

A [ADR-0002](0002-arquitetura-enxuta-ec2-rds.md) adotou uma arquitetura enxuta (v2) a pedido do cliente e aceitou quatro riscos: R1 (RDS Single-AZ), R2 (sem WAF), R3 (PDFs e importações na mesma instância) e R4 (mínimo de 1 instância).

O desenho **v4.0** ("Arquitetura de referência · AWS Multi-AZ com ferramentas corporativas") passou a ser o desenho final da infraestrutura. Ele mantém a base da v2 (VPC em 2 zonas, ALB com OIDC, EC2 em Auto Scaling, RDS PostgreSQL, S3, ECR, CodeDeploy, Secrets Manager, CloudWatch, CloudTrail, Budgets, IAM), mas difere em:

| Item | v2 (ADR-0002, código atual) | v4.0 |
|---|---|---|
| Borda | Security groups e OIDC no ALB | **AWS WAF** com regras gerenciadas no ALB |
| Aplicação | Mínimo de 1 instância; 2ª sob demanda | **Mínimo de 2 instâncias, 1 por zona** |
| Banco | RDS Single-AZ | **RDS Multi-AZ**, standby com failover automático |
| Saída para a internet | 1 NAT Gateway | **1 NAT Gateway por zona** |
| IdP | A definir (PEND-006) | **Microsoft Entra ID** (SSO, MFA e grupos) |
| Esteira | CodePipeline + CodeBuild na AWS | **GitHub Actions** (build, testes, imagem) publicando no ECR e acionando o CodeDeploy |
| Análise de código | Nenhuma | **Veracode**, antes da publicação |
| Observabilidade | CloudWatch | **Datadog** (agente nas EC2), com métricas e logs do CloudWatch integrados |
| Ambientes | `dev` (dev + hml) e `prd` | **desenvolvimento, homologação e produção**, segregados; o desenho representa a produção |
| Tipos de instância | Estimativa On-Demand | Escolhidos para aproveitar as **reservas e Savings Plans da Cogna** |

GitHub, Veracode e Datadog são ferramentas corporativas, com licenças fora da estimativa AWS.

## Alternativas consideradas

| Alternativa | Prós | Contras |
|---|---|---|
| A. Manter a v2 (ADR-0002) | Custo menor (~US$ 530/mês com a D1); nada a refazer | Diverge do desenho final; mantém os riscos R1, R2 e R4; esteira e observabilidade fora do padrão corporativo |
| **B. Adotar a v4.0 completa** | Alinha com o desenho final; elimina R1, R2 e R4; usa as ferramentas corporativas | Custo AWS ~1,9x (~US$ 982/mês On-Demand, ver estimativa); refazer o módulo `cicd`; novas dependências externas (GitHub, Veracode, Datadog) |
| C. Adotar só a alta disponibilidade (Multi-AZ, 2 instâncias, WAF) e manter CodePipeline e CloudWatch | Elimina R1, R2 e R4 com menos mudança de código | Diverge do desenho final na esteira e na observabilidade |

## Decisão

Alternativa B. A infraestrutura passa a seguir o [diagrama v4.0](../arquitetura/diagramas/arquitetura-aws-v4.webp):

1. **Produção (`prd`):** RDS Multi-AZ; Auto Scaling com mínimo de 2 instâncias distribuídas nas 2 zonas; 1 NAT Gateway por zona; AWS WAF associado ao ALB.
2. **Desenvolvimento (`dev`) e homologação (`hml`):** ambientes separados, com o mesmo código e dimensionamento reduzido: Single-AZ, 1 instância, 1 NAT, liga/desliga agendado. O WAF também é aplicado, para que as regras sejam testadas antes da produção.
3. **Autenticação:** OIDC no ALB com o Microsoft Entra ID.
4. **Esteira:** GitHub Actions no repositório da aplicação, autenticado na AWS por OIDC (sem chaves de acesso), com build, testes, análise do Veracode, publicação da imagem no ECR e deploy pelo CodeDeploy. O CodePipeline, o CodeBuild e a conexão CodeConnections deixam de existir. A aprovação manual da produção passa para a proteção do *environment* `prd` no GitHub.
5. **Observabilidade:** agente do Datadog nas instâncias e integração do Datadog com a conta AWS. Os alarmes do CloudWatch permanecem como alerta mínimo independente do Datadog.
6. **Tipos de instância:** confirmar com a Cogna quais tipos de EC2 e RDS estão cobertos pelas reservas e Savings Plans antes de provisionar a produção (PEND-028).

Fica fora do desenho e continua como na ADR-0002: processamento assíncrono (SQS/worker), CloudFront, Cognito e GuardDuty (PEND-018).

## Consequências

- **Positivas:**
  - Riscos R1 (banco), R2 (borda) e R4 (instância única) da ADR-0002 deixam de existir em produção.
  - Deploy sem indisponibilidade em produção, com 2 instâncias.
  - Esteira, análise de código e monitoramento no padrão corporativo.
- **Negativas / riscos aceitos:**
  - Custo AWS sobe de US$ 468/mês (estimativa original) para **~US$ 982/mês On-Demand**, ou ~US$ 820/mês com 2× `m7i.large` em vez de 2× `m7i.xlarge` na produção ([estimativa](../custos/estimativa-2026-12-09.md)). Reservas e Savings Plans da Cogna podem reduzir esse valor.
  - Licenças de GitHub, Veracode e Datadog não estão na estimativa AWS.
  - A esteira passa a depender do GitHub e do Veracode; o monitoramento principal, do Datadog.
  - **R3 continua:** PDFs e importações síncronos competem com o motor de cálculo. Com 2 instâncias o impacto é menor, mas a fila com worker segue não contratada.
  - `dev` e `hml` continuam Single-AZ e com 1 instância: podem ficar indisponíveis em deploy ou falha.
- **Ações decorrentes:**
  - Ao aceitar esta ADR: marcar a ADR-0002 como `Substituída por ADR-0013`.
  - Alinhamento contratual com o cliente: **líder técnico e agile** (fora do escopo deste repositório).
  - Novo orçamento da conta (PEND-027).
  - Implementação, em PRs separados: `prd.tfvars` (Multi-AZ, mínimo 2, NAT por zona); módulo `waf`; troca do CodePipeline pelo GitHub Actions (provedor OIDC na stack `conta`, role por ambiente, workflow modelo em `templates/aplicacao`, `[CONTRATO]`); Datadog (agente e integração); `implantacoes/somos/hml.tfvars`; documentação e diagrama.
  - Pendências: PEND-024 (Datadog), PEND-025 (Veracode), PEND-026 (ambiente hml), PEND-027 (orçamento), PEND-028 (reservas da Cogna); PEND-002 e PEND-006 atualizadas.
