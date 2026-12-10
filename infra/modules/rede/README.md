# Módulo `rede`

## Responsabilidade
VPC em 3 camadas (pública, aplicação e dados) distribuídas em 2 ou 3 AZs. Inclui Internet Gateway, NAT Gateway, endpoint gateway de S3 e VPC Flow Logs.
**Não cria:** conectividade híbrida (VPN, Transit Gateway; PEND-005), endpoints de interface nem NACLs customizadas.

## Rastreabilidade
Diagrama v4.0: VPC em 2 zonas, sub-redes pública, de aplicação e de dados, e NAT Gateway por zona no prd ([ADR-0013](../../../docs/adr/0013-arquitetura-de-referencia-v4.md)). PEND-004 (CIDR), PEND-011 (saída para internet). [ADR-0008](../../../docs/adr/0008-baseline-de-governanca-da-conta.md) (flow logs).

## Plano de endereçamento
A VPC é dividida em 16 blocos iguais (`cidrsubnet(cidr, 4, n)`):

| Blocos | Camada | Rota padrão |
|---|---|---|
| 0–3 | pública (ALB, NAT) | Internet Gateway |
| 4–7 | aplicação (EC2) | NAT Gateway (ou nenhuma) |
| 8–11 | dados (RDS) | **nenhuma** (isolada) |
| 12–15 | reserva | — |

Com uma VPC /16, cada subnet tem /20 (4.091 IPs úteis). Com /22, cada subnet tem /26 (59 IPs úteis).

## Garantias
- O security group padrão da VPC fica **sem regras**.
- Route table principal e NACL padrão (criadas pela AWS com a VPC) são adotadas para receber as tags obrigatórias. A NACL mantém as regras padrão (tudo liberado).
- A camada de dados não tem rota para a internet.
- Subnets públicas não atribuem IP público automaticamente.
- O tráfego para o S3 sai pelo endpoint gateway, sem custo de NAT.
- `nat_gateway_modo = "unico"` é o padrão de custo; `"por_az"` remove o ponto único de falha da saída.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
