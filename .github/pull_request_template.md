## O que muda

<!-- Descreva a mudança em 1 a 3 frases. -->

## Por quê (rastreabilidade)

<!-- Obrigatório: ADR, pendência ou item de backlog. Ex.: ADR-0012, PEND-004 -->
Refs:

## Tipo

- [ ] Infraestrutura (`infra/`)
- [ ] Arquivo de ambiente (`implantacoes/`)
- [ ] Documentação / ADR
- [ ] Scripts / CI

## Checklist das regras ([CONTRIBUTING.md](../CONTRIBUTING.md))

- [ ] **R1** Mudança de arquitetura, custo, segurança, operação ou contrato tem ADR neste PR
- [ ] **R2** Nenhum dado de cliente em `infra/`
- [ ] **R3** Nenhum segredo, estado ou plano versionado
- [ ] **R4** Valores não decididos estão como `"PEND-NNN"` e registrados em `docs/pendencias.md`
- [ ] **R5** ADR nova está no índice; ADR substituída tem nota no status
- [ ] **R6** Quebra de contrato marcada **[CONTRATO]** no CHANGELOG; READMEs/contratos atualizados
- [ ] **R7** Recursos novos recebem as tags obrigatórias (`verificar_tags.py` APROVADO)
- [ ] **R8** `python3 scripts/verificar_repositorio.py` sem violações
- [ ] CHANGELOG atualizado em `[Não publicado]`

## Evidências

<!-- Cole o resumo do que se aplica. -->

<details><summary>Prontidão (se mudou arquivo de ambiente)</summary>

```
python3 scripts/prontidao.py implantacoes/<cliente>/<ambiente>.tfvars
```
</details>

<details><summary>Plan (se mudou infraestrutura): recursos a criar/alterar/destruir e resultado das tags</summary>

```
scripts/tf.sh implantacoes/<cliente>/<ambiente>.tfvars <stack> plan -out=<plano>
```
</details>
