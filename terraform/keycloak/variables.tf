variable "vault_address" {
  description = "OpenBao API address (LAN NodePort — reached from the homelab agent pool)"
  type        = string
  default     = "http://192.168.0.129:30020"
}

variable "keycloak_url" {
  description = "Keycloak base URL (public hostname behind the Cilium Gateway)"
  type        = string
  default     = "https://auth.hauptmann.dev"
}

variable "realm_name" {
  description = "Realm for the homelab applications"
  type        = string
  default     = "homelab"
}

variable "openclubhaus_smtp_user" {
  description = "SMTP login of the mail relay (Brevo: Settings, SMTP). Not secret; same value as SMTP_USER in OpenBao prod/openclubhaus"
  type        = string
}
