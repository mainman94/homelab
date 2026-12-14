# --- openclubhaus: club homepages, admin at openclubhouse.hauptmann.dev -------
# Ported from the dev realm in mainman94/openclubhouse
# (deploy/compose/keycloak/openclubhaus-realm.json), without the demo users.
# The login theme ships in the keycloak-build image.

# Holds KEYCLOAK_CLIENT_SECRET for och-backend. The same value reaches the app
# through an ExternalSecret in multi-k8s-infra, so both sides read one source.
ephemeral "vault_kv_secret_v2" "openclubhaus" {
  mount = "homelab"
  name  = "prod/openclubhaus"
}

resource "keycloak_realm" "openclubhaus" {
  realm             = "openclubhaus"
  enabled           = true
  display_name      = "openclubhaus"
  display_name_html = "openclub<b>haus</b>"
  login_theme       = "openclubhaus"

  ssl_required             = "external"
  registration_allowed     = false
  reset_password_allowed   = false # no SMTP yet; flip once mail is configured
  login_with_email_allowed = true
  duplicate_emails_allowed = false
  organizations_enabled    = true

  internationalization {
    supported_locales = ["de", "en"]
    default_locale    = "de"
  }

  web_authn_passwordless_policy {
    passwordless_passkeys_enabled = true
  }
}

# The admin SPA: public client, code flow with PKCE.
resource "keycloak_openid_client" "och_admin" {
  realm_id  = keycloak_realm.openclubhaus.id
  client_id = "och-admin"
  name      = "openclubhaus admin"
  enabled   = true

  access_type                  = "PUBLIC"
  standard_flow_enabled        = true
  implicit_flow_enabled        = false
  direct_access_grants_enabled = false
  pkce_code_challenge_method   = "S256"

  valid_redirect_uris             = ["https://openclubhouse.hauptmann.dev/*"]
  valid_post_logout_redirect_uris = ["https://openclubhouse.hauptmann.dev/*"]
  web_origins                     = ["https://openclubhouse.hauptmann.dev"]
}

# The API checks aud = och-api (OCH_OIDC_AUDIENCE).
resource "keycloak_openid_audience_protocol_mapper" "och_admin_audience" {
  realm_id  = keycloak_realm.openclubhaus.id
  client_id = keycloak_openid_client.och_admin.id
  name      = "och-api-audience"

  included_custom_audience = "och-api"
  add_to_id_token          = false
  add_to_access_token      = true
}

# The backend manages organizations and members via the admin API.
resource "keycloak_openid_client" "och_backend" {
  realm_id  = keycloak_realm.openclubhaus.id
  client_id = "och-backend"
  name      = "openclubhaus backend"
  enabled   = true

  access_type                  = "CONFIDENTIAL"
  standard_flow_enabled        = false
  implicit_flow_enabled        = false
  direct_access_grants_enabled = false
  service_accounts_enabled     = true

  client_secret_wo         = ephemeral.vault_kv_secret_v2.openclubhaus.data["KEYCLOAK_CLIENT_SECRET"]
  client_secret_wo_version = 1 # bump after rotating the value in OpenBao
}

resource "keycloak_client_scope_assignments" "och_backend" {
  realm_id        = keycloak_realm.openclubhaus.id
  client_id       = keycloak_openid_client.och_backend.id
  default_scopes  = ["service_account", "kc-admin-api", "roles", "basic"]
  optional_scopes = []
}

data "keycloak_openid_client" "realm_management" {
  realm_id  = keycloak_realm.openclubhaus.id
  client_id = "realm-management"
}

# manage-realm is broad, but Keycloak's organization endpoints check exactly
# that role; the backend creates/deletes one organization per club. The secret
# only lives in OpenBao and the app pod, and the app pod's egress is limited to
# auth.hauptmann.dev.
resource "keycloak_openid_client_service_account_role" "och_backend" {
  for_each                = toset(["manage-users", "view-users", "manage-realm"])
  realm_id                = keycloak_realm.openclubhaus.id
  service_account_user_id = keycloak_openid_client.och_backend.service_account_user_id
  client_id               = data.keycloak_openid_client.realm_management.id
  role                    = each.key
}
