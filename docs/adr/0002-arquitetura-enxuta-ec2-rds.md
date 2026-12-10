# ADR-0002: Arquitetura enxuta: EC2 com Auto Scaling + RDS Single-AZ

- **Status:** Substituída por [ADR-0013](0013-arquitetura-de-referencia-v4.md) em 2026-12-10
- **Data:** 2026-11-30
- **Autores:** Erika Grotti, Wesley
- **Revisores/aprovadores:** Arquitetura Jump; validação contratual a cargo do líder técnico e do agile
- **Relacionados:** Proposta Jump nº 20262392 v4.1, [visão geral](../arquitetura/visao-geral.md), [diagrama v2](../arquitetura/diagramas/arquitetura-aws-v2.png)

## Contexto

A proposta comercial v4.1 apresentou uma arquitetura de referência robusta: CloudFront, Cognito, ECS/Fargate, SQS com workers assíncronos, Aurora PostgreSQL Multi-AZ, WAF, KMS, GuardDuty e Config. O cliente (Cogna/SOMOS) solicitou uma solução **mais enxuta e de menor custo**.

Perfil da carga: simulador comercial interno, referência de 300 acessos simultâneos, sem processamento transacional financeiro.

## Alternativas consideradas

| Alternativa | Prós | Contras |
|---|---|---|
| Arquitetura da proposta v4.1 | Alta disponibilidade, processamento assíncrono, proteção de borda | Custo e complexidade operacional maiores que o solicitado pelo cliente |
| **Arquitetura enxuta (v2)** | Menor custo, menos componentes, operação mais simples | Riscos listados abaixo |

## Decisão

Adotar a arquitetura v2 ([diagrama](../arquitetura/diagramas/arquitetura-aws-v2.png)):

- **Acesso:** Route 53, ACM e Application Load Balancer com autenticação OIDC direta no IdP corporativo (sem Cognito).
- **Aplicação:** EC2 em Auto Scaling Group, com aplicação em contêiner contendo frontend, APIs e motor de cálculo. Importações e geração de PDF ficam na própria aplicação.
- **Persistência:** RDS PostgreSQL Single-AZ com backups automáticos e S3 versionado.
- **CI/CD:** CodePipeline, CodeBuild, ECR e CodeDeploy.
- **Controles:** IAM, Secrets Manager, CloudWatch, CloudTrail e AWS Budgets.
- **Região:** us-east-1.

## Consequências

- **Positivas:** custo menor; menos serviços para operar; aderente ao pedido do cliente.
- **Negativas / riscos aceitos:**
  - **R1:** RDS Single-AZ é ponto único de falha. Falha de zona exige restauração (RTO/RPO a definir em PEND-008).
  - **R2:** Sem WAF. A proteção de borda fica restrita a security groups e à autenticação no ALB.
  - **R3:** PDFs e importações síncronos na mesma instância competem com o motor de cálculo sob carga.
  - **R4:** Com mínimo de 1 instância no Auto Scaling Group, uma falha ou um deploy pode causar indisponibilidade (dimensionamento em PEND-012).
- **Mitigações possíveis (não contratadas, para reavaliação se um risco se materializar):** RDS Multi-AZ, WAF no ALB, fila SQS com worker, mínimo de 2 instâncias em zonas diferentes. O gatilho de reavaliação é o resultado do teste de carga de 300 acessos ou um incidente em produção.
- **Ações decorrentes:**
  - Alinhamento contratual da mudança em relação à proposta v4.1: **líder técnico e agile do projeto** (fora do escopo deste repositório).
  - Detalhamento de rede, contas e dimensionamento: PEND-001, PEND-004, PEND-011, PEND-012.
