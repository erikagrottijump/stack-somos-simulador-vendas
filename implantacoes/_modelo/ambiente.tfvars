# =============================================================================
#  MODELO: ARQUIVO ÚNICO DE UM AMBIENTE
#  Copie para implantacoes/<cliente>/<ambiente>.tfvars e preencha todos os valores.
#
#  Este é o ÚNICO arquivo editado para provisionar este ambiente (ADR-0010).
#  Para criar outro ambiente ou cliente: copie este arquivo, ajuste os valores e rode:
#
#    python3 scripts/prontidao.py implantacoes/<cliente>/<ambiente>.tfvars        # o que falta
#    scripts/tf.sh implantacoes/<cliente>/<ambiente>.tfvars bootstrap plan -out=bootstrap.tfplan   # 1x por conta
#    scripts/tf.sh implantacoes/<cliente>/<ambiente>.tfvars conta     plan -out=conta.tfplan       # 1x por conta
#    scripts/tf.sh implantacoes/<cliente>/<ambiente>.tfvars aplicacao plan -out=dev.tfplan         # por ambiente
#
#  Regras: nenhum segredo aqui (segredos ficam no Secrets Manager). Valor ainda não
#  definido = "PEND-NNN": o plan é reprovado até ser resolvido.
# =============================================================================


# -----------------------------------------------------------------------------
# 1. CONTA E IDENTIFICAÇÃO
#    O bucket de estado é derivado daqui: <prefixo>-tfstate-<conta_aws_id>-<regiao>
# -----------------------------------------------------------------------------
conta_aws_id = "000000000000" # conta AWS dedicada
regiao       = "us-east-1"
prefixo      = "produto"      # 2-16 caracteres; NÃO muda após o bootstrap


# -----------------------------------------------------------------------------
# 2. TAGS: aplicadas a TODOS os recursos (ADR-0009)
#    Obrigatórias: Projeto, Cliente, Responsavel. Opcional: CentroDeCusto (ADR-0011).
#    Automáticas (não preencher): Ambiente, GerenciadoPor, Stack.
# -----------------------------------------------------------------------------
tags = {
  Projeto       = "nome-do-projeto"
  Cliente       = "nome-do-cliente"
  Responsavel   = "time@exemplo.com.br"
  Repositorio   = "nome-do-repositorio"
}

# Opcional: chaves exigidas no padrão corporativo do cliente (ex.: Project, CostCenter, Owner).
# tags_obrigatorias = ["Projeto", "Cliente", "Responsavel"]


# -----------------------------------------------------------------------------
# 3. GOVERNANÇA DA CONTA (stack "conta", aplicada 1x por conta, ADR-0008)
#    Se vários ambientes compartilham a conta, mantenha este bloco igual em todos.
# -----------------------------------------------------------------------------
governanca_conta = {
  orcamento = {
    valor_mensal_usd = 100
    emails           = ["time@exemplo.com.br"]
  }
  cloudtrail = {
    habilitar     = true # false se a organização já tiver trilha cobrindo a conta
    retencao_dias = 365
  }
  habilitar_guardduty = false
  # datadog = { external_id = "..." } # integração AWS do Datadog
}


# -----------------------------------------------------------------------------
# 4. AMBIENTE (stack "aplicacao")
# -----------------------------------------------------------------------------
ambiente = "dev"

rede = {
  cidr_vpc         = "10.0.0.0/20" # sem sobreposição com redes conectadas
  quantidade_azs   = 2
  nat_gateway_modo = "unico" # "por_az" para alta disponibilidade da saída
}

dominio = {
  nome            = "dev.simulador.exemplo.com.br"
  zona_route53_id = "Z0000000000000000000" # ou troque por: certificado_arn_existente = "arn:aws:acm:..."
}

acesso = {
  cidrs_permitidos = ["0.0.0.0/0"]
  # IdP corporativo (obrigatório, salvo permitir_sem_autenticacao = true):
  # oidc = {
  #   emissor              = "https://..."
  #   endpoint_autorizacao = "https://..."
  #   endpoint_token       = "https://..."
  #   endpoint_userinfo    = "https://..."
  #   client_id            = "..."
  #   client_secret_arn    = "arn:aws:secretsmanager:..." # criado conforme runbook
  # }
  # AWS WAF no ALB, ligado e bloqueando por padrão. Para só registrar: waf = { modo = "contar" }
}

aplicacao = {
  porta                = 8080
  caminho_health_check = "/health"
  segredos             = ["crm"] # valores definidos fora do Terraform
}

computacao = {
  arquitetura    = "x86_64"
  tipo_instancia = "t3.medium"
  minima         = 1
  maxima         = 2
  desejada       = 1
  # agendamentos = [                 # opcional: capacidade por horário (cron unix, fuso America/Sao_Paulo)
  #   { nome = "liga", recorrencia = "0 8 * * 1-5", minima = 1, maxima = 1, desejada = 1 },
  #   { nome = "desliga", recorrencia = "0 18 * * 1-5", minima = 0, maxima = 0, desejada = 0 },
  # ]
}

banco = {
  classe_instancia     = "db.t4g.medium"
  multi_az             = false
  retencao_backup_dias = 7
  # agenda = {                       # opcional: desliga o banco fora do horário (não produtivo)
  #   iniciar = "cron(50 7 ? * MON-FRI *)"
  #   parar   = "cron(10 18 ? * MON-FRI *)"
  # }
}

# Entrega pelo GitHub Actions: branch, aprovação e variáveis ficam no environment do GitHub.
cicd = {
  repositorio = "organizacao/repositorio" # repositório da APLICAÇÃO
  # github_environment = "dev"            # padrão: o nome do ambiente
}

observabilidade = {
  emails_alarme = ["time@exemplo.com.br"]
  # datadog = { habilitar = true, site = "datadoghq.com", coletar_logs = false }
}
