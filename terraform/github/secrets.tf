data "vault_kv_secret_v2" "openrouter" {
  mount = "homelab"
  name  = "prod/openrouter"
}

resource "github_actions_secret" "multi_k8s_infra_openrouter_api_key" {
  repository  = var.repositories["multi_k8s_infra"].name
  secret_name = "OPENROUTER_API_KEY"

  value = data.vault_kv_secret_v2.openrouter.data["API_KEY"]

  depends_on = [module.repositories]
}

# The central merge gate runs the LLM review for Renovate PRs. The copy in
# multi-k8s-infra stays until its renovate-ai-automerge workflow is retired.
resource "github_actions_secret" "merge_gate_openrouter_api_key" {
  repository  = var.repositories["merge_gate"].name
  secret_name = "OPENROUTER_API_KEY"

  value = data.vault_kv_secret_v2.openrouter.data["API_KEY"]

  depends_on = [module.repositories]
}
