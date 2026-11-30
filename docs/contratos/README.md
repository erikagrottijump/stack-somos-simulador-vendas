# Contratos

Contratos são acordos entre as partes do produto. Quem depende de uma parte confia **apenas** no que está no contrato dela. Qualquer mudança em contrato é registrada com **[CONTRATO]** no [CHANGELOG](../../CHANGELOG.md) e avisada no PR (regra R6 do [CONTRIBUTING](../../CONTRIBUTING.md)).

| Contrato | Entre | Para quem |
|---|---|---|
| [contrato-arquivo-ambiente.md](contrato-arquivo-ambiente.md) | Quem configura um ambiente ↔ código Terraform | Arquitetura, quem provisiona |
| [contrato-modulos.md](contrato-modulos.md) | Módulos ↔ stacks | Quem desenvolve infraestrutura |
| [contrato-aplicacao.md](contrato-aplicacao.md) | Infraestrutura ↔ aplicação | Líder técnico, time de desenvolvimento |
