# ADR-0012: Senha fixa do banco, gerada pelo Terraform e fora do estado

- **Status:** Proposta
- **Data:** 2026-12-09
- **Autores:** Wesley Anjos
- **Revisores/aprovadores:** Erika Grotti (pendente); líder técnico (contrato da aplicação)
- **Relacionados:** [ADR-0002](0002-arquitetura-enxuta-ec2-rds.md), [ADR-0013](0013-arquitetura-de-referencia-v4.md), PEND-023

## Contexto

A aplicação recebia o segredo do usuário mestre gerenciado pelo RDS (`manage_master_user_password`). O RDS troca essa senha a cada 7 dias, e uma aplicação que lê o segredo só ao iniciar passaria a ter novas conexões recusadas. O time quer uma senha fixa, como em outro projeto da Jump, em que o Terraform gera a senha, grava no Secrets Manager e a aplicação conecta com o usuário mestre.

Nesse outro projeto foram encontrados três problemas que não devem se repetir: a senha fica no estado do Terraform; o segredo repete a senha em mais de uma chave; e o script de inicialização da instância pode imprimir a senha no log.

## Alternativas consideradas

| Alternativa | Prós | Contras |
|---|---|---|
| **A. Usuário mestre com senha fixa gerada pelo Terraform** | Nenhum passo manual; migrações podem rodar no start; mesmo modelo do outro projeto | Aplicação com privilégio de administrador; sem rotação |
| B. Usuário mestre gerenciado pelo RDS, com intervalo de rotação maior | Sem senha no Terraform | A senha continua trocando; aplicação com privilégio de administrador |
| C. Usuários próprios (aplicação e migração), criados por script SQL | Menor privilégio | Passo manual por ambiente; migrações em etapa separada |
| D. Usuários próprios criados por automação (Lambda na VPC) | Menor privilégio sem passo manual | Mais código para manter |

## Decisão

Alternativa A, com três ajustes em relação ao outro projeto:

1. **Senha fora do plano e do estado:** gerada por `ephemeral "random_password"`, gravada no segredo com `secret_string_wo` e lida de volta do segredo para o RDS com `password_wo`. O segredo é a fonte única: um `apply` interrompido no meio não deixa o RDS e o segredo com senhas diferentes.
2. **Segredo só com a credencial:** JSON `{"username", "password"}`, no mesmo formato do segredo gerenciado pelo RDS. Nome: `<prefixo>/<ambiente>/banco`.
3. **Nenhuma senha na instância:** a instância recebe só o ARN do segredo (`BANCO_SEGREDO_ARN`); a aplicação lê o valor pelo SDK em tempo de execução.

A senha só muda quando `banco.versao_senha` é incrementada no arquivo do ambiente ([runbook](../operacao/runbook-implantacao.md#trocar-a-senha-do-banco)). Vale para todos os ambientes, para que o dev teste o mesmo modelo da produção.

## Consequências

- **Positivas:**
  - A senha não troca sozinha; a aplicação não cai por rotação.
  - Nenhum passo manual no banco; migrações podem rodar no start ou em etapa própria.
  - O segredo passa a ser criado pelo Terraform e recebe as tags do provider; o módulo deixa de depender de bash e AWS CLI para marcar o segredo.
- **Negativas / riscos aceitos:**
  - **A aplicação conecta como usuário mestre:** uma falha nela dá acesso de administrador ao banco. Mitigações: banco sem acesso público, entrada só do security group da aplicação, TLS obrigatório e role da instância restrita aos segredos do ambiente.
  - **Sem rotação automática.** A troca é manual e, se a aplicação não reler o segredo, exige reiniciá-la.
  - Terraform mínimo passa de 1.10 para **1.11** (atributos write-only) e entra o provider `hashicorp/random` (>= 3.7).
  - Todo `plan` lê o segredo (recurso efêmero): quem executa o Terraform precisa de `secretsmanager:GetSecretValue` nele.
- **Ações decorrentes:**
  - Contrato da aplicação: o segredo do banco passa a ser fixo, gerado pelo Terraform.
  - Reavaliar usuários próprios (alternativa C ou D) se o cliente ou uma auditoria exigir menor privilégio no banco.
