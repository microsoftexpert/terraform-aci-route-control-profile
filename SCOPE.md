# SCOPE.md — terraform-aci-route-control-profile

## Design intent

Manage a Cisco ACI **route control profile** (`aci_route_control_profile`, class `rtctrlProfile`) together
with the route-map policy objects that give it meaning as one coherent unit: the contexts (sequences) that
match and act on routes, the action-rule profiles (and their additional BGP communities) those contexts set,
the L3Out route-tag policy used to mark redistributed routes, and the L3Out redistribute policies that bind
one or more L3Outs to this profile by name. A route-control profile is a route map with no useful behavior
on its own — its contexts, the rules they invoke, and the L3Outs that redistribute through it are what turn
it into working route-control policy — so this module keeps that whole route-map unit authored, versioned,
and reviewed atomically. The parent tenant, the parent L3Out (when the profile is L3Out-scoped), and any
subject profiles referenced by a context are owned elsewhere and consumed by reference.

## In scope

- `aci_route_control_profile.this` — the route control profile (single keystone), including the metadata
  tail (`annotation`, `name_alias`, `description`, `owner_key`, `owner_tag`), the `annotations` / `tags`
  key-value lists, `route_control_profile_type`, and `route_map_continue`.
- `aci_route_control_context.this` — route-map sequences under the profile, `for_each` over a typed
  `route_control_contexts` map keyed by context name.
- `aci_action_rule_profile.this` — tenant-scoped route-map set-action rule profiles invoked by contexts via
  `set_rule`, `for_each` over a typed `action_rule_profiles` map keyed by name.
- `aci_action_rule_additional_communities.this` — additional BGP communities under an action-rule profile,
  `for_each` over the flattened `additional_communities` nested inside each `action_rule_profiles` entry,
  keyed by profile name + community.
- `aci_l3out_route_tag_policy.this` — tenant-scoped route-tag policies used to mark/identify redistributed
  routes, `for_each` over a typed `l3out_route_tag_policies` map keyed by name.
- `aci_l3out_redistribute_policy.this` — per-L3Out redistribution bindings that reference this profile by
  name, `for_each` over a typed `l3out_redistribute_policies` map keyed by a caller-supplied natural key
  (each entry carries its own `l3_outside_dn`, independent of this profile's own `parent_dn`).

## Out of scope / consumed by DN

- The parent tenant or parent L3Out (`parent_dn` / `tenant_dn`) — owned by `terraform-aci-tenant` or
  `terraform-aci-l3-outside` and consumed here as required parent DN inputs.
- Any subject profile (`rtctrlSubjP`) referenced by a context's
  `relation_rtctrl_rs_ctx_p_to_subj_p` — owned by its own module/resource and consumed **by name**.
- Any L3Out referenced by `l3out_redistribute_policies[*].l3_outside_dn` — owned by
  `terraform-aci-l3-outside` and consumed by DN; this module does not create L3Outs.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `parent_dn` | string (DN) | terraform-aci-tenant (tenant-scoped profile) or terraform-aci-l3-outside (L3Out-scoped profile) |
| `tenant_dn` | string (DN) | terraform-aci-tenant |
| `route_control_profile` | object({...}) | caller (name + type + metadata tail) |
| `route_control_contexts` | map(object({...})) | caller |
| `action_rule_profiles` | map(object({...})) | caller |
| `l3out_route_tag_policies` | map(object({...})) | caller |
| `l3out_redistribute_policies[*].l3_outside_dn` | string (DN) | terraform-aci-l3-outside |

## 🔑 Required APIC Roles & Privileges

- Role `tenant-admin` (or a custom role with **tenant-networking** / **tenant-ext-protocol-policy** write
  privilege) scoped to the tenant's security domain, to create/modify the profile, its contexts, its action
  rule profiles, and its route-tag policy.
- Role with **L3 external management** write privilege scoped to the tenant's security domain, to create the
  redistribute-policy bindings under each referenced L3Out.
- **Read** on any subject profile referenced by a context's `relation_rtctrl_rs_ctx_p_to_subj_p`.

## Cisco ACI Prerequisites

- A reachable APIC (`ACI_URL`) whose version is compatible with the `~> 2.20` provider, configured and
  authenticated by the caller (never in this module); in production, `insecure = false` with proper CA trust.
- The parent tenant exists; if `parent_dn` targets an L3Out, that L3Out already exists.
- Every L3Out named in `l3out_redistribute_policies[*].l3_outside_dn` already exists — a redistribute policy
  cannot be created under an L3Out that is not yet provisioned.
- Any subject profile referenced by `route_control_contexts[*].relation_rtctrl_rs_ctx_p_to_subj_p` exists.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Route control profile DN (`uni/tn-{name}/prof-{name}` or `uni/tn-{name}/out-{name}/prof-{name}`) | l3-outside module (redistribute-policy wiring), audits |
| `name` | Route control profile name | l3out redistribute policies (referenced by name), composition / audit |
| `route_control_context_dns` | Map of context name → context DN | audits / downstream reference |
| `action_rule_profile_dns` | Map of action-rule-profile name → DN | audits / downstream reference |
| `action_rule_additional_community_dns` | Map of `profile::community` → DN | audits / downstream reference |
| `l3out_route_tag_policy_dns` | Map of route-tag-policy name → DN | audits / downstream reference |
| `l3out_redistribute_policy_dns` | Map of redistribute-policy key → DN | audits / downstream reference |

## Provider gotchas

- `route_control_profile.name` is immutable (force-new) — a rename replaces the profile and everything
  addressed relative to its DN (its contexts).
- The parent is wired through `parent_dn`, the current attribute on `aci_route_control_profile` — this
  provider line exposes no deprecated `tenant_dn` alternative on this resource.
- `aci_route_control_profile` and `aci_l3out_redistribute_policy` are migrated (plugin-framework) resources:
  `annotations` / `tags` are typed `{key, value}` lists, assigned with `=`, not HCL blocks.
- `aci_route_control_context`, `aci_action_rule_profile`, and `aci_action_rule_additional_communities` are
  classic (SDKv2) resources: `relation_rtctrl_rs_ctx_p_to_subj_p` is a flat set-valued attribute, and
  `aci_action_rule_profile.set_as_path_prepend_as` is a genuine nested `block` (not an assignable attribute) —
  this module renders it with a `dynamic` block.
- Live-schema verification found `aci_action_rule_additional_communities.set_criteria` accepts only
  `"append"` in this provider line, even though its published documentation also lists `"none"` and
  `"replace"`; the live schema wins and this module validates against `"append"` only.
- A route control profile is a route map with no effect until something references it: a context with an
  `action` (and usually a `set_rule`), and/or an `l3out_redistribute_policy` naming it from an L3Out.
- `l3out_redistribute_policies[*]` are keyed independently of `parent_dn` because a profile's contexts can be
  redistributed into from any L3Out in the tenant, not only the L3Out the profile itself may be scoped under.
- `validate_relation_dn` (provider default `true`) fails apply if a context's `set_rule` /
  `relation_rtctrl_rs_ctx_p_to_subj_p`, or a redistribute policy's `l3_outside_dn`, references an object that
  does not exist.

## Design decisions

- Per this module suite's composite convention, the keystone is `aci_route_control_profile.this`; every
  child collection is a `for_each` map keyed by a stable natural key (context name, action-rule-profile
  name, community, route-tag-policy name, or a caller-supplied redistribute-policy key) — never `count`.
- Per this suite's type-is-the-contract convention, `additional_communities` nested inside
  `action_rule_profiles` is flattened in `main.tf` into a single keyed map so a nested child collection still
  addresses stably under `for_each`.
- Per this suite's secure-by-default convention, `route_control_profile_type` defaults to the narrower
  `combinable` (merge behavior) rather than `global` (which overwrites other route-map policy), and
  `route_map_continue` defaults to `false`.
- Per this suite's scope convention, tenant-scoped children (action-rule profiles, the route-tag policy) take
  the module's own `tenant_dn`, while `l3out_redistribute_policies[*]` take their own `l3_outside_dn` per
  entry — because those objects' real ACI parents differ from the profile's own `parent_dn`.
- Per this suite's identity convention, the profile `id` (its DN) is emitted first, followed by `name` (the
  value redistribute policies elsewhere reference), then maps of every child DN.
