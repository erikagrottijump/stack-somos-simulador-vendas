# Visão geral da arquitetura

- **Versão:** v2 (enxuta). Decisão: [ADR-0002](../adr/0002-arquitetura-enxuta-ec2-rds.md)
- **Região:** us-east-1 (Norte da Virgínia)
- **Diagrama:** [diagramas/arquitetura-aws-v2.png](diagramas/arquitetura-aws-v2.png)

![Arquitetura AWS v2](diagramas/arquitetura-aws-v2.png)

## Fluxo principal

Usuários SOMOS → **Route 53** (DNS) → **ALB** (HTTPS com certificado **ACM** + autenticação **OIDC** no IdP corporativo) → **EC2 em Auto Scaling Group** (contêiner com frontend, APIs e motor de cálculo) → **RDS PostgreSQL** (dados) e **S3** (documentos e arquivos).

## Componentes e rastreabilidade para o código

| Bloco do diagrama | Serviço | Função | Módulo Terraform | Status |
|---|---|---|---|---|
| Acesso | Route 53 | DNS do domínio da aplicação | `stacks/aplicacao` (registro alias) | Implementado (PEND-007) |
| Acesso | ACM | Certificado TLS do domínio | `modules/certificado` | Implementado (PEND-007) |
| Acesso | Application Load Balancer | Entrada HTTPS e autenticação OIDC | `modules/alb` | Implementado (PEND-006) |
| Identidade corporativa | IdP existente (SSO/MFA) | Federação e grupos | — (externo) | PEND-006 |
| Aplicação e motor de cálculo | EC2 + Auto Scaling Group | Frontend, APIs, motor de cálculo, importações e PDFs | `modules/computacao` | Implementado (PEND-010, PEND-012) |
| Persistência e documentos | RDS PostgreSQL (Single-AZ) | Simulações, catálogo, premissas, carteiras, aprovações | `modules/banco-dados` | Implementado (PEND-008) |
| Persistência e documentos | S3 | Entradas, templates, PDFs e exportações (versionado) | `modules/s3-bucket` (via `stacks/aplicacao`) | Implementado |
| Engenharia e implantação | GitHub Actions (fora da AWS), ECR, CodeDeploy | CI/CD da aplicação ([ADR-0013](../adr/0013-arquitetura-de-referencia-v4.md)) | `modules/ecr`, `modules/cicd`, provedor OIDC na stack `conta` | Implementado (PEND-002, PEND-025) |
| Controles transversais | IAM | Menor privilégio | em cada módulo (roles por serviço) | Implementado |
| Controles transversais | Secrets Manager | Credenciais (RDS, Zoho, OIDC) | `modules/segredos`, RDS gerenciado, `modules/alb` (OIDC) | Implementado |
| Controles transversais | CloudWatch | Logs e métricas | `modules/observabilidade` | Implementado |
| Engenharia e observabilidade | Datadog (fora da AWS) | Monitoramento, logs e alertas ([ADR-0013](../adr/0013-arquitetura-de-referencia-v4.md)) | agente em `modules/computacao`, integração em `stacks/baseline-conta` | Implementado, desligado (PEND-024) |
| Controles transversais | CloudTrail | Auditoria AWS | `stacks/baseline-conta` | Implementado |
| Controles transversais | AWS Budgets | Custos e alertas | `stacks/baseline-conta` | Implementado (PEND-017) |
| Dados de entrada e interfaces | Zoho CRM (até 2 fluxos via API) | Integração externa | — (aplicação) | Fora do Terraform |

## Detalhes não representados no diagrama

O diagrama é uma visão lógica. Os itens abaixo são detalhamento necessário para implementação, sem alterar a arquitetura decidida. Cada um está rastreado:

| Item | Pendência |
|---|---|
| VPC em 3 camadas (pública, aplicação, dados) em 2 AZs, implementada no módulo `rede` | PEND-004 (CIDR) |
| Saída das EC2 para a internet: NAT único + endpoint gateway S3 | PEND-011 |
| Conectividade com a rede corporativa Cogna | PEND-005 |
| Contas AWS e segregação de dev, hml e prd | PEND-001 / [ADR-0005](../adr/0005-estrategia-de-contas-e-ambientes.md) |
| Dimensionamento das instâncias EC2 e RDS | PEND-012 |

Governança da conta (fora do diagrama, sem custo relevante): [ADR-0008](../adr/0008-baseline-de-governanca-da-conta.md). Levantamento da conta: [levantamento-conta-2026-11-30.md](levantamento-conta-2026-11-30.md).

## Riscos aceitos pela arquitetura enxuta

Riscos registrados em [ADR-0002](../adr/0002-arquitetura-enxuta-ec2-rds.md#consequências), em troca de menor custo:

- RDS Single-AZ: falha da zona de disponibilidade causa indisponibilidade até a restauração.
- Sem WAF: proteção de borda limitada a security groups e à autenticação OIDC no ALB.
- Importações e PDFs processados na própria aplicação, competindo por recursos com o motor de cálculo.
