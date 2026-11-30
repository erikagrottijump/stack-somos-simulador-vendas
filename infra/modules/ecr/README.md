# Módulo `ecr`

## Responsabilidade
Repositório privado de imagens da aplicação.

## Rastreabilidade
Diagrama: "Engenharia e implantação" (Amazon ECR: imagens versionadas e rastreabilidade).

## Garantias
- Tags **imutáveis**: cada deploy aponta para uma imagem única e auditável.
- Varredura de vulnerabilidades no push (scan básico, sem custo).
- Criptografia em repouso.
- Ciclo de vida: imagens sem tag expiram em 7 dias, e são mantidas as últimas 30 imagens.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
