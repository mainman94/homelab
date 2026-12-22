# GitHub Root Stack

This stack manages the GitHub repositories `mainman94/homelab`, `mainman94/homelab-terraform-modules`, `mainman94/multi-k8s-infra`, `mainman94/portfolio`, `mainman94/portfolio-performance`, `mainman94/.agents`, `mainman94/pp-portfolio-classifier`, `mainman94/dev-config`, `mainman94/docker-stack`, `mainman94/merge-gate`, and `mainman94/ha-stromnetzgraz` via the shared GitHub module.

## Module versioning

This stack intentionally consumes tagged releases from `mainman94/homelab-terraform-modules` rather than `main`.

When the shared GitHub module changes, use this release flow:

1. Update the module in `../homelab-terraform-modules/modules/github`.
2. Validate it locally.
3. Commit and tag a new `github-x.y.z` release in the module repository.
4. Bump the `source` ref in `terraform/github/main.tf`.
5. Run `terraform init -upgrade` and `terraform plan` in this stack.

## Current repository mapping

Source of truth is `var.repositories` in [variables.tf](variables.tf); this table
only lists what differs per repository.

| Repository | Visibility | Ruleset | Notes |
|------------|-----------|---------|-------|
| `homelab` | public | default-branch-protection (+ linear history, PR required, 9 required checks) | |
| `homelab-terraform-modules` | public | default-branch-protection (+ linear history, PR required, 5 required checks) | projects + wiki on |
| `multi-k8s-infra` | public | default-branch-protection (+ PR required, 4 required checks) | auto-merge for Renovate, so no linear history |
| `docker-strapi` | public | default-branch-protection (+ 4 required checks) | auto-merge for release PRs; `release` environment (main only); SHA-pinned actions required |
| `pp-portfolio-classifier` | public | default-branch-protection | no required checks — CI here was not reviewed |
| `dev-config` | public | default-branch-protection | projects + wiki on; same |
| `docker-stack` | public | default-branch-protection (+ PR required, 1 required check) | |
| `ha-stromnetzgraz` | public | default-branch-protection (+ linear history, PR required, 2 required checks) | fork of dreautall/ha-stromnetzgraz |
| `mainman94` | public | — | profile README repository |
| `portfolio` | private | — | rulesets need GitHub Pro on private repos |
| `portfolio-performance` | private | — | rulesets need GitHub Pro on private repos |
| `.agents` | private | — | rulesets need GitHub Pro on private repos |
| `super-intelligence` | private | — | rulesets need GitHub Pro on private repos |
| `super-intelligence-mcp` | private | — | rulesets need GitHub Pro on private repos |
| `renovate-runner` | private | — | self-hosted Renovate; private because its logs name private repos |
| `merge-gate` | private | — | central merge gate for bot PRs; private for the same reason |
| `beartainer` | public | — | archived; GitHub rejects writes, values mirror the repository |

Every repository owned by `mainman94` is managed here — there is no
intentionally unmanaged one.

## Usage

1. The GitHub token is read from OpenBao (`homelab/prod/github`, key `PAT`) via
   the `vault` provider. Enable HCP workload-identity auth on the `github`
   workspace with these env vars (no static token):
   - `TFC_VAULT_PROVIDER_AUTH=true`
   - `TFC_VAULT_ADDR=https://vault.hauptmann.dev`
   - `TFC_VAULT_RUN_ROLE=tfc-github`
2. For local `terraform import`, export `VAULT_ADDR`/`VAULT_TOKEN` (a token with
   the `tfc-github-reader` policy) so the `vault` data source can read the PAT.
3. Run `terraform init` in this directory.
4. Import the existing repositories into state:

```bash
terraform import 'module.repositories["homelab"].github_repository.this' homelab
terraform import 'module.repositories["homelab"].github_branch_default.this[0]' homelab
terraform import 'module.repositories["homelab_terraform_modules"].github_repository.this' homelab-terraform-modules
terraform import 'module.repositories["homelab_terraform_modules"].github_branch_default.this[0]' homelab-terraform-modules
terraform import 'module.repositories["multi_k8s_infra"].github_repository.this' multi-k8s-infra
terraform import 'module.repositories["multi_k8s_infra"].github_branch_default.this[0]' multi-k8s-infra
terraform import 'module.repositories["portfolio"].github_repository.this' portfolio
terraform import 'module.repositories["portfolio"].github_branch_default.this[0]' portfolio
terraform import 'module.repositories["portfolio_performance"].github_repository.this' portfolio-performance
terraform import 'module.repositories["portfolio_performance"].github_branch_default.this[0]' portfolio-performance
terraform import 'module.repositories["pp_portfolio_classifier"].github_repository.this' pp-portfolio-classifier
terraform import 'module.repositories["pp_portfolio_classifier"].github_branch_default.this[0]' pp-portfolio-classifier
terraform import 'module.repositories["dev_config"].github_repository.this' dev-config
terraform import 'module.repositories["dev_config"].github_branch_default.this[0]' dev-config
terraform import 'module.repositories["docker_stack"].github_repository.this' docker-stack
terraform import 'module.repositories["docker_stack"].github_branch_default.this[0]' docker-stack
```

The four newest adoptions — `mainman94`, `stoicful`, `beartainer`, and the
ruleset that was created in the UI on `multi-k8s-infra` — are handled by the
`import` blocks in [imports.tf](imports.tf) instead, so they happen during the
normal plan/apply. Delete that file once the apply has gone through.

If you already imported these repositories under the older module names, Terraform will migrate the state automatically via `moved` blocks in this root module.

5. Run `terraform plan` and adjust any optional repository settings that should be managed explicitly.

### Adding a private repository

Add the entry with `visibility = "private"` and `auto_init = true`, and let
Terraform create it. Leave `allow_forking` unset: GitHub rejects that field on
user-owned private repositories ("Allow forks setting can only be changed on
org-owned private repositories"), and the provider only sends it when it is
set. `auto_init` gives the repository a first commit on `main`, which
`default_branch` needs to point at.

Setting `default_branch = null` does not skip it: like every `optional()`
attribute with a default, an explicit `null` becomes the default (`"main"`).

`allow_forking` used to be `optional(bool, true)`, and an `optional()` default
replaces an explicit `null` — so `allow_forking = null` still reached the
provider as `true`. The create failed after the POST, the resource was
tainted, and the next apply replaced it: `archive_on_destroy` archived the real
repository. That is how `super-intelligence` got archived, and why the older
private repositories were created by hand and imported.

## Security settings

`secret_scanning`, `secret_scanning_push_protection`, and
`dependabot_security_updates` default to enabled for every `public` repository
and are left untouched on private ones (secret scanning needs GitHub Advanced
Security there) and on archived ones (GitHub serves them read-only). Set any of
the flags on a repository in `var.repositories` to override.

Not managed here: `pull_request_creation_policy` (restricting who may open pull
requests). The GitHub provider has no attribute for it, so it is set through the
REST API and drifts silently if changed in the UI:

```bash
gh api -X PATCH repos/mainman94/<repo> -f pull_request_creation_policy=collaborators_only
```

Currently `collaborators_only` on `multi-k8s-infra` and `docker-stack`, `all` elsewhere.

## Pull requests

`homelab`, `homelab-terraform-modules`, `multi-k8s-infra`, and `docker-stack`
require a pull request into `main`. For the first three a push there triggers a
real apply or an ArgoCD sync, so the rule puts the TFC plan and the CI checks in
front of that — it is not about review. Consequently
`required_approving_review_count` is 0: GitHub refuses self-approval, so a
higher count would lock the only owner out.

`dev-config` and `pp-portfolio-classifier` stay without the rule. Private
repositories cannot carry rulesets on this plan at all — which is why
`portfolio` has none, despite having the most CI of any repository here.

To merge without leaving the terminal:

```bash
gh pr create --fill && gh pr merge --squash
```

## Configuration model

Repositories are configured through the `repositories` variable as a `map(object(...))`, keyed by stable Terraform identifiers. This keeps resource addresses stable while allowing repository settings to scale without duplicating dozens of root-module variables.

The object model also supports optional repository rulesets so branch governance can be defined alongside visibility, merge settings, and default branch management.

### Required status checks

`required_status_checks` was part of the ruleset type from the start and set on
no repository, which meant every CI job in the account was advisory: a red
pull request could be merged, and on `multi-k8s-infra` Renovate's auto-merge
did exactly that without waiting for anything.

Each required context is pinned to `integration_id = 15368`, the GitHub Actions
app, so only Actions can satisfy it — otherwise any app able to post a check
run with a matching name would do.

Two rules for choosing contexts:

1. **Only jobs that run on every pull request.** A path-filtered workflow does
   not report on a PR outside its paths, and a required check that never
   reports blocks that PR permanently. This is why `docker-stack`'s image CVE
   sweep is not required, and why `multi-k8s-infra`'s manifest checks had their
   path filter removed rather than being left out.
2. **The context is the job's `name:`**, including the matrix value —
   `validate (talos)`, `lint (alpine)`. Rename a job and the ruleset stops
   matching, silently, so the two move together.

`docker-strapi` has no bypass actor. Its release workflows open a pull request
with a PAT and enable auto-merge, so a release passes the same four checks as
any other change; the merge to `main` triggers the publish. Its release secrets
sit in a `release` environment that only `main` can deploy to (no admin
override), and the repository requires every action to be pinned to a commit
SHA.

## Terraform Cloud note

Secrets come from OpenBao via HCP workload identity, not an Infisical variable
set. Do not attach unrelated secrets as Terraform variables to this workspace —
Terraform fails before import or plan with `Value for undeclared variable` errors.

For this stack, only the following inputs should normally exist in the workspace:

- `TFC_VAULT_PROVIDER_AUTH` / `TFC_VAULT_ADDR` / `TFC_VAULT_RUN_ROLE` env vars (Vault auth)
- optional Terraform variables such as `github_owner` or `vault_address` to override defaults
