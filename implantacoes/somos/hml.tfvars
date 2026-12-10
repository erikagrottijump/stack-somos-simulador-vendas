# =============================================================================
#  ARQUIVO ÚNICO DO AMBIENTE: SOMOS / hml (homologação)
#
#  Este é o ÚNICO arquivo editado para provisionar este ambiente (ADR-0010).
#  Ambiente separado do dev (ADR-0013). Mesmo dimensionamento do dev, com o WAF bloqueando
#  como em produção. Dimensionamento: docs/custos/estimativa-2026-12-09.md
#
#    A=implantacoes/somos/hml.tfvars
#    python3 scripts/prontidao.py $A                            # o que falta antes de provisionar
#    scripts/tf.sh $A aplicacao plan -out=aplicacao.tfplan       # bootstrap e conta: já feitos pelo dev, se for a mesma conta
#
#  Marcações (lidas por scripts/prontidao.py, detalhes em docs/pendencias.md):
#    "PEND-NNN" como valor, ou comentário BLOQUEANTE  -> impede o plan
#    # PEND-NNN em comentário                          -> valor provisório, decisão a confirmar
#  Nenhum segredo neste arquivo (segredos ficam no Secrets Manager).
# =============================================================================


# -----------------------------------------------------------------------------
# 1. CONTA E IDENTIFICAÇÃO
#    O bucket de estado é derivado daqui: <prefixo>-tfstate-<conta_aws_id>-<regiao>
# -----------------------------------------------------------------------------
conta_aws_id = "314448366971" # PEND-026: provisório, mesma conta do dev (ADR-0006)
regiao       = "us-east-1"    # ADR-0002
prefixo      = "simvendas"    # PEND-003: valor proposto; NÃO muda após o bootstrap


# -----------------------------------------------------------------------------
# 2. TAGS: aplicadas a TODOS os recursos (ADR-0009, ADR-0011)
#    Obrigatórias: Projeto, Cliente, Responsavel.
#    Automáticas (não preencher): Ambiente, GerenciadoPor, Stack.
# -----------------------------------------------------------------------------
tags = {
  Projeto     = "simulador-vendas"
  Cliente     = "somos"
  Responsavel = "erika.grotti@jumplabel.com.br" # owner
  Repositorio = "stack-somos-simulador-vendas"
}


# -----------------------------------------------------------------------------
# 3. GOVERNANÇA DA CONTA (stack "conta", aplicada 1x por conta, ADR-0008)
#    Mesma conta do dev: mantenha este bloco IGUAL ao do dev.tfvars.
# -----------------------------------------------------------------------------
governanca_conta = {
  orcamento = {
    # AWS Pricing Calculator (2026-11-30): US$ 468,02/mês para prod + dev/hml.
    # Alertas: 50%, 80% e 100% do real e 100% da previsão.
    valor_mensal_usd = 470
    emails = [
      "erika.grotti@jumplabel.com.br",
      "wesley.anjos@jumplabel.com.br",
    ]
  }
  cloudtrail = {
    habilitar     = true # a organização não tem trilha nesta conta (levantamento 2026-11-30)
    retencao_dias = 365
  }
  habilitar_guardduty = false # PEND-018: fora do diagrama e da estimativa
  # PEND-024: integração AWS do Datadog. Descomentar com o external ID gerado no Datadog:
  # datadog = { external_id = "..." }
}


# -----------------------------------------------------------------------------
# 4. AMBIENTE (stack "aplicacao")
# -----------------------------------------------------------------------------
ambiente = "hml"

rede = {
  cidr_vpc         = "PEND-004" # PEND-026: CIDR do hml, distinto do dev e do prd
  quantidade_azs   = 2
  nat_gateway_modo = "unico" # PEND-011: 1 NAT, como na estimativa
}

# Sem domínio ainda. Opções: zona Route 53 nesta conta (zona_route53_id)
# ou certificado ACM já emitido para um domínio externo (certificado_arn_existente).
dominio = {
  nome            = "PEND-007" # FQDN do ambiente, ex.: "hml.simulador.<dominio>"
  zona_route53_id = "PEND-007" # ou troque por: certificado_arn_existente = "arn:aws:acm:..."
}

acesso = {
  cidrs_permitidos = ["0.0.0.0/0"]
  # BLOQUEANTE PEND-006: IdP corporativo (OIDC). Mesmo bloco do dev, com o client de homologação:
  # oidc = {
  #   emissor              = "https://..."
  #   endpoint_autorizacao = "https://..."
  #   endpoint_token       = "https://..."
  #   endpoint_userinfo    = "https://..."
  #   client_id            = "..."
  #   client_secret_arn    = "arn:aws:secretsmanager:..." # criado conforme o runbook
  # }
  # WAF ligado e bloqueando (padrão), como em produção: a homologação valida as regras (ADR-0013).
}

aplicacao = {
  porta                = 8080      # PEND-010: definir com o time de desenvolvimento
  caminho_health_check = "/health" # PEND-010
  segredos             = ["crm"]   # credenciais do Zoho CRM (valor definido fora do Terraform)
}

# Estimativa: igual ao dev, 1 EC2 m7i.large ativa ~30% do mês (dias úteis, 08h-18h). PEND-026: horário.
computacao = {
  arquitetura    = "x86_64"    # PEND-010: arquitetura da imagem da aplicação
  tipo_instancia = "m7i.large" # PEND-012: estimativa; validar no teste de carga
  volume_gb      = 20
  minima         = 1
  maxima         = 2 # folga para o instance refresh subir a nova antes de tirar a antiga
  desejada       = 1
  agendamentos = [
    { nome = "liga-dias-uteis", recorrencia = "0 8 * * 1-5", minima = 1, maxima = 2, desejada = 1 },
    { nome = "desliga-noite", recorrencia = "0 18 * * 1-5", minima = 0, maxima = 0, desejada = 0 },
  ]
}

# Estimativa: igual ao dev, RDS db.t4g.medium Single-AZ, 20 GB gp3, ativo ~30% do mês.
banco = {
  classe_instancia        = "db.t4g.medium" # PEND-012
  armazenamento_gb        = 20
  armazenamento_maximo_gb = 50
  multi_az                = false # ADR-0002 (risco R1)
  retencao_backup_dias    = 7     # PEND-008
  agenda = {
    iniciar = "cron(50 7 ? * MON-FRI *)"  # 10 min antes da aplicação
    parar   = "cron(10 18 ? * MON-FRI *)" # 10 min depois da aplicação
  }
}

# Entrega pelo GitHub Actions (ADR-0013): branch "release" -> environment "hml" (PEND-026: branch).
cicd = {
  repositorio = "PEND-002" # mesmo repositório do dev
}

observabilidade = {
  emails_alarme = [
    "erika.grotti@jumplabel.com.br",
    "wesley.anjos@jumplabel.com.br",
  ]
  # PEND-024: agente Datadog. Ligar quando a conta e a chave de API existirem (ver runbook).
  # datadog = { habilitar = true, site = "datadoghq.com" }
}
