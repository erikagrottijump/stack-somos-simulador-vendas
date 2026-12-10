# Módulos

Padrão de contrato: [docs/contratos/contrato-modulos.md](../../docs/contratos/contrato-modulos.md). Regras: R2, R6 e R7 do [CONTRIBUTING](../../CONTRIBUTING.md). Todos são genéricos (white label).

| Módulo | Bloco do diagrama | Usado por |
|---|---|---|
| [`s3-bucket`](s3-bucket/) | Persistência: S3 (padrão seguro de bucket) | aplicacao, baseline-conta |
| [`rede`](rede/) | Detalhamento: VPC, subnets, NAT, flow logs | aplicacao |
| [`certificado`](certificado/) | Acesso: ACM | aplicacao |
| [`alb`](alb/) | Acesso: Application Load Balancer + OIDC | aplicacao |
| [`waf`](waf/) | Acesso: AWS WAF no ALB ([ADR-0013](../../docs/adr/0013-arquitetura-de-referencia-v4.md)) | aplicacao |
| [`computacao`](computacao/) | Aplicação: EC2 + Auto Scaling Group | aplicacao |
| [`banco-dados`](banco-dados/) | Persistência: RDS PostgreSQL | aplicacao |
| [`ecr`](ecr/) | Engenharia: Amazon ECR | aplicacao |
| [`segredos`](segredos/) | Controles: Secrets Manager | aplicacao |
| [`cicd`](cicd/) | Engenharia: role do GitHub Actions (OIDC) e CodeDeploy | aplicacao |
| [`observabilidade`](observabilidade/) | Controles: CloudWatch (logs, alarmes) | aplicacao |

CloudTrail, Budgets e o provedor OIDC do GitHub ficam na stack [`baseline-conta`](../stacks/baseline-conta/), porque pertencem à conta e não a um ambiente.
