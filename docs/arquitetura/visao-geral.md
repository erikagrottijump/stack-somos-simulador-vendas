# Visão geral da arquitetura

- **Versão:** v4.0, arquitetura de referência Multi-AZ com ferramentas corporativas. Decisão: [ADR-0013](../adr/0013-arquitetura-de-referencia-v4.md), que substitui a v2 ([ADR-0002](../adr/0002-arquitetura-enxuta-ec2-rds.md))
- **Região:** us-east-1 (Norte da Virgínia)
- **Diagrama:** [diagramas/arquitetura-aws-v4.webp](diagramas/arquitetura-aws-v4.webp). O desenho representa a produção; dev e hml usam o mesmo código com dimensionamento reduzido.

![Arquitetura AWS v4.0](diagramas/arquitetura-aws-v4.webp)

## Fluxo principal

Usuários SOMOS → **Route 53** (DNS) → **AWS WAF** + **ALB** (HTTPS com certificado **ACM** e autenticação **OIDC** no **IdP corporativo**) → **EC2 em Auto Scaling Group**, 1 por zona (contêiner com frontend, APIs e motor de cálculo) → **RDS PostgreSQL Multi-AZ** (dados) e **S3** (documentos e arquivos).

Entrega: **GitHub Actions** (testes, Veracode, imagem) → **ECR** → **CodeDeploy** nas 2 zonas. Observabilidade: **CloudWatch** (alarmes mínimos) e **Datadog** (agente nas EC2 e integração com a conta).

## Componentes e rastreabilidade para o código

| Bloco do diagrama | Serviço | Função | Módulo Terraform | Status |
|---|---|---|---|---|
| Acesso | Route 53 | DNS do domínio da aplicação | `stacks/aplicacao` (registro alias) | Implementado (PEND-007) |
| Acesso | AWS Certificate Manager | Certificado TLS do domínio | `modules/certificado` | Implementado (PEND-007) |
| Acesso | AWS WAF | Regras gerenciadas e limite por IP no ALB | `modules/waf` | Implementado (dev em modo `contar`) |
| Acesso | Application Load Balancer | Entrada HTTPS nas 2 zonas e autenticação OIDC | `modules/alb` | Implementado (PEND-006) |
| Ambiente Cogna | IdP corporativo (provável Microsoft Entra ID) | SSO, MFA e grupos de acesso | — (externo; qualquer IdP OIDC) | PEND-006 |
| Zonas A e B | EC2 + Auto Scaling Group | Frontend, APIs, motor de cálculo, importações e PDFs; mínimo de 2 instâncias, 1 por zona, no prd | `modules/computacao` | Implementado (PEND-010, PEND-012) |
| Zonas A e B | RDS PostgreSQL Multi-AZ | Primário e standby com failover automático; backups automáticos | `modules/banco-dados` | Implementado (PEND-008) |
| Zonas A e B | NAT Gateway | Saída para APIs externas autorizadas, 1 por zona no prd | `modules/rede` | Implementado (PEND-011) |
| Serviços gerenciados | Amazon S3 | Entradas, templates, PDFs e exportações (versionado) | `modules/s3-bucket` (via `stacks/aplicacao`) | Implementado |
| Serviços gerenciados | Secrets Manager | Credenciais: banco ([ADR-0012](../adr/0012-senha-fixa-do-banco-fora-do-estado.md)), Zoho, OIDC, Datadog | `modules/segredos`, `modules/banco-dados` | Implementado |
| Serviços gerenciados | AWS IAM | Menor privilégio e acesso via OIDC | em cada módulo (roles por serviço) | Implementado |
| Serviços gerenciados | AWS CloudTrail | Auditoria da conta | `stacks/baseline-conta` | Implementado |
| Serviços gerenciados | AWS Budgets | Custos e alertas | `stacks/baseline-conta` | Implementado (PEND-027) |
| Serviços gerenciados | Amazon CloudWatch | Logs, métricas e alarmes | `modules/observabilidade` | Implementado |
| Serviços gerenciados | AWS CodeDeploy | Implantação gradual nas 2 zonas, com rollback | `modules/cicd` | Implementado |
| Serviços gerenciados | Amazon ECR | Imagens versionadas, imagem em uso protegida | `modules/ecr` | Implementado |
| Engenharia (fora da AWS) | GitHub e GitHub Actions | Código, build, testes, imagem e publicação | `modules/cicd` (role OIDC), provedor OIDC em `stacks/baseline-conta`, workflow em `templates/aplicacao` | Implementado (PEND-002) |
| Engenharia (fora da AWS) | Veracode | Análise de segurança antes da publicação | etapa reservada no workflow modelo | PEND-025 |
| Engenharia (fora da AWS) | Datadog | Monitoramento, logs e alertas | agente em `modules/computacao`, integração em `stacks/baseline-conta` | Implementado, desligado (PEND-024) |
| Engenharia (fora da AWS) | Infraestrutura como código | Versionada no GitHub | este repositório | Implementado |
| Ambiente Cogna | Zoho CRM, data lake, bases corporativas | Fontes de dados por API, data lake ou arquivos | — (aplicação) | Fora do Terraform (PEND-005) |

## Ambientes

| Ambiente | Arquivo | Diferenças em relação ao desenho |
|---|---|---|
| dev | [`somos/dev.tfvars`](../../implantacoes/somos/dev.tfvars) | Single-AZ, 1 instância, 1 NAT, liga/desliga em dias úteis, WAF em modo `contar` |
| hml | [`somos/hml.tfvars`](../../implantacoes/somos/hml.tfvars) | Igual ao dev, com o WAF bloqueando |
| prd | [`somos/prd.tfvars`](../../implantacoes/somos/prd.tfvars) | Igual ao desenho |

## Detalhes não representados no diagrama

O diagrama é uma visão lógica. Os itens abaixo são detalhamento necessário para implementação. Cada um está rastreado:

| Item | Pendência |
|---|---|
| VPC em 3 camadas (pública, aplicação, dados) em 2 zonas, com endpoint gateway S3 e flow logs | PEND-004 (CIDR) |
| Conectividade com a rede corporativa Cogna | PEND-005 |
| Contas AWS e segregação de dev, hml e prd | PEND-001, PEND-015, PEND-026 / [ADR-0005](../adr/0005-estrategia-de-contas-e-ambientes.md) |
| Dimensionamento das instâncias EC2 e RDS e uso das reservas da Cogna | PEND-012, PEND-028 |

Governança da conta: [ADR-0008](../adr/0008-baseline-de-governanca-da-conta.md). Levantamento da conta: [levantamento-conta-2026-11-30.md](levantamento-conta-2026-11-30.md). Custos: [estimativa de 2026-12-09](../custos/estimativa-2026-12-09.md).

## Riscos aceitos

Registrados na [ADR-0013](../adr/0013-arquitetura-de-referencia-v4.md#consequências) e na [ADR-0012](../adr/0012-senha-fixa-do-banco-fora-do-estado.md#consequências):

- Importações e PDFs processados na própria aplicação, competindo por recursos com o motor de cálculo (risco R3 da v2, mantido).
- dev e hml com 1 instância e banco Single-AZ: podem ficar indisponíveis em deploy ou falha.
- A aplicação conecta ao banco como usuário mestre, com senha fixa e sem rotação automática.
- Esteira e monitoramento dependem de serviços externos (GitHub, Veracode, Datadog).
