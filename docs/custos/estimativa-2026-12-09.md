# Estimativa de custos: 2026-12-09 (arquitetura v4.0)

- **Status:** proposta, acompanha a [ADR-0013](../adr/0013-arquitetura-de-referencia-v4.md). Enquanto a ADR não for aceita, vale a [estimativa de 2026-11-30](estimativa-2026-11-30.md).
- **Base:** preços On-Demand de us-east-1, sem custo inicial, a partir dos valores unitários da [estimativa de 2026-11-30](estimativa-2026-11-30.md) (AWS Pricing Calculator). Itens novos (WAF, segundo NAT, Multi-AZ, ambiente hml) calculados pelos preços públicos e **ainda não conferidos na calculadora**.
- **Total estimado:** **~US$ 982/mês** (~US$ 11.785 em 12 meses) com os 3 ambientes. Alternativa com 2× `m7i.large` na produção: **~US$ 820/mês**.
- **Fora da estimativa:** licenças de GitHub (incluindo minutos do Actions), Veracode e Datadog; descontos das reservas e Savings Plans da Cogna (PEND-028).

## Por ambiente

### Produção (`prd`)

| Item | US$/mês | Configuração prevista |
|---|---:|---|
| EC2: 2× m7i.xlarge 24x7, EBS 50 GB cada | 302,34 | `computacao.minima = 2`, `desejada = 2` (1 por zona) |
| EC2: +1 m7i.xlarge até 176 h/mês (picos) | 36,44 | `maxima = 3` ou mais; teto, sem pico o custo é zero |
| ALB e 2 IPs públicos | 24,31 | módulo `alb` |
| Route 53: 1 zona hospedada | 0,90 | `dominio.zona_route53_id` (PEND-007) |
| VPC: 2 NAT Gateways (1 por zona), 10 GB/mês cada | 73,90 | `rede.nat_gateway_modo = "por_az"` |
| RDS: db.m7g.large **Multi-AZ**, 100 GB gp3 | 268,28 | `banco.multi_az = true` (instância e armazenamento em dobro) |
| S3: 500 GB, 500 mil PUT, 5 mi GET | 16,00 | bucket de documentos |
| ECR: 20 GB | 2,00 | módulo `ecr` |
| WAF: 1 web ACL, 4 regras, ~1 mi de requisições | 9,60 | módulo `waf` (novo) |
| CodeDeploy (EC2) | 0,00 | módulo `cicd` |
| **Subtotal** | **733,77** | |

### Desenvolvimento (`dev`) e homologação (`hml`), cada um

| Item | US$/mês | Configuração prevista |
|---|---:|---|
| EC2: m7i.large 30% do mês, EBS 20 GB | 23,68 | agendamento 08h-18h em dias úteis |
| RDS: db.t4g.medium Single-AZ 30% do mês, 20 GB | 16,54 | `banco.agenda` |
| ALB e 2 IPs públicos | 24,31 | ligado 24x7 |
| NAT Gateway (com IP e 10 GB) | 36,95 | `nat_gateway_modo = "unico"`, ligado 24x7 |
| WAF: 1 web ACL, 4 regras | 9,00 | módulo `waf` |
| **Subtotal por ambiente** | **110,48** | |

### Compartilhado

| Item | US$/mês | Observação |
|---|---:|---|
| CloudWatch: logs, métricas, painéis e alarmes | 22,09 | 17,09 da estimativa anterior + ~5 do ambiente hml e dos logs do WAF |
| Secrets Manager: 12 segredos | 5,30 | 4 por ambiente: senha do banco, `crm`, OIDC e chave do Datadog |
| CloudTrail: 1 trilha de gestão | 0,00 | stack `conta` |
| **Subtotal** | **27,39** | |

## Total

| Bloco | US$/mês |
|---|---:|
| Produção | 733,77 |
| Desenvolvimento | 110,48 |
| Homologação | 110,48 |
| Compartilhado | 27,39 |
| **Total** | **982,12** |

### Alternativa: 2× m7i.large na produção

A v2 previa 1 `m7i.xlarge` (4 vCPU, 16 GiB). Com 2 instâncias fixas, 2× `m7i.large` (2 vCPU, 8 GiB cada) somam a mesma capacidade com o mesmo custo de computação da v2:

| Item | m7i.xlarge | m7i.large |
|---|---:|---:|
| 2 instâncias 24x7 com EBS 50 GB | 302,34 | 155,16 |
| 3ª instância até 176 h/mês | 36,44 | 18,70 |
| **Total da arquitetura** | **982,12** | **~817,20** |

A escolha depende do teste de carga de 300 acessos (PEND-012) e dos tipos cobertos pelas reservas da Cogna (PEND-028).

## Comparação com a estimativa de 2026-11-30

| Mudança | US$/mês |
|---|---:|
| Estimativa original (v2) | 468,02 |
| D1: ALB e NAT do dev, que a calculadora não contou (PEND-021) | +61,26 |
| 2ª EC2 fixa na produção | +151,17 |
| RDS Multi-AZ na produção | +134,14 |
| 2º NAT na produção | +36,95 |
| WAF nos 3 ambientes | +27,60 |
| Ambiente hml completo | +101,48 |
| CloudWatch e Secrets Manager adicionais | +5,80 |
| CodeBuild e CodePipeline removidos (GitHub Actions) | −4,30 |
| **Total v4.0** | **982,12** |

## Divergências e itens a acompanhar

| # | Item | Impacto estimado | Tratamento |
|---|---|---:|---|
| D1 a D4 | As mesmas da [estimativa de 2026-11-30](estimativa-2026-11-30.md#divergências-entre-a-estimativa-e-o-código), com D1 já incluída acima | — | — |
| D5 | Tráfego entre zonas (EC2 da zona B lendo o RDS primário na zona A): US$ 0,01/GB em cada sentido | baixo | acompanhar no primeiro mês |
| D6 | Integração do Datadog com a AWS lê métricas pela API do CloudWatch, cobrada por chamada | baixo a médio, depende do intervalo de coleta | limitar serviços e namespaces coletados na integração |
| D7 | Valores calculados a partir de preços públicos, não exportados da calculadora | — | refazer na AWS Pricing Calculator antes de aprovar o orçamento |

## Orçamento

- Proposta: subir `valor_mensal_usd` de 470 para **1.000** quando os 3 ambientes existirem (PEND-027). Com a alternativa `m7i.large`, **850**.
- Enquanto só o dev existir, o gasto real fica perto de US$ 110/mês, abaixo do orçamento atual.
