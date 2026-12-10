# Runbook de implantação

Sequência para colocar um cliente/ambiente no ar. **Todo `apply` é feito por uma pessoa da arquitetura, com o `plan` revisado** (PEND-013 define a automação futura).

Pré-requisitos: Terraform >= 1.11, AWS CLI v2, bash, Python 3 e login SSO no perfil da conta do cliente (`aws sso login --profile <perfil>`).

**Regra:** todo `apply` usa um plano salvo (`plan -out=`) aprovado pelo verificador de tags ([ADR-0009](../adr/0009-politica-de-tags-obrigatorias.md)).

```bash
export AWS_PROFILE=<perfil>
aws sts get-caller-identity   # confirme a conta antes de qualquer comando
```

## 0. Arquivo do ambiente (único arquivo editado)
1. Copie `implantacoes/_modelo/ambiente.tfvars` para `implantacoes/<cliente>/<ambiente>.tfvars`.
2. Preencha as 4 seções: conta, **tags obrigatórias** (`Projeto`, `Cliente`, `Responsavel`), governança da conta e ambiente. **O prefixo não pode mudar depois do bootstrap.**
3. Rode `python3 scripts/prontidao.py <arquivo>` e resolva tudo o que estiver em **BLOQUEANTES**. O `scripts/tf.sh ... plan` repete essa verificação e cancela o plan se houver bloqueio.

```bash
A=implantacoes/<cliente>/<ambiente>.tfvars
```

## 1. Bootstrap do estado (1 vez por conta)
```bash
scripts/tf.sh $A bootstrap init
scripts/tf.sh $A bootstrap plan -out=bootstrap.tfplan   # deve terminar em APROVADO (tags)
scripts/tf.sh $A bootstrap apply bootstrap.tfplan
```

## 2. Governança da conta (1 vez por conta)
```bash
scripts/tf.sh $A conta init
scripts/tf.sh $A conta plan -out=conta.tfplan
scripts/tf.sh $A conta apply conta.tfplan
```
Os destinatários do orçamento recebem os alertas diretamente do AWS Budgets.

## 3. Pré-requisitos manuais do ambiente
| Item | Como |
|---|---|
| Client secret do OIDC | Registrar a aplicação no IdP com redirect `https://<dominio>/oauth2/idpresponse`. Criar o segredo: `aws secretsmanager create-secret --name <prefixo>/<ambiente>/oidc --secret-string '<client-secret>' --tags Key=Projeto,Value=<...> Key=Cliente,Value=<...> Key=Responsavel,Value=<...> Key=Ambiente,Value=<ambiente> Key=GerenciadoPor,Value=manual` e informar o ARN em `acesso.oidc.client_secret_arn` |
| Domínio | Zona Route 53 nesta conta (`dominio.zona_route53_id`) **ou** certificado ACM já emitido (`dominio.certificado_arn_existente`) |

## 4. Ambiente da aplicação
```bash
scripts/tf.sh $A aplicacao init
scripts/tf.sh $A aplicacao plan -out=aplicacao.tfplan
scripts/tf.sh $A aplicacao apply aplicacao.tfplan
```

### Primeiro deploy
Sem nenhuma revisão implantada, a instância não responde ao health check. Com `tipo_verificacao_saude = "ELB"`, o ASG substituiria instâncias em loop. Por isso:
1. No **primeiro** apply do ambiente, use `computacao = { tipo_verificacao_saude = "EC2", ... }`.
2. Conclua os passos pós-apply abaixo e faça um deploy com sucesso pelo GitHub Actions.
3. Volte para `"ELB"` (ou remova a chave) e aplique de novo.

### Pós-apply
1. **GitHub Actions:** configure o environment do ambiente conforme [abaixo](#configurar-o-github-actions).
2. **Segredos da aplicação:** preencha os valores (output `segredos_aplicacao`):
   `aws secretsmanager put-secret-value --secret-id <arn> --secret-string '<json>'`
3. **Alarmes:** cada e-mail em `observabilidade.emails_alarme` precisa confirmar a inscrição do SNS.
4. **DNS externo:** se o domínio não estiver no Route 53 desta conta, crie o CNAME `<dominio>` → output `alb_dns`.
5. **Liberações de terceiros:** informe ao CRM os IPs do output `nat_ips_publicos`, se exigido.
6. Faça o deploy: push no branch do ambiente, ou *Actions → entrega → Run workflow* no repositório da aplicação.

### Configurar o GitHub Actions
Uma vez por ambiente ([ADR-0013](../adr/0013-arquitetura-de-referencia-v4.md)). Requer acesso de administrador ao repositório da aplicação.
1. Copie os arquivos de [templates/aplicacao](../../templates/aplicacao/) para o repositório da aplicação.
2. Em *Settings → Environments*, crie o environment com o nome de `github_actions.environment` (output da stack).
3. Em *Environment variables*, crie cada variável do output `github_actions` (`AWS_REGION`, `AWS_ROLE_ARN`, `ECR_REPOSITORIO`, `BUCKET_ARTEFATOS`, `PREFIXO_REVISOES`, `CODEDEPLOY_APLICACAO`, `CODEDEPLOY_GRUPO`):
   `scripts/tf.sh $A aplicacao output github_actions`
4. Em *Deployment branches*, restrinja cada environment ao seu branch: `dev` → `develop`, `hml` → `release`, `prd` → `main`. **Produção:** em *Deployment protection rules*, ligue também *Required reviewers* (aprovação manual).
5. Nenhum secret de AWS: a role é assumida por OIDC e só aceita este repositório e este environment.

## Ligar o Datadog
Requer a conta do Datadog (PEND-024). [ADR-0013](../adr/0013-arquitetura-de-referencia-v4.md).
1. **Integração AWS** (uma vez por conta): no Datadog, *Integrations → Amazon Web Services → Add AWS Account*, escolha a configuração manual com role e copie o *external ID*. No arquivo do ambiente, preencha `governanca_conta.datadog = { external_id = "..." }` e aplique a stack `conta`. Informe no Datadog a conta e o nome da role (output `datadog_role_arn`). Limite os serviços coletados aos usados (ALB, RDS, EC2, Auto Scaling, NAT, WAF) para reduzir o custo da API do CloudWatch.
2. **Agente** (por ambiente): `observabilidade.datadog = { habilitar = true, site = "<site>" }` e aplique a stack `aplicacao`. Isso cria o segredo `<prefixo>/<ambiente>/datadog`.
3. Grave a chave de API **como texto simples** (sem JSON), pelo console ou:
   `aws secretsmanager put-secret-value --secret-id <prefixo>/<ambiente>/datadog --secret-string '<chave>'`
4. Instâncias que subiram antes do passo 3 estão sem agente. Substitua-as:
   `aws autoscaling start-instance-refresh --auto-scaling-group-name <asg>`
5. Confira no Datadog (*Infrastructure → Hosts*) os hosts com as tags `env` e `service`.

## Trocar a senha do banco
A senha é fixa ([ADR-0012](../adr/0012-senha-fixa-do-banco-fora-do-estado.md)). Para trocá-la, por exemplo após um vazamento:
1. Incremente `banco.versao_senha` no arquivo do ambiente (ex.: de `1` para `2`).
2. Gere e aplique o plano. O `plan` mostra a nova versão do segredo e a alteração do RDS, **sem a senha**. O Terraform grava a senha nova no segredo e depois no RDS.
3. Novas conexões com a senha antiga passam a falhar. Se a aplicação não relê o segredo ao falhar a autenticação, reinicie as instâncias:
   `aws autoscaling start-instance-refresh --auto-scaling-group-name <asg>`
Faça em horário de pouco uso: entre o passo 2 e o 3, a aplicação pode recusar requisições.

## Passar o WAF de "contar" para "bloquear"
1. Com o ambiente em `acesso.waf.modo = "contar"`, use a aplicação normalmente (fluxos principais, uploads, importações).
2. Procure requisições que seriam bloqueadas no log group do output `waf`:
   ```
   fields @timestamp, httpRequest.uri, terminatingRuleId, nonTerminatingMatchingRules.0.ruleId
   | filter action = "COUNT" or ispresent(nonTerminatingMatchingRules.0.ruleId)
   | sort @timestamp desc
   ```
   (CloudWatch Logs Insights.)
3. Para cada falso positivo do `AWSManagedRulesCommonRuleSet`, inclua a regra em `acesso.waf.regras_em_contagem`.
4. Troque para `modo = "bloquear"` (ou remova o campo) e aplique o plano.

## Alterar a capacidade de um ambiente existente
O Terraform ignora `minima`, `maxima` e `desejada` depois que o Auto Scaling Group existe, para não desfazer os agendamentos. O `plan` **não mostra** essa mudança.
1. Altere os valores no arquivo do ambiente (PR), para o arquivo continuar refletindo a realidade.
2. **Com `agendamentos`:** altere também a capacidade nas ações agendadas e aplique. Vale a partir da próxima execução da agenda.
3. **Sem `agendamentos`:** aplique direto no grupo:
   `aws autoscaling update-auto-scaling-group --auto-scaling-group-name <prefixo>-<ambiente>-aplicacao --min-size <minima> --max-size <maxima>`

## Verificação
- **Auditoria de tags** (somente leitura): `python3 scripts/auditar_tags.py --regiao <regiao>`. Não pode haver recurso do projeto em "NÃO CONFORME".
- `https://<dominio>` redireciona para o login do IdP e, após login, carrega a aplicação.
- Alvos saudáveis no target group `<prefixo>-<ambiente>-app`.
- Logs da aplicação no log group `/<prefixo>-<ambiente>/aplicacao`.
- Nenhum alarme em estado `ALARM`.
