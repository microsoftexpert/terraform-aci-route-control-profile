output "id" {
  description = <<-EOT
    Distinguished Name (DN) of the route control profile —
    uni/tn-{name}/prof-{name} (tenant-scoped) or
    uni/tn-{name}/out-{name}/prof-{name} (L3Out-scoped). This is the primary
    cross-module reference for anything that needs to name this profile's DN
    directly.
  EOT
  value       = aci_route_control_profile.this.id
}

output "name" {
  description = <<-EOT
    The route control profile name (rtctrlProfile.name). This is the value an
    L3Out redistribute policy elsewhere references via route_control_profile_name.
  EOT
  value       = aci_route_control_profile.this.name
}

output "route_control_context_dns" {
  description = "Map of context name => context DN (rtctrlCtxP) for every managed route control context."
  value       = { for k, r in aci_route_control_context.this : k => r.id }
}

output "action_rule_profile_dns" {
  description = "Map of action-rule-profile name => DN (rtctrlAttrP) for every managed action rule profile."
  value       = { for k, r in aci_action_rule_profile.this : k => r.id }
}

output "action_rule_additional_community_dns" {
  description = "Map of \"profile::community\" => DN (rtctrlSetAddComm) for every managed additional BGP community."
  value       = { for k, r in aci_action_rule_additional_communities.this : k => r.id }
}

output "l3out_route_tag_policy_dns" {
  description = "Map of route-tag-policy name => DN (l3extRouteTagPol) for every managed L3Out route-tag policy."
  value       = { for k, r in aci_l3out_route_tag_policy.this : k => r.id }
}

output "l3out_redistribute_policy_dns" {
  description = "Map of redistribute-policy key => DN (l3extRsRedistributePol) for every managed L3Out redistribute-policy binding."
  value       = { for k, r in aci_l3out_redistribute_policy.this : k => r.id }
}
