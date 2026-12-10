# Módulo `computacao`

## Responsabilidade
EC2 em Auto Scaling Group (Amazon Linux 2023 + Docker + agente CodeDeploy + agente Datadog opcional) que roda a aplicação em contêiner: frontend, APIs e motor de cálculo.
Inclui launch template, role IAM, security group, escalonamento por CPU e agendamentos de capacidade.
**Não cria:** a imagem da aplicação, o deploy (módulo `cicd`) nem par de chaves SSH.

## Rastreabilidade
Diagrama v4.0: "Amazon EC2" e "Auto Scaling group" (mínimo de 2 instâncias, 1 por zona, no prd) e "Datadog" (agente nas EC2). [ADR-0013](../../../docs/adr/0013-arquitetura-de-referencia-v4.md). PEND-010 (runtime), PEND-012 (dimensionamento), PEND-024 (Datadog).

## Garantias
- **Sem SSH:** acesso administrativo apenas por SSM Session Manager.
- IMDSv2 obrigatório; volume raiz gp3 criptografado.
- Entrada somente do security group do ALB, na porta da aplicação.
- Role IAM com menor privilégio:
  - ECR: pull do repositório da aplicação;
  - CloudWatch Logs: escrita no log group da aplicação;
  - S3: bucket de documentos e leitura de revisões no bucket de artefatos;
  - Secrets Manager: leitura apenas dos segredos listados.
- **Datadog** (opcional, `datadog`, [ADR-0013](../../../docs/adr/0013-arquitetura-de-referencia-v4.md)): o agente é instalado no boot com a chave lida do segredo informado, sem gravá-la no script nem no log. Segredo sem valor: a instância sobe sem o agente. Tags `env`, `service` e `ambiente`; com `coletar_logs`, também os logs dos contêineres (depende do *dual logging* do Docker, padrão desde a versão 20.10).
- Todas as tags do provider propagam para instâncias, volumes e interfaces de rede.
- Mudanças no launch template disparam instance refresh que sobe a instância nova antes de encerrar a antiga (100% a 200% de capacidade saudável).

## Contrato com a aplicação
Gera `/etc/aplicacao/ambiente.env` com as variáveis do [contrato da aplicação](../../../docs/contratos/contrato-aplicacao.md).

## Atenção
- **Primeiro deploy:** sem uma revisão implantada, o health check do ALB falha e, com `tipo_verificacao_saude = "ELB"`, o ASG substitui instâncias em loop. Siga o [runbook](../../../docs/operacao/runbook-implantacao.md#primeiro-deploy).
- Sem `ami_id`, cada AMI nova publicada pela AWS altera o launch template no próximo `apply`. Em produção, fixe `ami_id`.
- **Instance refresh sem indisponibilidade:** use `capacidade.maxima` maior que `desejada`. A documentação da AWS não garante que a instância extra possa ultrapassar o máximo do grupo.
- **Capacidade só vale na criação:** o Terraform ignora mudanças em `capacidade` depois que o grupo existe, para não desfazer os agendamentos. Para alterar um grupo existente, siga o [runbook](../../../docs/operacao/runbook-implantacao.md#alterar-a-capacidade-de-um-ambiente-existente). Mudanças em `agendamentos` continuam sendo aplicadas e valem a partir da próxima execução da agenda.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
