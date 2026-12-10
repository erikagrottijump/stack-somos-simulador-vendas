# =============================================================================
#  ARQUIVO ÚNICO DO AMBIENTE: SOMOS / prd (produção)
#
#  Este é o ÚNICO arquivo editado para provisionar este ambiente (ADR-0010).
#  Arquitetura de referência v4.0 (ADR-0013, Proposta): Multi-AZ, 2 instâncias, NAT por zona.
#  Dimensionamento conforme a estimativa de custos: docs/custos/estimativa-2026-12-09.md
#
#    A=implantacoes/somos/prd.tfvars
#    python3 scripts/prontidao.py $A                            # o que falta antes de provisionar
#    scripts/tf.sh $A aplicacao plan -out=aplicacao.tfplan
#
#  Marcações: "PEND-NNN" como valor ou comentário BLOQUEANTE -> impede o plan;
#             # PEND-NNN em comentário -> valor provisório (docs/pendencias.md).
# =============================================================================


# -----------------------------------------------------------------------------
# 1. CONTA E IDENTIFICAÇÃO
# -----------------------------------------------------------------------------
conta_aws_id = "PEND-015" # conta de produção: 314448366971 (Jump) ou conta da Cogna?
regiao       = "us-east-1"
prefixo      = "simvendas" # PEND-003


# -----------------------------------------------------------------------------
# 2. TAGS (ADR-0009, ADR-0011)
# -----------------------------------------------------------------------------
tags = {
  Projeto     = "simulador-vendas"
  Cliente     = "somos"
  Responsavel = "erika.grotti@jumplabel.com.br" # owner
  Repositorio = "stack-somos-simulador-vendas"
}


# -----------------------------------------------------------------------------
# 3. GOVERNANÇA DA CONTA. Se for a mesma conta do dev, manter IGUAL ao dev.tfvars.
# -----------------------------------------------------------------------------
governanca_conta = {
  orcamento = {
    valor_mensal_usd = 470 # estimativa: US$ 468,02/mês (prod + dev/hml)
    emails = [
      "erika.grotti@jumplabel.com.br",
      "wesley.anjos@jumplabel.com.br",
    ]
  }
  cloudtrail = {
    habilitar     = true
    retencao_dias = 365
  }
  habilitar_guardduty = false # PEND-018
}


# -----------------------------------------------------------------------------
# 4. AMBIENTE
# -----------------------------------------------------------------------------
ambiente = "prd"

rede = {
  cidr_vpc         = "PEND-004" # CIDR de produção, distinto do dev
  quantidade_azs   = 2
  nat_gateway_modo = "por_az" # ADR-0013: 1 NAT por zona, uma zona não depende da outra para sair
}

dominio = {
  nome            = "PEND-007" # FQDN de produção
  zona_route53_id = "PEND-007" # estimativa considera 1 zona hospedada no Route 53
}

acesso = {
  cidrs_permitidos = ["0.0.0.0/0"]
  # BLOQUEANTE PEND-006: IdP corporativo (OIDC). Mesmo bloco do dev, com o client de produção.
  # WAF ligado e bloqueando (padrão, ADR-0013). Revisar no dev os logs em modo "contar" antes do go-live.
}

aplicacao = {
  porta                = 8080      # PEND-010
  caminho_health_check = "/health" # PEND-010
  segredos             = ["crm"]
}

# ADR-0013: 2 instâncias sempre ativas, 1 por zona (o Auto Scaling distribui entre as subnets).
# A 3ª só sobe SE NECESSÁRIO: quando a CPU média passa de cpu_alvo; a estimativa reserva até
# 176 h/mês para ela (teto de custo, não uso garantido). Alternativa de menor custo: 2× m7i.large
# (mesma capacidade de 1 xlarge), a decidir no teste de carga (PEND-012) e pelas reservas (PEND-028).
computacao = {
  arquitetura    = "x86_64"     # PEND-010
  tipo_instancia = "m7i.xlarge" # PEND-012: estimativa; validar no teste de 300 acessos
  ami_id         = null         # PEND-022: fixar a AMI homologada em dev antes de entrar em produção
  volume_gb      = 50
  minima         = 2 # 1 por zona, sempre ativas
  maxima         = 3 # 3ª instância apenas sob demanda
  desejada       = 2
  cpu_alvo       = 60 # % de CPU média que dispara o escalonamento
}

# ADR-0013: RDS db.m7g.large Multi-AZ (standby na outra zona, failover automático), 100 GB gp3.
banco = {
  classe_instancia        = "db.m7g.large" # PEND-012
  armazenamento_gb        = 100
  armazenamento_maximo_gb = 200
  multi_az                = true # ADR-0013
  retencao_backup_dias    = 7    # PEND-008: RTO/RPO de produção
  protecao_exclusao       = true
}

cicd = {
  provedor_repositorio = "PEND-002"
  repositorio_id       = "PEND-002"
  branch               = "PEND-002" # ex.: "main"
  aprovacao_manual     = true       # produção: deploy só com aprovação
}

observabilidade = {
  emails_alarme = [
    "erika.grotti@jumplabel.com.br",
    "wesley.anjos@jumplabel.com.br",
  ]
  retencao_logs_dias = 90
}
