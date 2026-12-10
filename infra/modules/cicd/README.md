# Módulo `cicd`

## Responsabilidade
Destino da entrega da aplicação feita pelo **GitHub Actions** ([ADR-0013](../../../docs/adr/0013-arquitetura-de-referencia-v4.md)): role IAM assumida pelo workflow via OIDC e **CodeDeploy** (in-place no Auto Scaling Group, atrás do ALB).
**Não cria:** o provedor OIDC do GitHub (um por conta, na stack [`baseline-conta`](../../stacks/baseline-conta/)), o workflow, o appspec e os scripts de deploy, que ficam no repositório da aplicação (modelos em [templates/aplicacao](../../../templates/aplicacao/)), nem os environments do GitHub (configurados no GitHub, ver runbook).

## Rastreabilidade
Diagrama v4.0: "GitHub Actions · Build, testes, imagem e publicação", "AWS CodeDeploy · Implantação gradual nas 2 zonas". [ADR-0013](../../../docs/adr/0013-arquitetura-de-referencia-v4.md). PEND-002 (repositório), PEND-025 (Veracode), PEND-010 (runtime).

## Garantias
- **Sem chaves de acesso:** o workflow assume a role por OIDC, com sessão de até 1 hora.
- A role só aceita tokens com `aud = sts.amazonaws.com` e `sub = repo:<repositorio>:environment:<environment>`: outro repositório, outro environment ou um job sem environment não a assumem.
- Menor privilégio: push no repositório ECR do ambiente, gravação só em `<bucket_artefatos>/<prefixo_revisoes>/` e deploy só no deployment group do ambiente.
- Rollback automático do CodeDeploy em falha.
- Deploy com controle de tráfego: a instância sai do target group durante a atualização.
- Instâncias novas do ASG recebem a última revisão (`outdated_instances_strategy = UPDATE`).
- Role do CodeDeploy com `aws:SourceAccount` na confiança.

## Atenção
- **Aprovação manual e branch** não são do Terraform: ficam no environment do GitHub (*Required reviewers* e *Deployment branches*). Sem essa configuração, qualquer branch que use o environment implanta.
- O provedor OIDC precisa existir na conta antes desta stack (stack `conta`, `governanca_conta.criar_provedor_oidc_github`).
- **Não expire a revisão em uso:** instâncias novas do ASG baixam a última revisão implantada do bucket de artefatos, e a imagem dela do ECR (protegida pela tag `implantado-*`). Se uma delas for apagada, o deploy nessas instâncias falha e o ASG as substitui em loop.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
