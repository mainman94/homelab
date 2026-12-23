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
# multi-k8s-infra is no longer used: its renovate-ai-automerge workflow was
# retired on 2026-12-23 (multi-k8s-infra PR 1003).
resource "github_actions_secret" "merge_gate_openrouter_api_key" {
  repository  = var.repositories["merge_gate"].name
  secret_name = "OPENROUTER_API_KEY"

  value = data.vault_kv_secret_v2.openrouter.data["API_KEY"]

  depends_on = [module.repositories]
}

# Arms the central merge gate: without "true" it only reports what it would
# do. Set back to "false" (or delete) to put it into dry run again.
resource "github_actions_variable" "merge_gate_enforce" {
  repository    = var.repositories["merge_gate"].name
  variable_name = "MERGE_GATE_ENFORCE"
  value         = "true"

  depends_on = [module.repositories]
}
