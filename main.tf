# ── Keystone: the route control profile ─────────────────────────────────────────
# The route control profile (rtctrlProfile) is a named route map; its id is the
# Distinguished Name uni/tn-{name}/prof-{name} (tenant-scoped) or
# uni/tn-{name}/out-{name}/prof-{name} (L3Out-scoped). `name` is immutable — a
# change forces a new profile. The parent is wired through parent_dn (the
# current attribute on this migrated resource).
resource "aci_route_control_profile" "this" {
  parent_dn = var.parent_dn
  name      = var.route_control_profile.name

  route_control_profile_type = var.route_control_profile.route_control_profile_type
  route_map_continue         = var.route_control_profile.route_map_continue ? "yes" : "no"

  annotation  = var.route_control_profile.annotation
  name_alias  = var.route_control_profile.name_alias
  description = var.route_control_profile.description
  owner_key   = var.route_control_profile.owner_key
  owner_tag   = var.route_control_profile.owner_tag

  # ACI metadata lists (tagAnnotation / tagTag). Accepted as {key = value} maps
  # for ergonomics and converted to the provider's {key, value} object shape.
  # Left null when empty so the module never fights provider-computed state.
  annotations = length(var.route_control_profile.annotations) > 0 ? [
    for k, v in var.route_control_profile.annotations : { key = k, value = v }
  ] : null
  tags = length(var.route_control_profile.tags) > 0 ? [
    for k, v in var.route_control_profile.tags : { key = k, value = v }
  ] : null
}

# ── Children: route-map sequences (contexts) ────────────────────────────────────
# One aci_route_control_context (rtctrlCtxP, classic resource) per entry, keyed
# by context name so inserts/removals never churn the whole set. Each context is
# created under the profile via route_control_profile_dn = the profile's own DN.
resource "aci_route_control_context" "this" {
  for_each = var.route_control_contexts

  route_control_profile_dn = aci_route_control_profile.this.id
  name                     = each.key

  action                             = each.value.action
  order                              = each.value.order
  set_rule                           = each.value.set_rule
  relation_rtctrl_rs_ctx_p_to_subj_p = each.value.relation_rtctrl_rs_ctx_p_to_subj_p

  annotation  = each.value.annotation
  name_alias  = each.value.name_alias
  description = each.value.description
}

# ── Children: tenant-scoped action rule profiles ─────────────────────────────────
# aci_action_rule_profile (rtctrlAttrP, classic resource) is a tenant-scoped
# object — its own real ACI parent is the tenant (tenant_dn), not this profile's
# parent_dn — invoked from a context above by name via set_rule.
resource "aci_action_rule_profile" "this" {
  for_each = var.action_rule_profiles

  tenant_dn = var.tenant_dn
  name      = each.key

  multipath                   = each.value.multipath ? "yes" : "no"
  next_hop_propagation        = each.value.next_hop_propagation ? "yes" : "no"
  set_as_path_prepend_last_as = each.value.set_as_path_prepend_last_as == null ? null : tostring(each.value.set_as_path_prepend_last_as)
  set_communities             = length(each.value.set_communities) > 0 ? each.value.set_communities : null
  set_dampening               = length(each.value.set_dampening) > 0 ? each.value.set_dampening : null
  set_metric                  = each.value.set_metric
  set_metric_type             = each.value.set_metric_type
  set_next_hop                = each.value.set_next_hop
  set_preference              = each.value.set_preference
  set_route_tag               = each.value.set_route_tag
  set_weight                  = each.value.set_weight

  annotation  = each.value.annotation
  name_alias  = each.value.name_alias
  description = each.value.description

  # set_as_path_prepend_as is a genuine nested configuration block on this
  # classic resource (not an assignable typed attribute) — rendered dynamically,
  # keyed by asn+order so ordering in state stays stable.
  dynamic "set_as_path_prepend_as" {
    for_each = { for e in each.value.set_as_path_prepend_as : "${e.asn}-${e.order}" => e }
    content {
      asn   = set_as_path_prepend_as.value.asn
      order = set_as_path_prepend_as.value.order
    }
  }
}

# ── Grandchildren: additional BGP communities under each action rule profile ────
# aci_action_rule_additional_communities (rtctrlSetAddComm, classic resource) is
# nested under an action rule profile. The nested additional_communities map on
# each action_rule_profiles entry is flattened here into one stably-keyed map so
# the nested collection still addresses cleanly under for_each.
locals {
  action_rule_additional_communities = merge([
    for profile_key, profile in var.action_rule_profiles : {
      for community, entry in profile.additional_communities :
      "${profile_key}::${community}" => merge(entry, {
        profile_key = profile_key
        community   = community
      })
    }
  ]...)
}

resource "aci_action_rule_additional_communities" "this" {
  for_each = local.action_rule_additional_communities

  action_rule_profile_dn = aci_action_rule_profile.this[each.value.profile_key].id
  community              = each.value.community
  set_criteria           = each.value.set_criteria

  annotation  = each.value.annotation
  name_alias  = each.value.name_alias
  description = each.value.description
}

# ── Children: tenant-scoped L3Out route-tag policies ─────────────────────────────
# aci_l3out_route_tag_policy (l3extRouteTagPol, classic resource) is likewise
# tenant-scoped (tenant_dn), used to mark routes redistributed through this
# profile's l3out_redistribute_policies below.
resource "aci_l3out_route_tag_policy" "this" {
  for_each = var.l3out_route_tag_policies

  tenant_dn = var.tenant_dn
  name      = each.key
  tag       = each.value.tag

  annotation  = each.value.annotation
  name_alias  = each.value.name_alias
  description = each.value.description
}

# ── Children: per-L3Out redistribute-policy bindings ─────────────────────────────
# aci_l3out_redistribute_policy (l3extRsRedistributePol, migrated resource) binds
# an L3Out to this profile by name. Its real ACI parent is the referenced L3Out
# (each entry's own l3_outside_dn), independent of this profile's own parent_dn —
# route_control_profile_name is auto-wired to this keystone's name.
resource "aci_l3out_redistribute_policy" "this" {
  for_each = var.l3out_redistribute_policies

  parent_dn                  = each.value.l3_outside_dn
  route_control_profile_name = aci_route_control_profile.this.name
  source                     = each.value.source

  annotation = each.value.annotation
  annotations = length(each.value.annotations) > 0 ? [
    for k, v in each.value.annotations : { key = k, value = v }
  ] : null
  tags = length(each.value.tags) > 0 ? [
    for k, v in each.value.tags : { key = k, value = v }
  ] : null
}
