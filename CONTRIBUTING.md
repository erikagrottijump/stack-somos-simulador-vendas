# Regras e fluxo de trabalho

Este repositório é mantido em conjunto pela arquitetura (Erika Grotti e Wesley Anjos) e foi feito para ser **replicável e auditável**. Todos seguem as mesmas regras, e as regras verificáveis são checadas automaticamente: localmente por `python3 scripts/verificar_repositorio.py` e no GitHub em todo PR.

> Princípio: **nenhuma mudança sem rastro.** Toda alteração responde "por quê?" com um link (ADR, pendência ou item de backlog).

## As regras

| # | Regra | Como é verificada |
|---|---|---|
| **R1** | **Decisão antes de código.** Mudança que altera arquitetura, custo, segurança, operação ou contrato exige ADR (nova ou que substitui outra) no mesmo PR. | Revisão do PR |
| **R2** | **White label.** `infra/` não contém nenhum dado de cliente (conta, prefixo, nome, domínio, e-mail, CIDR). Dado de cliente fica só em `implantacoes/`. Variáveis de cliente não têm valor padrão. | `verificar_repositorio.py` |
| **R3** | **Sem segredos e sem estado no Git.** Segredos ficam no Secrets Manager; o código guarda só ARNs. Nunca versionar `*.tfstate`, `*.tfplan`, chaves ou `.env`. | `verificar_repositorio.py` + `.gitignore` |
| **R4** | **Nada implícito.** Valor ainda não decidido é escrito como `"PEND-NNN"` e registrado em [docs/pendencias.md](docs/pendencias.md), com responsável e fonte da resposta. Nunca supor um valor em silêncio. | `verificar_repositorio.py` + `prontidao.py` |
| **R5** | **ADR aceita não se edita no mérito.** Mudou a decisão? Nova ADR que a substitui, e a antiga recebe nota no status. Toda ADR está no [índice](docs/adr/README.md). | `verificar_repositorio.py` (índice) + revisão |
| **R6** | **Contratos explícitos.** Módulos, arquivo de ambiente e aplicação seguem seus [contratos](docs/contratos/README.md). Quebra de contrato (remover/renomear output, mudar tipo, nova variável obrigatória) é marcada **[CONTRATO]** no CHANGELOG. | `verificar_repositorio.py` (seções e descriptions) + revisão |
| **R7** | **Tags em todo recurso.** `Projeto`, `Cliente`, `Responsavel` + automáticas, inclusive em recursos criados implicitamente pela AWS ([ADR-0009](docs/adr/0009-politica-de-tags-obrigatorias.md)). | `verificar_tags.py` (no plan) + `auditar_tags.py` (na conta) |
| **R8** | **Qualidade do código.** `terraform fmt` e `validate` em todas as raízes; `for_each` com chaves conhecidas no plan; versões de provider fixadas e `.terraform.lock.hcl` versionado. | `verificar_repositorio.py` |
| **R9** | **Provisionamento controlado.** Nada é aplicado sem: (1) prontidão sem bloqueantes, (2) plano salvo (`plan -out`) com tags aprovadas, (3) plano revisado pelas duas pessoas da arquitetura. `scripts/tf.sh apply` só aceita plano salvo. | `scripts/tf.sh` + revisão |
| **R10** | **Um arquivo por ambiente.** Toda configuração de um ambiente fica em `implantacoes/<cliente>/<ambiente>.tfvars` ([ADR-0010](docs/adr/0010-arquivo-unico-por-ambiente.md)). Ambientes na mesma conta mantêm as seções 1 a 3 iguais. | Estrutura + revisão |
| **R11** | **Revisão cruzada.** `main` é protegida e só recebe PR aprovado pela outra pessoa da arquitetura. Ninguém aprova o próprio PR. Commits com a identidade de quem os faz. | Proteção de branch no GitHub |

## Fluxo de trabalho

```
branch a partir da main → mudança + documentação → verificar_repositorio.py → PR (template) → revisão cruzada → merge
```

- **Branches:** `feat/<assunto>`, `fix/<assunto>`, `docs/<assunto>`, `chore/<assunto>`, `amb/<cliente>-<ambiente>` (mudança só em arquivo de ambiente).
- **Commits:** [Conventional Commits](https://www.conventionalcommits.org/pt-br/) em português, com rastreabilidade no rodapé:
  ```
  feat(rede): adiciona endpoints de interface para o ECR

  Refs: ADR-0012, PEND-011
  ```
  Tipos: `feat`, `fix`, `docs`, `refactor`, `chore`, `ci`.
  Escopos: `bootstrap`, `conta`, `aplicacao`, `rede`, `certificado`, `alb`, `computacao`, `banco-dados`, `s3-bucket`, `ecr`, `segredos`, `cicd`, `observabilidade`, `implantacoes`, `scripts`, `docs`, `adr`.
- **PR:** use o [template](.github/pull_request_template.md). Ele traz o checklist das regras.

## Receitas

### Criar um ambiente novo (mesmo cliente ou cliente novo)
1. `cp implantacoes/_modelo/ambiente.tfvars implantacoes/<cliente>/<ambiente>.tfvars`
2. Preencher seguindo o [contrato do arquivo de ambiente](docs/contratos/contrato-arquivo-ambiente.md). O que não estiver decidido vira `"PEND-NNN"` (R4).
3. `python3 scripts/prontidao.py implantacoes/<cliente>/<ambiente>.tfvars`
4. PR com a saída da prontidão.

### Provisionar (R9)
Seguir o [runbook](docs/operacao/runbook-implantacao.md): `prontidao` → `plan -out` (tags aprovadas) → revisão conjunta → `apply` do plano salvo → `auditar_tags.py`.

### Registrar uma decisão
1. Copiar [docs/adr/0000-template.md](docs/adr/0000-template.md) para o próximo número livre.
2. Status `Proposta` até a revisão; `Aceita` após aprovação no PR.
3. Adicionar ao [índice](docs/adr/README.md) (R5). Se substituir outra ADR, anotar no status da antiga.

### Registrar ou resolver uma pendência
- **Nova:** linha em [docs/pendencias.md](docs/pendencias.md) com ID sequencial, impacto, responsável, fonte e status `Aberta`.
- **Resolvida:** status `Resolvida`, data e onde foi resolvida (ADR/PR) em "Resolução". **Nunca apagar a linha.** Trocar o `"PEND-NNN"` pelo valor real no arquivo de ambiente.

### Criar ou alterar um módulo
1. Arquivos: `versions.tf` (`aws >= 6.0`), `variables.tf`, `main.tf`, `outputs.tf`, `README.md`.
2. README com as seções do [contrato de módulos](docs/contratos/contrato-modulos.md): Responsabilidade, Rastreabilidade e Garantias (obrigatórias) e Atenção (quando houver).
3. Toda `variable` e `output` com `description`; nada de dado de cliente (R2).
4. Recurso que a AWS cria implicitamente (log group, segredo, ENI...) precisa receber as tags (R7).
5. Testar com `plan -out` em um ambiente e confirmar `verificar_tags.py` APROVADO.

## Checagem local antes do PR

```bash
python3 scripts/verificar_repositorio.py          # regras R2, R3, R4, R5, R6, R8, scripts e links
python3 scripts/prontidao.py <arquivo-do-ambiente> # se mudou um arquivo de ambiente
```
