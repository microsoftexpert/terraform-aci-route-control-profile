# 💙 Cisco ACI **Route Control Profile** Terraform Module

> Manage a Cisco ACI **route control profile** — a named route map (class `rtctrlProfile`, DN `uni/tn-{name}/prof-{name}` or `uni/tn-{name}/out-{name}/prof-{name}`) together with its contexts, action rule profiles, route-tag policy, and L3Out redistribute-policy bindings — as a typed, secure-by-default building block targeting `CiscoDevNet/aci ~> 2.20`.

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.3.0-7B42BC?logo=terraform&logoColor=white)
![Provider](https://img.shields.io/badge/CiscoDevNet%2Faci-~%3E%202.20-00BCEB?logo=cisco&logoColor=white)
![Module Version](https://img.shields.io/badge/module-v1.0.0-1F6FEB)
![Type](https://img.shields.io/badge/type-composite-8957E5)
![Resources](https://img.shields.io/badge/resources-6-2E7D32)

## 🧩 Overview

This module manages a Cisco ACI route control profile together with the full set of route-map policy
objects that give it effect, as one coherent, secure-by-default unit:

- 🗺️ **The route control profile** (`aci_route_control_profile.this`) — a named route map in the ACI
  Management Information Tree (MIT), scoped either directly under a tenant or under one of its L3Outs.
- 🔀 **Route-map contexts** (`aci_route_control_context.this`, `for_each`) — the match/action sequences
  (permit/deny, order, a `set_rule`, and subject-profile match conditions) that give the profile behavior.
- ⚙️ **Tenant-scoped action rule profiles** (`aci_action_rule_profile.this`, `for_each`) — reusable
  set-action rules (BGP community, local preference, metric, AS-path prepend, and more) invoked by a
  context's `set_rule`.
- 📡 **Additional BGP communities** (`aci_action_rule_additional_communities.this`, `for_each`) — extra
  communities layered onto an action rule profile beyond its own `set_communities`.
- 🏷️ **L3Out route-tag policies** (`aci_l3out_route_tag_policy.this`, `for_each`) — tenant-scoped tags used
  to mark routes redistributed through this profile.
- 🔁 **L3Out redistribute-policy bindings** (`aci_l3out_redistribute_policy.this`, `for_each`) — the
  per-L3Out objects that actually reference this profile by name to redistribute `static` / `direct` /
  `attached-host` routes.
- 🔑 **Scope, not credentials** — the profile's own `parent_dn` (tenant or L3Out) and its tenant-scoped
  siblings' `tenant_dn` are required inputs; authentication and the APIC URL are the caller's provider
  concern and are never module variables.

> 💡 **Why it matters:** a route control profile with no contexts and no redistribute-policy reference is
> inert — it changes nothing in the fabric. This module keeps the whole unit that makes a route map actually
> do something (the profile, its contexts, the action rules those contexts invoke, the route-tag policy, and
> the L3Out bindings that redistribute through it) authored, versioned, and reviewed together, rather than
> scattered across unrelated applies where a missing piece silently leaves the policy dormant.

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support
in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules
actively maintained and continually improving. Thank you for being part of the community!

## 🗺️ Where this fits in the family

```mermaid
graph LR
  tenant["terraform-aci-tenant"]:::sib
  l3out["terraform-aci-l3-outside"]:::sib
  rcp["terraform-aci-route-control-profile (this module)"]:::this
  prof["aci_route_control_profile - class rtctrlProfile"]:::keystone
  ctx["aci_route_control_context - for_each"]:::keystone
  arp["aci_action_rule_profile - for_each"]:::keystone
  comm["aci_action_rule_additional_communities - for_each"]:::keystone
  tag["aci_l3out_route_tag_policy - for_each"]:::keystone
  redis["aci_l3out_redistribute_policy - for_each"]:::keystone
  subj["subject profile (rtctrlSubjP, by name)"]:::ext

  tenant -->|"parent_dn (tenant-scoped) / tenant_dn"| rcp
  l3out -->|"parent_dn (L3Out-scoped profile)"| rcp
  rcp -->|"manages"| prof
  rcp -->|"for_each route_control_contexts"| ctx
  rcp -->|"for_each action_rule_profiles"| arp
  arp -->|"for_each additional_communities"| comm
  rcp -->|"for_each l3out_route_tag_policies"| tag
  rcp -->|"for_each l3out_redistribute_policies"| redis
  l3out -->|"l3_outside_dn per entry"| redis
  ctx -->|"set_rule (by name)"| arp
  ctx -->|"relation_rtctrl_rs_ctx_p_to_subj_p (by name)"| subj
  redis -->|"route_control_profile_name"| prof

  classDef this fill:#00BCEB,color:#fff,stroke:#00BCEB;
  classDef keystone fill:#0D274D,color:#fff,stroke:#0D274D;
  classDef sib fill:#f5f5f5,color:#333,stroke:#cccccc;
  classDef ext fill:#eeeeff,color:#333,stroke:#9999ff;
```

The profile can be scoped under the tenant directly or under one of the tenant's L3Outs (`parent_dn`), while
its tenant-scoped siblings (action rule profiles, the route-tag policy) always take the tenant's own DN
(`tenant_dn`). Redistribute-policy bindings reference the profile by name from any L3Out in the tenant
(`l3_outside_dn` per entry), which is why an L3Out feeds into this module twice — once as a possible parent,
once as the target of each redistribute binding.

## 🧬 What this module builds

```mermaid
graph TD
  pdn["parent_dn (required)"]:::in
  tdn["tenant_dn (required)"]:::in
  rcpi["route_control_profile object"]:::in
  ctxi["route_control_contexts map (for_each)"]:::in
  arpi["action_rule_profiles map (for_each, nested additional_communities)"]:::in
  tagi["l3out_route_tag_policies map (for_each)"]:::in
  redisi["l3out_redistribute_policies map (for_each)"]:::in

  this["aci_route_control_profile.this (keystone, rtctrlProfile)"]:::this
  ctx["aci_route_control_context.this (for_each, rtctrlCtxP)"]:::this
  arp["aci_action_rule_profile.this (for_each, rtctrlAttrP)"]:::this
  comm["aci_action_rule_additional_communities.this (for_each, rtctrlSetAddComm)"]:::this
  tag["aci_l3out_route_tag_policy.this (for_each, l3extRouteTagPol)"]:::this
  redis["aci_l3out_redistribute_policy.this (for_each, l3extRsRedistributePol)"]:::this

  oid["output: id (profile DN)"]:::out
  oname["output: name"]:::out
  octx["output: route_control_context_dns"]:::out
  oarp["output: action_rule_profile_dns"]:::out
  ocomm["output: action_rule_additional_community_dns"]:::out
  otag["output: l3out_route_tag_policy_dns"]:::out
  oredis["output: l3out_redistribute_policy_dns"]:::out

  pdn --> this
  rcpi --> this
  tdn --> arp
  tdn --> tag
  ctxi --> ctx
  this --> ctx
  arpi --> arp
  arp --> comm
  redisi --> redis
  this --> redis
  tagi --> tag

  this --> oid
  this --> oname
  ctx --> octx
  arp --> oarp
  comm --> ocomm
  tag --> otag
  redis --> oredis

  classDef this fill:#00BCEB,color:#fff,stroke:#00BCEB;
  classDef in fill:#f5f5f5,color:#333,stroke:#cccccc;
  classDef out fill:#eeeeff,color:#333,stroke:#9999ff;
```

**Resource inventory**

| Resource | Name | Cardinality | Role |
|---|---|---|---|
| `aci_route_control_profile` | `this` | 1 (keystone) | The route map itself (`rtctrlProfile`). |
| `aci_route_control_context` | `this` | 0..N (`for_each` over `route_control_contexts`) | Match/action sequences under the profile (`rtctrlCtxP`). |
| `aci_action_rule_profile` | `this` | 0..N (`for_each` over `action_rule_profiles`) | Tenant-scoped set-action rules invoked by contexts (`rtctrlAttrP`). |
| `aci_action_rule_additional_communities` | `this` | 0..N (flattened `for_each` over nested `additional_communities`) | Extra BGP communities under an action rule profile (`rtctrlSetAddComm`). |
| `aci_l3out_route_tag_policy` | `this` | 0..N (`for_each` over `l3out_route_tag_policies`) | Tenant-scoped route-tag policy (`l3extRouteTagPol`). |
| `aci_l3out_redistribute_policy` | `this` | 0..N (`for_each` over `l3out_redistribute_policies`) | Per-L3Out binding that redistributes through this profile by name (`l3extRsRedistributePol`). |

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.3.0` (uses `optional()` object defaults) |
| Provider | `CiscoDevNet/aci ~> 2.20` |
| Provider block | **None in this module** — the caller configures and authenticates the provider (username/password, X.509 signature, or login domain) out of band. |
| Scope | Tenant- or L3Out-scoped — requires `parent_dn` and `tenant_dn`. |

**Schema notes that bite** (verified against the live provider schema):

- 🔒 **`route_control_profile.name` is immutable.** Changing it forces replacement of the profile and every
  context addressed relative to its DN. Treat renames as migrations.
- ℹ️ **`aci_route_control_profile` and `aci_l3out_redistribute_policy` are migrated (plugin-framework)
  resources.** `annotations` / `tags` are typed `{key, value}` lists, assigned with `=`, not HCL blocks. This
  provider line exposes no deprecated `tenant_dn` alternative on either resource — `parent_dn` is the only,
  current attribute.
- ℹ️ **`aci_route_control_context`, `aci_action_rule_profile`, and
  `aci_action_rule_additional_communities` are classic (SDKv2) resources.**
  `relation_rtctrl_rs_ctx_p_to_subj_p` is a flat set-valued attribute (not a typed `relation_to_*`), and
  `aci_action_rule_profile.set_as_path_prepend_as` is a genuine nested configuration `block` — this module
  renders it with a `dynamic` block, keyed by `asn-order`.
- ⚠️ **`aci_action_rule_additional_communities.set_criteria` accepts only `"append"`** against the live
  provider schema in this provider line, even though the resource's published documentation also lists
  `"none"` and `"replace"`. This module validates against `"append"` only — the live schema wins.
- ℹ️ **`route_control_contexts[*].order` and `l3out_route_tag_policies[*].tag` are not client-side
  enum-validated by the provider.** Their documented numeric ranges (order 0-9, tag 0-4294967295) are
  enforced by this module's own `validation {}` blocks rather than the provider schema.
- ⚠️ **A route control profile is inert until referenced.** Creating `aci_route_control_profile.this` alone
  changes nothing in the fabric — it needs at least one context with an `action`, and typically an
  `l3out_redistribute_policies` entry that names it from an L3Out.
- ⚠️ **`l3out_redistribute_policies[*].l3_outside_dn` is independent of `parent_dn`.** A tenant-scoped
  profile can be redistributed into from any L3Out in the tenant — the redistribute-policy binding's real
  ACI parent is the referenced L3Out, not this profile's own scope.
- ⚠️ **`validate_relation_dn` (provider default `true`)** fails the apply if a context's `set_rule` or
  `relation_rtctrl_rs_ctx_p_to_subj_p`, or a redistribute policy's `l3_outside_dn`, references an object that
  does not yet exist.

## 🔑 Required APIC Roles & Privileges

Scope the caller's APIC login to the least privilege this module needs:

- **Create / modify the profile, its contexts, action rule profiles, and route-tag policy:** the
  `tenant-admin` role (or a custom role with **tenant-networking** / **tenant-ext-protocol-policy** write
  privilege), scoped to the tenant's own security domain.
- **Create the redistribute-policy bindings under each referenced L3Out:** a role with **L3 external
  management** write privilege, scoped to the tenant's own security domain.
- **Referenced subject profiles:** **read** privilege on each object named in
  `route_control_contexts[*].relation_rtctrl_rs_ctx_p_to_subj_p`.

The module never sees a credential — authentication is a provider/caller concern supplied out of band (e.g.
`ACI_USERNAME` / `ACI_PASSWORD`, or `ACI_PRIVATE_KEY` / `ACI_CERT_NAME` for signature-based auth).

## Cisco ACI Prerequisites

- A reachable Cisco APIC (`ACI_URL`) whose version is compatible with the `~> 2.20` provider, with the
  provider configured and authenticated by the caller. In production, set `insecure = false` with proper CA
  trust — the provider's own default (`insecure = true`) is not a safe steady state.
- The parent tenant (`tenant_dn`) already exists; if `parent_dn` targets an L3Out, that L3Out already exists.
- Every L3Out named in `l3out_redistribute_policies[*].l3_outside_dn` already exists.
- Any subject profile named in `route_control_contexts[*].relation_rtctrl_rs_ctx_p_to_subj_p` already exists.

## 📁 Module Structure

```
terraform-aci-route-control-profile/
├── providers.tf     # terraform{} + required_providers (aci ~> 2.20); no provider block
├── variables.tf     # parent_dn + tenant_dn + route_control_profile object + child maps — deeply typed, secure defaults, heredoc schema, validations
├── main.tf          # aci_route_control_profile.this (keystone) + five for_each child/grandchild resources
├── outputs.tf       # id (the profile DN) first, then name and maps of every child DN
├── README.md        # this document
├── SCOPE.md         # cross-module contract (scope, consumes/emits, roles, prerequisites)
├── LICENSE          # MIT
└── .gitignore       # canonical library ignore set
```

## ⚙️ Quick Start

```hcl
# The caller configures the provider (authentication is out of band).
provider "aci" {
  # username / password, or private_key + cert_name for signature auth;
  # url = "https://apic.example.com"; set insecure = false in production.
}

module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.tenant.id # from terraform-aci-tenant (tenant-scoped profile)
  tenant_dn = module.tenant.id

  route_control_profile = { name = "static-to-bgp" }
}

output "route_control_profile_dn" {
  value = module.route_control_profile.id
}
```

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Typical source |
|---|---|---|
| `parent_dn` | string (DN) | terraform-aci-tenant (tenant-scoped) or terraform-aci-l3-outside (L3Out-scoped) |
| `tenant_dn` | string (DN) | terraform-aci-tenant |
| `route_control_profile` | `object({...})` | caller (name + type + metadata tail) |
| `route_control_contexts` | `map(object({...}))` | caller |
| `action_rule_profiles` | `map(object({...}))` | caller |
| `l3out_route_tag_policies` | `map(object({...}))` | caller |
| `l3out_redistribute_policies[*].l3_outside_dn` | string (DN) | terraform-aci-l3-outside |

**Emits**

| Output | Description | Consumed by |
|---|---|---|
| `id` | Profile DN (`uni/tn-{name}/prof-{name}` or `uni/tn-{name}/out-{name}/prof-{name}`) — primary reference | audits / downstream policy |
| `name` | Profile name | l3out redistribute policies (referenced by name), composition / audit |
| `route_control_context_dns` | Map of context name → DN | audits / downstream reference |
| `action_rule_profile_dns` | Map of action-rule-profile name → DN | audits / downstream reference |
| `action_rule_additional_community_dns` | Map of `profile::community` → DN | audits / downstream reference |
| `l3out_route_tag_policy_dns` | Map of route-tag-policy name → DN | audits / downstream reference |
| `l3out_redistribute_policy_dns` | Map of redistribute-policy key → DN | audits / downstream reference |

## 📚 Example Library

<details><summary><strong>1 · Minimal — a tenant-scoped profile with secure defaults</strong></summary>

```hcl
module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.tenant.id
  tenant_dn = module.tenant.id

  route_control_profile = { name = "static-to-bgp" }
}
```

> 💡 The minimal call creates only the profile itself, scoped directly under the tenant. `route_control_profile_type` defaults to the merge-oriented `combinable`, and `route_map_continue` is off. With no contexts and no redistribute-policy reference yet, this profile has no effect in the fabric.
</details>

<details><summary><strong>2 · An L3Out-scoped profile</strong></summary>

```hcl
module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.l3_outside.id # an L3Out DN — uni/tn-{name}/out-{name}
  tenant_dn = module.tenant.id     # the same tenant the L3Out belongs to

  route_control_profile = { name = "internet-export" }
}
```

> ℹ️ `parent_dn` can target either the tenant directly or one of its L3Outs. `tenant_dn` is always required separately — it scopes this module's tenant-scoped siblings (action rule profiles, the route-tag policy), which stay tenant-scoped regardless of where the profile itself lives.
</details>

<details><summary><strong>3 · The overwrite-oriented profile type, with continue-matching</strong></summary>

```hcl
module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.tenant.id
  tenant_dn = module.tenant.id

  route_control_profile = {
    name                        = "global-override"
    route_control_profile_type = "global"
    route_map_continue          = true
  }
}
```

> ⚠️ `route_control_profile_type = "global"` makes this profile the sole source for route-map generation, overwriting other route-map policy rather than merging with it — a deliberate widening from the default `combinable`. Use it only when you intend this profile to fully own the resulting route map.
</details>

<details><summary><strong>4 · A permit context</strong></summary>

```hcl
module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.tenant.id
  tenant_dn = module.tenant.id

  route_control_profile = { name = "static-to-bgp" }

  route_control_contexts = {
    "permit-all" = { action = "permit", order = "0" }
  }
}
```

> 💡 `route_control_contexts` is a map keyed by context name, so adding a second context later never disturbs this one's address in state.
</details>

<details><summary><strong>5 · A deny context ahead of a permit context</strong></summary>

```hcl
module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.tenant.id
  tenant_dn = module.tenant.id

  route_control_profile = { name = "static-to-bgp" }

  route_control_contexts = {
    "deny-rfc1918" = { action = "deny", order = "0" }
    "permit-rest"  = { action = "permit", order = "1" }
  }
}
```

> ℹ️ `order` sequences contexts within the same profile (documented range 0-9, validated by this module since the provider does not enforce it client-side). Lower-order contexts are evaluated first.
</details>

<details><summary><strong>6 · A context wired to a set_rule (action rule profile) by name</strong></summary>

```hcl
module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.tenant.id
  tenant_dn = module.tenant.id

  route_control_profile = { name = "static-to-bgp" }

  action_rule_profiles = {
    "set-pref-200" = { set_preference = "200" }
  }

  route_control_contexts = {
    "permit-all" = { action = "permit", order = "0", set_rule = "set-pref-200" }
  }
}
```

> ⚠️ `set_rule` must reference an `action_rule_profiles` entry (or an existing action rule profile's name/DN) that exists — the provider's `validate_relation_dn` check fails the apply otherwise.
</details>

<details><summary><strong>7 · A context wired to a subject-profile match condition</strong></summary>

```hcl
module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.tenant.id
  tenant_dn = module.tenant.id

  route_control_profile = { name = "static-to-bgp" }

  route_control_contexts = {
    "permit-tagged" = {
      action                             = "permit"
      order                               = "0"
      relation_rtctrl_rs_ctx_p_to_subj_p = ["prefix-list-partner"]
    }
  }
}
```

> ℹ️ `relation_rtctrl_rs_ctx_p_to_subj_p` names one or more subject profiles (`rtctrlSubjP`) whose match conditions must be true for this context's `action` to apply. Subject profiles are owned outside this module and consumed by name.
</details>

<details><summary><strong>8 · An action rule profile — BGP community and local preference</strong></summary>

```hcl
module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.tenant.id
  tenant_dn = module.tenant.id

  route_control_profile = { name = "static-to-bgp" }

  action_rule_profiles = {
    "tag-and-prefer" = {
      set_preference = "150"
      set_communities = {
        community = "regular:as2-nn2:65001:100"
        criteria  = "append"
      }
    }
  }
}
```

> ℹ️ `set_communities` accepts `community` (the value to set) and `criteria` (`append` or `replace`) as a `{key = value}` map, matching the provider's own attribute shape for this classic resource.
</details>

<details><summary><strong>9 · An action rule profile — AS-path prepend</strong></summary>

```hcl
module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.tenant.id
  tenant_dn = module.tenant.id

  route_control_profile = { name = "static-to-bgp" }

  action_rule_profiles = {
    "prepend-3x" = {
      set_as_path_prepend_as = [
        { asn = "65001", order = "0" },
        { asn = "65001", order = "1" },
        { asn = "65001", order = "2" },
      ]
    }
  }
}
```

> ℹ️ `set_as_path_prepend_as` is a genuine nested configuration block on this classic resource; this module renders one `set_as_path_prepend_as` block per list entry via a `dynamic` block, keyed by `asn-order` for stable addressing.
</details>

<details><summary><strong>10 · Additional BGP communities under an action rule profile</strong></summary>

```hcl
module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.tenant.id
  tenant_dn = module.tenant.id

  route_control_profile = { name = "static-to-bgp" }

  action_rule_profiles = {
    "multi-community" = {
      set_communities = { community = "regular:as2-nn2:65001:100", criteria = "append" }
      additional_communities = {
        "no-export"                   = {}
        "regular:as2-nn2:65001:200"   = {}
      }
    }
  }
}
```

> ⚠️ `additional_communities` is keyed by the community string itself. `set_criteria` defaults to `"append"` — the only value the live provider schema accepts for this resource in this provider line, even though its published documentation also lists `"none"` / `"replace"`.
</details>

<details><summary><strong>11 · An L3Out route-tag policy</strong></summary>

```hcl
module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.l3_outside.id
  tenant_dn = module.tenant.id

  route_control_profile = { name = "internet-export" }

  l3out_route_tag_policies = {
    "redistributed-static" = { tag = "1000" }
  }
}
```

> ℹ️ `tag` is a numeric string, 0-4294967295 (validated by this module); leave it `null` to inherit the provider's own default value.
</details>

<details><summary><strong>12 · L3Out redistribute-policy bindings (static and direct, two L3Outs)</strong></summary>

```hcl
module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.tenant.id
  tenant_dn = module.tenant.id

  route_control_profile = { name = "static-to-bgp" }

  l3out_redistribute_policies = {
    "internet-static" = { l3_outside_dn = module.l3_outside_internet.id, source = "static" }
    "partner-direct"  = { l3_outside_dn = module.l3_outside_partner.id, source = "direct" }
  }
}
```

> ⚠️ Each entry's `l3_outside_dn` must reference an L3Out that already exists — the provider's `validate_relation_dn` check fails the apply otherwise. `route_control_profile_name` is auto-wired to this module's own profile name.
</details>

<details><summary><strong>13 · User metadata and ownership keys (profile and redistribute policy)</strong></summary>

```hcl
module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.tenant.id
  tenant_dn = module.tenant.id

  route_control_profile = {
    name        = "static-to-bgp"
    owner_key   = "cmdb-7712"
    owner_tag   = "provisioned-by-network-automation"
    annotations = { "environment" = "production" }
    tags        = { "tier" = "gold" }
  }

  l3out_redistribute_policies = {
    "internet-static" = {
      l3_outside_dn = module.l3_outside.id
      source         = "static"
      annotations    = { "cost-center" = "CC-4021" }
    }
  }
}
```

> ℹ️ `annotations` / `tags` are given as ergonomic `{key = value}` maps and rendered as the ACI `tagAnnotation` / `tagTag` `{key, value}` lists on both the profile and each redistribute policy.
</details>

<details><summary><strong>14 · 🏗️ End-to-end composition — tenant → L3Out → route control profile → redistribute policy</strong></summary>

```hcl
provider "aci" {
  # configured + authenticated by the caller; insecure = false in production
}

# 1) The tenant — the root everything nests under.
module "tenant" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-tenant.git?ref=v1.0.0"
  tenant = { name = "core-prod", description = "Core production tenant" }
}

# 2) An L3Out in the tenant — the external connectivity this profile redistributes routes into.
module "l3_outside" {
  source    = "git::https://github.com/microsoftexpert/terraform-aci-l3-outside.git?ref=v1.0.0"
  tenant_dn = module.tenant.id
  l3_outside = { name = "internet-l3out" }
}

# 3) This module: a tenant-scoped route control profile with a permit context and a
#    tenant-scoped action rule profile that sets a BGP community.
module "route_control_profile" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-route-control-profile.git?ref=v1.0.0"

  parent_dn = module.tenant.id
  tenant_dn = module.tenant.id

  route_control_profile = { name = "static-to-bgp" }

  action_rule_profiles = {
    "tag-static" = {
      set_communities = { community = "regular:as2-nn2:65001:100", criteria = "append" }
    }
  }

  route_control_contexts = {
    "permit-all" = { action = "permit", order = "0", set_rule = "tag-static" }
  }

  l3out_route_tag_policies = {
    "redistributed-static" = { tag = "1000" }
  }

  l3out_redistribute_policies = {
    "internet-static" = { l3_outside_dn = module.l3_outside.id, source = "static" }
  }
}

output "route_control_profile_dn" { value = module.route_control_profile.id }
```

> 🏗️ One tenant and one L3Out in; a fully-wired route map out — the redistribute-policy binding references this module's own profile name to redistribute static routes from the L3Out, tagged and BGP-community-set by the context and action rule profile authored alongside it.
</details>

## 📥 Inputs

| Name | Type | Required | Default | Description |
|---|---|:--:|---|---|
| `parent_dn` | `string` | ✅ | — | Parent DN — a tenant (`uni/tn-{name}`) or an L3Out (`uni/tn-{name}/out-{name}`); wired to the profile's `parent_dn`. |
| `tenant_dn` | `string` | ✅ | — | Parent tenant DN (`uni/tn-{name}`); scopes the tenant-scoped siblings (action rule profiles, route-tag policy). |
| `route_control_profile` | `object({...})` | ✅ | — | The profile: name, type, continue-matching, and metadata tail. |
| `route_control_contexts` | `map(object({...}))` | ➖ | `{}` | Match/action sequences under the profile, keyed by context name. |
| `action_rule_profiles` | `map(object({...}))` | ➖ | `{}` | Tenant-scoped set-action rule profiles (with nested `additional_communities`), keyed by name. |
| `l3out_route_tag_policies` | `map(object({...}))` | ➖ | `{}` | Tenant-scoped route-tag policies, keyed by name. |
| `l3out_redistribute_policies` | `map(object({...}))` | ➖ | `{}` | Per-L3Out redistribute-policy bindings, keyed by a caller-supplied natural key. |

<details><summary><strong>Full input schema (from <code>variables.tf</code>)</strong></summary>

```hcl
variable "parent_dn" {
  type = string
  # validation: must match ^uni/tn-{name}$ or ^uni/tn-{name}/out-{name}$
}

variable "tenant_dn" {
  type = string
  # validation: must match ^uni/tn-{name}$
}

variable "route_control_profile" {
  type = object({
    name                        = string                                     # REQUIRED, immutable (force-new), 1-64 chars
    route_control_profile_type  = optional(string, "combinable")             # combinable | global
    route_map_continue          = optional(bool, false)                      # continue matching across sequences
    annotation                  = optional(string, "orchestrator:terraform")
    name_alias                  = optional(string, null)
    description                 = optional(string, null)
    owner_key                   = optional(string, null)
    owner_tag                   = optional(string, null)
    annotations                 = optional(map(string), {})
    tags                        = optional(map(string), {})
  })
  # validations: name length/charset; route_control_profile_type enum
}

variable "route_control_contexts" {
  type = map(object({
    action                             = optional(string, "permit")         # permit | deny
    order                              = optional(string, "0")              # documented range 0-9
    set_rule                           = optional(string, null)             # action-rule-profile name/DN
    relation_rtctrl_rs_ctx_p_to_subj_p = optional(list(string), [])         # subject-profile names/DNs
    annotation                         = optional(string, "orchestrator:terraform")
    name_alias                         = optional(string, null)
    description                        = optional(string, null)
  }))
  default = {}
  # validations: key charset/length; action enum; order numeric 0-9
}

variable "action_rule_profiles" {
  type = map(object({
    multipath                   = optional(bool, false)
    next_hop_propagation         = optional(bool, false)
    set_as_path_prepend_last_as = optional(number, null)
    set_communities               = optional(map(string), {})               # {community, criteria}
    set_dampening                 = optional(map(string), {})               # {half_life, reuse, suppress, max_suppress_time}
    set_metric                    = optional(string, null)
    set_metric_type                = optional(string, null)                  # ospf-type1 | ospf-type2 | null
    set_next_hop                   = optional(string, null)
    set_preference                  = optional(string, null)
    set_route_tag                   = optional(string, null)
    set_weight                       = optional(string, null)
    set_as_path_prepend_as           = optional(list(object({ asn = string, order = string })), [])
    annotation                       = optional(string, "orchestrator:terraform")
    name_alias                       = optional(string, null)
    description                      = optional(string, null)
    additional_communities = optional(map(object({
      set_criteria = optional(string, "append")                             # "append" only (live schema)
      annotation   = optional(string, "orchestrator:terraform")
      name_alias   = optional(string, null)
      description  = optional(string, null)
    })), {})
  }))
  default = {}
  # validations: key charset/length; set_metric_type enum; prepend asn/order ranges; set_communities/
  # set_dampening key allow-lists; additional_communities set_criteria == "append"
}

variable "l3out_route_tag_policies" {
  type = map(object({
    tag         = optional(string, null)                                    # 0-4294967295
    annotation  = optional(string, "orchestrator:terraform")
    name_alias  = optional(string, null)
    description = optional(string, null)
  }))
  default = {}
  # validations: key charset/length; tag numeric range
}

variable "l3out_redistribute_policies" {
  type = map(object({
    l3_outside_dn = string                                                  # REQUIRED
    source        = string                                                  # REQUIRED. attached-host | direct | static
    annotation    = optional(string, "orchestrator:terraform")
    annotations   = optional(map(string), {})
    tags          = optional(map(string), {})
  }))
  default = {}
  # validations: l3_outside_dn DN format; source enum
}
```

</details>

## 🧾 Outputs

| Output | Description | Notes |
|---|---|---|
| `id` | Profile Distinguished Name | Primary cross-module reference. |
| `name` | Profile name | Referenced by name from `l3out_redistribute_policies` elsewhere. |
| `route_control_context_dns` | Map of context name → DN | For downstream reference / audit. |
| `action_rule_profile_dns` | Map of action-rule-profile name → DN | For downstream reference / audit. |
| `action_rule_additional_community_dns` | Map of `profile::community` → DN | For downstream reference / audit. |
| `l3out_route_tag_policy_dns` | Map of route-tag-policy name → DN | For downstream reference / audit. |
| `l3out_redistribute_policy_dns` | Map of redistribute-policy key → DN | For downstream reference / audit. |

## 🧠 Architecture Notes

- **One keystone, five for_each collections.** `aci_route_control_profile.this` is the keystone; contexts,
  action rule profiles, additional communities, the route-tag policy, and redistribute-policy bindings are
  each `for_each` over a typed map keyed by a stable natural key — never `count`.
- **A flattened grandchild.** `additional_communities` is nested inside each `action_rule_profiles` entry in
  `variables.tf` for a readable caller-facing schema, then flattened in `main.tf` via a `locals` block into a
  single `"${profile_key}::${community}"`-keyed map so the nested collection still addresses stably under
  `for_each` — a standard pattern for a two-level typed collection.
- **Two distinct scopes, by design.** `parent_dn` (the profile's own scope) and `tenant_dn` (the scope for
  action rule profiles and the route-tag policy) are deliberately separate inputs, because those sibling
  objects are always tenant-scoped in the ACI object model even when the profile itself is scoped under an
  L3Out. `l3out_redistribute_policies[*].l3_outside_dn` is a third, per-entry scope for the same reason.
- **A genuine nested block, not a typed attribute.** `aci_action_rule_profile.set_as_path_prepend_as` is
  rendered with a `dynamic` block (keyed by `asn-order`) because this classic resource exposes it as a real
  repeatable configuration block rather than an assignable list attribute.
- **Boolean ergonomics.** `route_map_continue`, `multipath`, and `next_hop_propagation` are surfaced as
  Terraform `bool` and rendered to the provider's `"yes"`/`"no"` strings in `main.tf`.
- **Null-when-empty for maps and lists.** `annotations` / `tags` (on the profile and on each redistribute
  policy) and `set_communities` / `set_dampening` (on each action rule profile) are passed as `null` rather
  than empty when the caller supplies none, so the module never fights provider-computed state.
- **Live-schema-verified enum correction.** `set_criteria` on `aci_action_rule_additional_communities` is
  validated against `"append"` only, matching the live provider schema rather than its published
  documentation, which also lists `"none"` / `"replace"`.

## 🧱 Design Principles

| Concern | Secure default | How to opt out (deliberately) |
|---|---|---|
| `route_control_profile.route_control_profile_type` | `combinable` — merges with other route-map policy rather than overwriting it | Set `"global"` when this profile must be the sole source for the resulting route map. |
| `route_control_profile.route_map_continue` | `false` — sequences stop at the first match | Set `true` to continue evaluating subsequent contexts after a match. |
| `route_control_contexts` / `action_rule_profiles` / `l3out_route_tag_policies` / `l3out_redistribute_policies` | `{}` — the profile has no effect until explicitly given contexts and/or a redistribute reference | Populate the maps explicitly to activate the route map. |
| `action_rule_profiles[*].additional_communities[*].set_criteria` | `"append"` — the only value the live provider schema accepts | n/a — this is the live schema's sole valid value in this provider line. |
| `annotation` (profile and redistribute policy) | `orchestrator:terraform` — Terraform-managed objects stay identifiable in APIC | Extend the marker; do not blank it. |
| `annotations` / `tags` | `{}` — no user metadata, no spurious diffs | Populate the maps explicitly. |
| Transport (provider) | This suite instructs callers to set `insecure = false` with CA trust | The provider default is `insecure = true`; do not keep it as a steady state. |
| Secrets | None accepted or emitted | n/a — this module carries no secret material; credentials are provider config. |

## 🚀 Runbook

```bash
# From the module directory (offline, no credentials, no backend):
terraform init -backend=false
terraform validate
terraform fmt -check
```

- Pin the module by immutable tag: `?ref=v1.0.0` — never a branch.
- This module is plan-only from the library's perspective. A human runs `terraform plan` / `apply` against a
  sub-production APIC from their own pipeline, with a login scoped to the permissions above. No cloud apply
  happens here.

## 🧪 Testing

The offline proof gate for this module:

- ✅ `terraform validate` — parses the module, resolves every object type, runs the name/enum/range
  validations across all six input maps, and confirms every argument exists in the provider schema.
- ✅ `terraform fmt -check` — canonical formatting.
- ⛔ **Not exercised offline** (only a real `plan` / `apply` against an APIC covers these): DN validation of
  `set_rule`, `relation_rtctrl_rs_ctx_p_to_subj_p`, and `l3out_redistribute_policies[*].l3_outside_dn`
  (server-side `validate_relation_dn`), APIC-side name-collision checks, and the computed DNs returned as
  `id` and the child DN maps.

## 💬 Example Output

```text
$ terraform output
id                                    = "uni/tn-core-prod/prof-static-to-bgp"
name                                   = "static-to-bgp"
route_control_context_dns             = {
  "permit-all" = "uni/tn-core-prod/prof-static-to-bgp/ctx-permit-all"
}
action_rule_profile_dns               = {
  "tag-static" = "uni/tn-core-prod/attr-tag-static"
}
action_rule_additional_community_dns  = {}
l3out_route_tag_policy_dns            = {
  "redistributed-static" = "uni/tn-core-prod/rttag-redistributed-static"
}
l3out_redistribute_policy_dns         = {
  "internet-static" = "uni/tn-core-prod/out-internet-l3out/rsredistributePol-[static-to-bgp]-static"
}
```

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `route_control_profile.name must be 1-64 characters` | Name is empty or too long | Use a 1-64 character name. |
| `parent_dn must be a tenant DN ... or an L3Out DN ...` | `parent_dn` doesn't match either DN shape | Pass a tenant DN (`uni/tn-{name}`) or an L3Out DN (`uni/tn-{name}/out-{name}`). |
| `... must be one of: combinable, global` (or similar enum error) | An enum field is outside its closed set | Use one of the documented values for that field. |
| `action_rule_profiles[*].additional_communities[*].set_criteria must be "append"` | `set_criteria` set to `"none"` or `"replace"` | Use `"append"` — the only value the live provider schema accepts for this resource. |
| Redistribute policy apply fails validating `l3_outside_dn` | The referenced L3Out does not exist yet | Create the L3Out first (or in the same apply); do not disable `validate_relation_dn`. |
| Context apply fails validating `set_rule` / `relation_rtctrl_rs_ctx_p_to_subj_p` | The referenced action rule profile or subject profile does not exist | Create the referenced object first (or in the same apply). |
| Profile exists but nothing changes in the fabric | No contexts and/or no `l3out_redistribute_policies` entry reference it | Add at least one context with an `action`, and a redistribute-policy binding naming this profile. |
| `Post ... 401` / authentication error | Provider not configured or wrong credentials | Configure the `aci` provider with valid credentials and `url`; prefer signature auth for automation. |

## 🔗 Related Docs

- Cisco ACI provider — [`aci_route_control_profile`](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs/resources/route_control_profile)
- Cisco ACI provider — [`aci_route_control_context`](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs/resources/route_control_context)
- Cisco ACI provider — [`aci_action_rule_profile`](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs/resources/action_rule_profile)
- Cisco ACI provider — [`aci_action_rule_additional_communities`](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs/resources/action_rule_additional_communities)
- Cisco ACI provider — [`aci_l3out_route_tag_policy`](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs/resources/l3out_route_tag_policy)
- Cisco ACI provider — [`aci_l3out_redistribute_policy`](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs/resources/l3out_redistribute_policy)
- Cisco ACI provider — [provider configuration & authentication](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs)
- Cisco APIC object model — classes `rtctrlProfile`, `rtctrlCtxP`, `rtctrlAttrP`, `rtctrlSetAddComm`,
  `l3extRouteTagPol`, and `l3extRsRedistributePol`.
- Sibling modules: `terraform-aci-tenant`, `terraform-aci-l3-outside`.
- This module's `SCOPE.md` — the cross-module contract.

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
