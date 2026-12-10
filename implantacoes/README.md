# Implantações

**Um arquivo por ambiente** ([ADR-0010](../docs/adr/0010-arquivo-unico-por-ambiente.md)). É o único arquivo editado para provisionar.

```
implantacoes/
├── _modelo/ambiente.tfvars   ← copie este arquivo para criar qualquer ambiente novo
└── somos/
    ├── dev.tfvars            ← SOMOS, desenvolvimento
    ├── hml.tfvars            ← SOMOS, homologação
    └── prd.tfvars            ← SOMOS, produção
```

## O que fica no arquivo

| Seção | Conteúdo | Usado pelas stacks |
|---|---|---|
| 1. Conta e identificação | `conta_aws_id`, `regiao`, `prefixo` | todas |
| 2. Tags | `Projeto`, `Cliente`, `Responsavel` (+ opcionais, ex.: `CentroDeCusto`) | todas |
| 3. Governança da conta | orçamento, CloudTrail, GuardDuty | conta |
| 4. Ambiente | rede, domínio, acesso, aplicação, computação, banco, CI/CD, alarmes | aplicacao |

Derivado automaticamente por `scripts/tf.sh` (não editar): bucket e chaves de estado, diretórios de trabalho.

## O que falta antes de provisionar

```bash
python3 scripts/prontidao.py implantacoes/somos/dev.tfvars             # todas as stacks
python3 scripts/prontidao.py implantacoes/somos/dev.tfvars aplicacao   # só uma stack
```
Lista as pendências **BLOQUEANTES** (impedem o plan) e **PROVISÓRIAS** (valor em uso, a confirmar), com linha e responsável. O `scripts/tf.sh ... plan` executa essa verificação antes de tudo.

## Novo ambiente ou cliente

```bash
cp implantacoes/_modelo/ambiente.tfvars implantacoes/<cliente>/<ambiente>.tfvars
# edite o arquivo
export AWS_PROFILE=<perfil-da-conta>
A=implantacoes/<cliente>/<ambiente>.tfvars
scripts/tf.sh $A bootstrap init && scripts/tf.sh $A bootstrap plan -out=bootstrap.tfplan   # 1x por conta
scripts/tf.sh $A conta     init && scripts/tf.sh $A conta     plan -out=conta.tfplan       # 1x por conta
scripts/tf.sh $A aplicacao init && scripts/tf.sh $A aplicacao plan -out=aplicacao.tfplan   # por ambiente
# após revisar cada plano: scripts/tf.sh $A <stack> apply <plano>
```

## Regras
- **Nunca** coloque segredos aqui. Segredos ficam no Secrets Manager ([runbook](../docs/operacao/runbook-implantacao.md)).
- Valor ainda indefinido = `"PEND-NNN"` (registrado em [pendências](../docs/pendencias.md)). As validações reprovam o `plan` até a pendência ser resolvida.
- `conta_aws_id`, `regiao`, `prefixo` e `ambiente` devem ser texto simples (`chave = "valor"`).
- Vários ambientes na mesma conta: mantenha a seção 3 igual em todos.

| Arquivo | Conta | Situação |
|---|---|---|
| [somos/dev.tfvars](somos/dev.tfvars) | 314448366971 | bootstrap e conta **prontos**; aplicacao bloqueada por PEND-002, 004, 006, 007 |
| [somos/hml.tfvars](somos/hml.tfvars) | 314448366971 (provisório, PEND-026) | bootstrap e conta: os do dev; aplicacao bloqueada pelas mesmas pendências do dev |
| [somos/prd.tfvars](somos/prd.tfvars) | PEND-015 | bloqueado: conta de produção indefinida (PEND-015), além das pendências do dev |
