# Variáveis do arquivo único do ambiente (ADR-0010) que pertencem a OUTRAS stacks.
# Declaradas aqui só para que o mesmo arquivo seja aceito sem avisos; não são usadas nesta stack.

variable "governanca_conta" {
  description = "Não usada nesta stack (pertence a outra stack, ADR-0010)."
  type        = any
  default     = null
}
