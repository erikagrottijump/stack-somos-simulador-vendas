# Módulo `ecr`

## Responsabilidade
Repositório privado de imagens da aplicação.

## Rastreabilidade
Diagrama: "Engenharia e implantação" (Amazon ECR: imagens versionadas e rastreabilidade).

## Garantias
- Tags **imutáveis**: cada deploy aponta para uma imagem única e auditável.
- Varredura de vulnerabilidades no push (scan básico, sem custo).
- Criptografia em repouso.
- Ciclo de vida: imagens sem tag expiram em 7 dias; são mantidas as últimas 10 imagens implantadas (tag `implantado-*`, aplicada pelo workflow de entrega) e, entre as demais, as últimas 30.
- **A imagem em uso nunca expira** pela contagem geral: ela tem a tag `implantado-*` ([ADR-0013](../../../docs/adr/0013-arquitetura-de-referencia-v4.md)).

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
