# Módulo `cicd`

## Responsabilidade
Pipeline de entrega da aplicação: **CodePipeline V2** (origem Git via CodeConnections) → **CodeBuild** (imagem Docker no ECR) → aprovação manual opcional → **CodeDeploy** (in-place no Auto Scaling Group, atrás do ALB).
**Não cria:** buildspec, appspec e scripts de deploy, que ficam no repositório da aplicação. Modelos em [templates/aplicacao](../../../templates/aplicacao/).

## Rastreabilidade
Diagrama: "Engenharia e implantação" (CodePipeline, CodeBuild, ECR, CodeDeploy). PEND-002 (provedor Git), PEND-010 (runtime).

## Garantias
- Roles separadas por serviço, com menor privilégio e `aws:SourceAccount` na confiança.
- Imagem com tag imutável por build (ver buildspec modelo).
- Rollback automático do CodeDeploy em falha.
- Deploy com controle de tráfego: a instância sai do target group durante a atualização.
- Instâncias novas do ASG recebem a última revisão (`outdated_instances_strategy = UPDATE`).

## Atenção
- **Conexão com o repositório:** quando criada pelo módulo, fica `PENDING` até alguém autorizar no console (Developer Tools → Settings → Connections). Ver runbook.
- Com 1 instância e `CodeDeployDefault.OneAtATime`, o deploy causa **indisponibilidade breve** (risco R4 da ADR-0002).
- **Não expire a revisão em uso:** instâncias novas do ASG baixam a última revisão implantada do bucket de artefatos. Se ela for apagada, o deploy nessas instâncias falha e o ASG as substitui em loop.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
