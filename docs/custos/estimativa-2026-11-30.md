# Estimativa de custos: 2026-11-30

> **Substituída** pela [estimativa de 2026-12-09](estimativa-2026-12-09.md) (arquitetura v4.0, [ADR-0013](../adr/0013-arquitetura-de-referencia-v4.md)). Mantida como histórico.

- **Fonte:** AWS Pricing Calculator, exportada em 2026-11-30 (us-east-1, On-Demand, sem custo inicial)
- **Total estimado:** **US$ 468,02/mês**, ou US$ 5.616,24 em 12 meses
- **Uso no código:** orçamento da conta (`governanca_conta.orcamento.valor_mensal_usd = 470`) e dimensionamento dos arquivos `implantacoes/somos/dev.tfvars` e `prd.tfvars`

## Itens da estimativa e onde estão no código

| Item da estimativa | US$/mês | Configuração no código |
|---|---:|---|
| EC2 prod: m7i.xlarge 24x7, EBS 50 GB | 151,17 | `prd.tfvars`: `computacao.tipo_instancia = "m7i.xlarge"`, `volume_gb = 50`, `minima = 1` |
| EC2 prod: +1 m7i.xlarge até 176 h/mês (picos) | 36,44 | `prd.tfvars`: `maxima = 2`, **somente sob demanda** (escala pela CPU, `cpu_alvo = 60`). Valor da estimativa é o teto; sem pico, o custo é zero |
| Elastic Load Balancing: 1 ALB | 17,01 | módulo `alb` |
| Route 53: 1 zona hospedada | 0,90 | `dominio.zona_route53_id` (PEND-007) |
| VPC: 2 IPv4 públicos (ALB) | 7,30 | ALB em 2 AZs |
| ACM: 1 certificado | 0,00 | módulo `certificado` |
| VPC: 1 NAT Gateway, 10 GB/mês | 36,95 | `rede.nat_gateway_modo = "unico"` |
| RDS prod: db.m7g.large Single-AZ, 100 GB gp3 | 134,14 | `prd.tfvars`: `banco.classe_instancia = "db.m7g.large"`, `armazenamento_gb = 100` |
| S3: 500 GB, 500 mil PUT, 5 mi GET | 16,00 | bucket de documentos |
| ECR: 20 GB | 2,00 | módulo `ecr` (ciclo de vida: últimas 30 imagens) |
| CodeBuild: 100 builds de 5 min | 2,50 | módulo `cicd` (`BUILD_GENERAL1_SMALL`) |
| CodePipeline V2: 1.000 min | 1,80 | módulo `cicd` |
| CodeDeploy (EC2) | 0,00 | módulo `cicd` |
| CloudWatch: 20 GB logs, 20 métricas, 3 painéis, 10 alarmes | 17,09 | módulo `observabilidade` (7 alarmes por ambiente) + flow logs + logs do RDS |
| Secrets Manager: 10 segredos | 4,50 | por ambiente: senha do RDS, `crm` e OIDC (3) |
| CloudTrail: 1 trilha de gestão | 0,00 | stack `conta` |
| EC2 dev/hml: m7i.large 30% do mês | 22,08 | `dev.tfvars`: `tipo_instancia = "m7i.large"` + agendamento 08h-18h em dias úteis |
| EBS dev/hml: 20 GB gp3 | 1,60 | `dev.tfvars`: `volume_gb = 20` |
| RDS dev/hml: db.t4g.medium 30% do mês, 20 GB | 16,54 | `dev.tfvars`: `banco.agenda` (liga 07h50, desliga 18h10 em dias úteis) |
| **Total** | **468,02** | |

## Divergências entre a estimativa e o código

| # | Divergência | Impacto estimado | Tratamento |
|---|---|---:|---|
| D1 | A estimativa tem **1 ALB e 1 NAT** no total. O código cria um conjunto **por ambiente** (ver abaixo) | **+ ~US$ 61/mês** quando dev e prd existirem | PEND-021 |
| D2 | VPC Flow Logs (`ALL`) e logs do RDS entram no CloudWatch; a estimativa considera 20 GB de logs no total | baixo; depende do tráfego | acompanhar no primeiro mês; reduzir para `REJECT` se necessário |
| D3 | Transferência de dados para a internet não está na estimativa | baixo (aplicação interna) | acompanhar via Budgets |
| D4 | Itens sem custo ou de custo desprezível, fora da estimativa: Access Analyzer, Budgets, EventBridge Scheduler, scan básico do ECR, armazenamento de logs do ALB e do CloudTrail no S3 | desprezível | — |

### D1 explicada: entrada e saída de rede por ambiente

Cada ambiente tem a própria **porta de entrada** (o ALB, por onde os usuários acessam) e a própria **porta de saída** (o NAT, por onde as instâncias acessam a internet, por exemplo o Zoho CRM). As duas cobram por hora, mesmo sem uso:

| Por ambiente | US$/mês |
|---|---:|
| ALB | 17,01 |
| 2 IPs públicos do ALB | 7,30 |
| NAT Gateway (com IP e 10 GB) | 36,95 |
| **Total fixo por ambiente** | **~61** |

A calculadora contou esse conjunto **uma vez só**. Com dev e prd, o código cria **dois**, e o do dev fica ligado 24x7, mesmo com as instâncias e o banco desligados à noite.

| Opção | Custo | Prós | Contras |
|---|---:|---|---|
| **A. Manter um conjunto por ambiente (recomendada)** | ~US$ 529/mês | Dev e prd isolados (um erro no dev não afeta a produção); o código continua simples e replicável; é **inevitável** se a produção for para uma conta da Cogna (PEND-015) | +US$ 61/mês |
| B. Compartilhar ALB e NAT entre dev e prd | ~US$ 468/mês | Custo da calculadora | Dev e prd na mesma rede; só funciona na mesma conta; mudança de arquitetura (nova ADR) e código mais complexo |

**Recomendação:** opção A. Atualizar a estimativa na calculadora e subir o orçamento para ~US$ 530/mês **quando a produção for provisionada**. Até lá, só o dev existe, e o gasto real (~US$ 100 a 150/mês) fica abaixo dos US$ 470 atuais. Decisão a confirmar entre Erika e Wesley (PEND-021).

## Orçamento configurado

- `valor_mensal_usd = 470` (estimativa de US$ 468,02 arredondada).
- Alertas por e-mail (Erika e Wesley) em 50%, 80% e 100% do **gasto real** e em 100% da **previsão** do mês.
- Enquanto só o ambiente dev existir, o gasto real fica bem abaixo do orçamento (cerca de US$ 100 a 150/mês, porque os custos fixos de rede do dev estão na D1).
- Se a divergência D1 for aceita, o orçamento deve subir para **~US$ 530/mês**.
