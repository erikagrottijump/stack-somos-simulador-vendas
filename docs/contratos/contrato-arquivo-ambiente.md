# Contrato do arquivo de ambiente

O arquivo `implantacoes/<cliente>/<ambiente>.tfvars` é a **única interface de configuração** do produto ([ADR-0010](../adr/0010-arquivo-unico-por-ambiente.md)). Este documento define todos os campos: tipo, obrigatoriedade, padrão e quem decide o valor.

Ponto de partida: [implantacoes/_modelo/ambiente.tfvars](../../implantacoes/_modelo/ambiente.tfvars).

## Regras do arquivo

1. **Um arquivo por ambiente.** Nada fora dele é editado para provisionar.
2. **Sem segredos.** Senhas, tokens e client secrets ficam no Secrets Manager; o arquivo guarda só o ARN.
3. **Valor indefinido = `"PEND-NNN"`**, registrado em [pendencias.md](../pendencias.md). Comentário com `BLOQUEANTE PEND-NNN` marca um bloco ainda ausente. Comentário `# PEND-NNN` marca um valor provisório.
4. `conta_aws_id`, `regiao`, `prefixo` e `ambiente` são **texto simples** (`chave = "valor"`), porque `scripts/tf.sh` os lê para derivar o estado.
5. Ambientes na **mesma conta** mantêm as seções 1 a 3 idênticas.
6. Toda mudança no arquivo entra por PR, com a saída de `python3 scripts/prontidao.py <arquivo>`.

Legenda: **Obr.** = obrigatório · **Stack** = `B` bootstrap, `C` conta, `A` aplicacao.

## 1. Conta e identificação

| Campo | Tipo | Obr. | Padrão | Stack | Regra | Quem decide |
|---|---|---|---|---|---|---|
| `conta_aws_id` | texto (12 dígitos) | Sim | — | B C A | O provider recusa qualquer outra conta | Arquitetura |
| `regiao` | texto | Sim | — | B C A | Região AWS | Arquitetura |
| `prefixo` | texto, 2–16 chars `[a-z][a-z0-9-]` | Sim | — | B C A | Entra no nome de todos os recursos. **Não muda após o bootstrap** | Arquitetura |

## 2. Tags ([ADR-0009](../adr/0009-politica-de-tags-obrigatorias.md), [ADR-0011](../adr/0011-revisao-das-tags-obrigatorias.md))

| Campo | Tipo | Obr. | Padrão | Stack | Regra | Quem decide |
|---|---|---|---|---|---|---|
| `tags` | mapa texto→texto | Sim | — | B C A | Contém todas as chaves de `tags_obrigatorias`; nenhum valor vazio ou `PEND-` | Arquitetura + cliente |
| `tags.Projeto` | texto | Sim | — | | Nome do projeto | |
| `tags.Cliente` | texto | Sim | — | | Identificador do cliente | |
| `tags.Responsavel` | texto | Sim | — | | Owner (e-mail) | |
| `tags_obrigatorias` | lista de texto | Não | `["Projeto","Cliente","Responsavel"]` | B C A | Mínimo 3 chaves; permite o padrão corporativo do cliente | Arquitetura |

`Ambiente`, `GerenciadoPor` e `Stack` são aplicadas automaticamente. Não preencha.

## 3. Governança da conta (`governanca_conta`, [ADR-0008](../adr/0008-baseline-de-governanca-da-conta.md))

| Campo | Tipo | Obr. | Padrão | Stack | Regra |
|---|---|---|---|---|---|
| `orcamento.valor_mensal_usd` | número | Sim | — | C | > 0; base na estimativa de custos |
| `orcamento.emails` | lista de e-mails | Sim | — | C | Ao menos 1 e-mail válido |
| `orcamento.percentuais_alerta` | lista de números | Não | `[50, 80, 100]` | C | Alertas de gasto real; a previsão de 100% é sempre enviada |
| `cloudtrail.habilitar` | bool | Não | `true` | C | `false` só se a organização já tiver trilha na conta |
| `cloudtrail.retencao_dias` | número | Não | `365` | C | |
| `habilitar_guardduty` | bool | Não | `false` | C | Custo variável, fora do diagrama |
| `criar_provedor_oidc_github` | bool | Não | `true` | C | Provedor OIDC do GitHub Actions ([ADR-0013](../adr/0013-arquitetura-de-referencia-v4.md)). `false` se a conta já o tiver; a stack `aplicacao` exige que exista |
| `datadog` | `{external_id, conta_datadog}` | Não | `null` | C | Integração AWS do Datadog: role só de leitura de métricas. `external_id` vem do Datadog; `conta_datadog` padrão `464622532012` (sites comerciais) |

## 4. Ambiente

| Campo | Tipo | Obr. | Padrão | Regra |
|---|---|---|---|---|
| `ambiente` | texto, 2–8 chars `[a-z][a-z0-9]` | Sim | — | Ex.: `dev`, `hml`, `prd` |
| `protecao_exclusao` | bool | Não | `true` | Protege o ALB contra exclusão |

### `rede`
| Campo | Tipo | Obr. | Padrão | Regra |
|---|---|---|---|---|
| `cidr_vpc` | CIDR IPv4 /16 a /22 | Sim | — | Sem sobreposição com redes conectadas |
| `quantidade_azs` | 2 ou 3 | Não | `2` | |
| `nat_gateway_modo` | `unico` \| `por_az` \| `nenhum` | Não | `unico` | `por_az` dá alta disponibilidade à saída, com custo maior |
| `flow_logs.tipo_trafego` | `ALL` \| `ACCEPT` \| `REJECT` | Não | `ALL` | |
| `flow_logs.retencao_dias` | número | Não | `30` | |

### `dominio`
| Campo | Tipo | Obr. | Regra |
|---|---|---|---|
| `nome` | FQDN | Sim | Endereço da aplicação |
| `zona_route53_id` | ID de zona (`Z...`) | Um dos dois | Zona nesta conta: o certificado e o registro DNS são criados |
| `certificado_arn_existente` | ARN ACM | Um dos dois | Domínio externo: o CNAME para o ALB é criado fora do Terraform |

### `acesso`
| Campo | Tipo | Obr. | Padrão | Regra |
|---|---|---|---|---|
| `cidrs_permitidos` | lista de CIDR | Não | `["0.0.0.0/0"]` | Restringir a faixas corporativas quando possível |
| `oidc` | objeto | Sim\* | — | IdP corporativo: `emissor`, `endpoint_autorizacao`, `endpoint_token`, `endpoint_userinfo`, `client_id`, `client_secret_arn` (+ `escopo`, `tempo_sessao_segundos`) |
| `permitir_sem_autenticacao` | bool | Não | `false` | \*Só com `true` explícito o `oidc` pode ficar ausente |
| `waf` | objeto | Não | ligado, `bloquear` | AWS WAF no ALB ([ADR-0013](../adr/0013-arquitetura-de-referencia-v4.md), [módulo](../../infra/modules/waf/)): `habilitar` (`true`), `modo` (`bloquear` \| `contar`), `limite_requisicoes_ip` (`10000` em 5 min), `regras_em_contagem` (`["SizeRestrictions_BODY"]`) |

### `aplicacao` ([contrato da aplicação](contrato-aplicacao.md))
| Campo | Tipo | Padrão | Regra |
|---|---|---|---|
| `porta` | número | `8080` | Porta HTTP do contêiner |
| `caminho_health_check` | texto | `/health` | Sem autenticação |
| `segredos` | conjunto de nomes | `[]` | Criados vazios em `<prefixo>/<ambiente>/<nome>` |
| `variaveis_extras` | mapa texto→texto | `{}` | Variáveis não secretas para o contêiner |

### `computacao`
| Campo | Tipo | Padrão | Regra |
|---|---|---|---|
| `arquitetura` | `x86_64` \| `arm64` | `x86_64` | Igual à da imagem gerada no CI |
| `tipo_instancia` | texto | `t3.medium` | Compatível com a arquitetura |
| `ami_id` | texto | `null` (AL2023 mais recente) | Fixar em produção |
| `volume_gb` | número | `30` | |
| `minima` / `maxima` / `desejada` | número | `1` / `2` / `1` | `minima ≤ desejada ≤ maxima`. Instâncias além da mínima só sobem **sob demanda** (CPU). Valem na criação; depois, ver [runbook](../operacao/runbook-implantacao.md#alterar-a-capacidade-de-um-ambiente-existente) |
| `cpu_alvo` | número (%) | `60` | Gatilho do escalonamento |
| `tipo_verificacao_saude` | `ELB` \| `EC2` | `ELB` | `EC2` só até o primeiro deploy ([runbook](../operacao/runbook-implantacao.md#primeiro-deploy)) |
| `agendamentos` | lista de `{nome, recorrencia, minima, maxima, desejada}` | `[]` | Cron unix, fuso America/Sao_Paulo. Ex.: desligar o dev à noite |

### `banco`
| Campo | Tipo | Padrão | Regra |
|---|---|---|---|
| `versao_motor` | texto | `"17"` | Só a versão principal |
| `classe_instancia` | texto | `db.t4g.medium` | |
| `armazenamento_gb` / `armazenamento_maximo_gb` | número | `20` / `100` | Autoscaling de armazenamento até o máximo |
| `multi_az` | bool | `false` | `true` em produção ([ADR-0013](../adr/0013-arquitetura-de-referencia-v4.md)); `false` aceita o risco R1 da [ADR-0002](../adr/0002-arquitetura-enxuta-ec2-rds.md) |
| `nome_banco` | texto | `aplicacao` | |
| `versao_senha` | número | `1` | Incrementar troca a senha do banco ([ADR-0012](../adr/0012-senha-fixa-do-banco-fora-do-estado.md), [runbook](../operacao/runbook-implantacao.md#trocar-a-senha-do-banco)) |
| `retencao_backup_dias` | 1–35 | `7` | |
| `protecao_exclusao` | bool | `true` | |
| `agenda` | `{iniciar, parar, fuso}` | `null` | Cron do EventBridge (`cron(0 8 ? * MON-FRI *)`). Só para ambientes não produtivos |

### `armazenamento`
| Campo | Padrão | Regra |
|---|---|---|
| `dias_expirar_versoes_documentos` | `90` | Versões antigas no bucket de documentos |
| `dias_retencao_logs_alb` | `90` | |
| `dias_retencao_artefatos` | `null` (nunca expira) | Artefatos de CI/CD. Se definido, um período sem deploy maior que o prazo apaga a revisão em uso, e instâncias novas falham |

### `cicd`
| Campo | Tipo | Obr. | Padrão | Regra |
|---|---|---|---|---|
| `repositorio` | texto | Sim | — | Repositório da **aplicação** no GitHub: `organizacao/repositorio` ([ADR-0013](../adr/0013-arquitetura-de-referencia-v4.md)) |
| `github_environment` | texto | Não | nome do ambiente | Environment do GitHub cujo job pode implantar. Branch e aprovação manual são configurados nele, no GitHub |
| `configuracao_deploy` | texto | Não | `CodeDeployDefault.OneAtATime` | |

### `observabilidade`
| Campo | Padrão | Regra |
|---|---|---|
| `emails_alarme` | `[]` | Cada e-mail precisa confirmar a inscrição no SNS |
| `retencao_logs_dias` | `30` | Log group da aplicação e logs do WAF |
| `datadog` | desligado | Agente Datadog ([ADR-0013](../adr/0013-arquitetura-de-referencia-v4.md), PEND-024): `habilitar` (`false`), `site` (`datadoghq.com`), `coletar_logs` (`false`; `true` envia os logs também ao Datadog, com custo em dobro). Ligado, cria o segredo `<prefixo>/<ambiente>/datadog` ([runbook](../operacao/runbook-implantacao.md#ligar-o-datadog)) |
