variable "parent_dn" {
  type        = string
  description = <<-EOT
    Distinguished Name (DN) of the parent object this route control profile is
    created under (resource aci_route_control_profile, class rtctrlProfile).
    Wired to the profile's parent_dn. A route control profile can be scoped two
    ways in the ACI object model:

      - Under a tenant directly  — uni/tn-{name}                (e.g. module.tenant.id)
      - Under a tenant's L3Out   — uni/tn-{name}/out-{name}      (e.g. module.l3_outside.id)

    Required — a route control profile cannot exist outside a tenant.
  EOT

  validation {
    condition     = can(regex("^uni/tn-[^/]+$", var.parent_dn)) || can(regex("^uni/tn-[^/]+/out-[^/]+$", var.parent_dn))
    error_message = "parent_dn must be a tenant DN (uni/tn-{name}) or an L3Out DN (uni/tn-{name}/out-{name})."
  }
}

variable "tenant_dn" {
  type        = string
  description = <<-EOT
    Distinguished Name (DN) of the parent tenant (e.g. module.tenant.id, DN
    uni/tn-{name}). Used to scope this module's tenant-scoped sibling policies —
    action_rule_profiles and l3out_route_tag_policies — which are always
    tenant-scoped ACI objects even when the route control profile itself
    (parent_dn) is scoped under an L3Out rather than the tenant directly. When
    the profile is tenant-scoped, callers typically pass the same DN to both
    parent_dn and tenant_dn.
  EOT

  validation {
    condition     = can(regex("^uni/tn-[^/]+$", var.tenant_dn))
    error_message = "tenant_dn must be a tenant DN of the form uni/tn-{name}."
  }
}

variable "route_control_profile" {
  description = <<-EOT
    The route control profile to manage (resource aci_route_control_profile,
    class rtctrlProfile, DN uni/tn-{name}/prof-{name} or
    uni/tn-{name}/out-{name}/prof-{name}).

    A route control profile is a named route map in the ACI policy model. On its
    own it has no effect — it becomes active once a route_control_contexts entry
    gives it a match/action sequence and/or an l3out_redistribute_policies entry
    references it by name from an L3Out. The minimal call (only `name`) produces
    the safe object: the merge-oriented `combinable` type (rather than the
    overwrite-oriented `global` type) and `route_map_continue` off.

    object({
      name                        = string                                     # REQUIRED. Profile name; immutable — a change forces replacement. 1-64 chars.
      route_control_profile_type  = optional(string, "combinable")             # combinable | global. combinable merges with other route-map policy; global overwrites it.
      route_map_continue          = optional(bool, false)                      # Continue matching across sequences instead of stopping at the first match. Off by default.
      annotation                  = optional(string, "orchestrator:terraform") # ACI annotation marker; preserved so Terraform-managed objects are identifiable in APIC.
      name_alias                  = optional(string, null)                     # Display alias shown in the APIC GUI.
      description                 = optional(string, null)                     # Free-form description.
      owner_key                   = optional(string, null)                     # Client key for entity correlation.
      owner_tag                   = optional(string, null)                     # Client tag (e.g. who/what created the object).
      annotations                 = optional(map(string), {})                  # ACI tagAnnotation {key,value} pairs, given as a {key = value} map. Empty manages none.
      tags                        = optional(map(string), {})                  # ACI tagTag {key,value} pairs, given as a {key = value} map. Empty manages none.
    })
  EOT

  type = object({
    name                       = string
    route_control_profile_type = optional(string, "combinable")
    route_map_continue         = optional(bool, false)
    annotation                 = optional(string, "orchestrator:terraform")
    name_alias                 = optional(string, null)
    description                = optional(string, null)
    owner_key                  = optional(string, null)
    owner_tag                  = optional(string, null)
    annotations                = optional(map(string), {})
    tags                       = optional(map(string), {})
  })

  validation {
    condition     = length(var.route_control_profile.name) >= 1 && length(var.route_control_profile.name) <= 64
    error_message = "route_control_profile.name must be 1-64 characters (the ACI managed-object name limit)."
  }
  validation {
    condition     = can(regex("^[a-zA-Z0-9_.:-]+$", var.route_control_profile.name))
    error_message = "route_control_profile.name may contain only letters, digits, and the characters _ . : - (ACI naming rules; no spaces)."
  }
  validation {
    condition     = contains(["combinable", "global"], var.route_control_profile.route_control_profile_type)
    error_message = "route_control_profile.route_control_profile_type must be one of: combinable, global."
  }
}

variable "route_control_contexts" {
  description = <<-EOT
    Route-map sequences (contexts) under this profile (resource
    aci_route_control_context, class rtctrlCtxP, DN
    uni/tn-{...}/prof-{name}/ctx-{name}), as a map keyed by context name. Empty
    (the default) creates no contexts — and a profile with no contexts and no
    redistribute-policy reference has no effect in the fabric.

    map(object({
      action                             = optional(string, "permit")         # permit | deny. Whether routes matching this context are permitted or denied.
      order                              = optional(string, "0")              # Local execution order among this profile's contexts. Documented range 0-9 (not provider-enforced client-side).
      set_rule                           = optional(string, null)             # Name of an action_rule_profiles entry (or DN) whose set-actions apply when this context matches. null applies none.
      relation_rtctrl_rs_ctx_p_to_subj_p = optional(list(string), [])         # Names (or DNs) of subject profiles (rtctrlSubjP) whose match conditions trigger this context's action.
      annotation                         = optional(string, "orchestrator:terraform")
      name_alias                         = optional(string, null)
      description                        = optional(string, null)
    }))
  EOT

  type = map(object({
    action                             = optional(string, "permit")
    order                              = optional(string, "0")
    set_rule                           = optional(string, null)
    relation_rtctrl_rs_ctx_p_to_subj_p = optional(list(string), [])
    annotation                         = optional(string, "orchestrator:terraform")
    name_alias                         = optional(string, null)
    description                        = optional(string, null)
  }))
  default = {}

  validation {
    condition = alltrue([
      for k, c in var.route_control_contexts : length(k) >= 1 && length(k) <= 64 && can(regex("^[a-zA-Z0-9_.:-]+$", k))
    ])
    error_message = "Every route_control_contexts key must be 1-64 characters, matching ^[a-zA-Z0-9_.:-]+$ (ACI naming rules)."
  }
  validation {
    condition = alltrue([
      for k, c in var.route_control_contexts : contains(["permit", "deny"], c.action)
    ])
    error_message = "Every route_control_contexts[*].action must be one of: permit, deny."
  }
  validation {
    condition = alltrue([
      for k, c in var.route_control_contexts : can(tonumber(c.order)) && tonumber(c.order) >= 0 && tonumber(c.order) <= 9
    ])
    error_message = "Every route_control_contexts[*].order must be a numeric string from 0 to 9."
  }
}

variable "action_rule_profiles" {
  description = <<-EOT
    Tenant-scoped route-map set-action rule profiles (resource
    aci_action_rule_profile, class rtctrlAttrP, DN uni/tn-{name}/attr-{name}),
    as a map keyed by profile name. Invoked from a route_control_contexts entry
    by name via set_rule. Empty (the default) creates none.

    map(object({
      multipath                   = optional(bool, false)                     # Enable ECMP multipath set-action.
      next_hop_propagation        = optional(bool, false)                     # Propagate the original next hop instead of rewriting it.
      set_as_path_prepend_last_as = optional(number, null)                    # Count of times to prepend the last AS in the AS-path. null leaves the provider default.
      set_communities             = optional(map(string), {})                # {community = "<value>", criteria = "append"|"replace"}. Empty sets none.
      set_dampening                = optional(map(string), {})               # {half_life, reuse, suppress, max_suppress_time} (all minutes/counts as strings). Empty sets none.
      set_metric                   = optional(string, null)                  # Metric value to set. null leaves the provider default.
      set_metric_type               = optional(string, null)                  # ospf-type1 | ospf-type2 | null (provider default).
      set_next_hop                  = optional(string, null)                  # Next-hop address to set. null leaves the provider default.
      set_preference                = optional(string, null)                  # BGP local-preference value to set. null leaves the provider default.
      set_route_tag                 = optional(string, null)                  # Route-tag value to set. null leaves the provider default.
      set_weight                    = optional(string, null)                  # BGP weight value to set. null leaves the provider default.
      set_as_path_prepend_as         = optional(list(object({                  # Ordered AS-path-prepend entries (rendered as repeated set_as_path_prepend_as blocks).
        asn   = string                                                        # ASN to prepend. Documented range 0-2147483647.
        order = string                                                        # Prepend order. Documented range 0-31.
      })), [])
      annotation                     = optional(string, "orchestrator:terraform")
      name_alias                     = optional(string, null)
      description                    = optional(string, null)
      additional_communities = optional(map(object({                          # Additional BGP communities beyond set_communities, keyed by the community string itself.
        set_criteria = optional(string, "append")                             # append. The live provider schema accepts only "append" in this provider line.
        annotation   = optional(string, "orchestrator:terraform")
        name_alias   = optional(string, null)
        description  = optional(string, null)
      })), {})
    }))
  EOT

  type = map(object({
    multipath                   = optional(bool, false)
    next_hop_propagation        = optional(bool, false)
    set_as_path_prepend_last_as = optional(number, null)
    set_communities             = optional(map(string), {})
    set_dampening               = optional(map(string), {})
    set_metric                  = optional(string, null)
    set_metric_type             = optional(string, null)
    set_next_hop                = optional(string, null)
    set_preference              = optional(string, null)
    set_route_tag               = optional(string, null)
    set_weight                  = optional(string, null)
    set_as_path_prepend_as = optional(list(object({
      asn   = string
      order = string
    })), [])
    annotation  = optional(string, "orchestrator:terraform")
    name_alias  = optional(string, null)
    description = optional(string, null)
    additional_communities = optional(map(object({
      set_criteria = optional(string, "append")
      annotation   = optional(string, "orchestrator:terraform")
      name_alias   = optional(string, null)
      description  = optional(string, null)
    })), {})
  }))
  default = {}

  validation {
    condition = alltrue([
      for k, p in var.action_rule_profiles : length(k) >= 1 && length(k) <= 64 && can(regex("^[a-zA-Z0-9_.:-]+$", k))
    ])
    error_message = "Every action_rule_profiles key must be 1-64 characters, matching ^[a-zA-Z0-9_.:-]+$ (ACI naming rules)."
  }
  validation {
    condition = alltrue([
      for k, p in var.action_rule_profiles : p.set_metric_type == null || contains(["ospf-type1", "ospf-type2"], p.set_metric_type)
    ])
    error_message = "Every action_rule_profiles[*].set_metric_type must be null, \"ospf-type1\", or \"ospf-type2\"."
  }
  validation {
    condition = alltrue([
      for k, p in var.action_rule_profiles : p.set_as_path_prepend_last_as == null || p.set_as_path_prepend_last_as >= 0
    ])
    error_message = "Every action_rule_profiles[*].set_as_path_prepend_last_as must be null or a non-negative number."
  }
  validation {
    condition = alltrue([
      for k, p in var.action_rule_profiles : alltrue([
        for e in p.set_as_path_prepend_as : can(tonumber(e.asn)) && tonumber(e.asn) >= 0 && tonumber(e.asn) <= 2147483647
      ])
    ])
    error_message = "Every action_rule_profiles[*].set_as_path_prepend_as[*].asn must be numeric, 0-2147483647."
  }
  validation {
    condition = alltrue([
      for k, p in var.action_rule_profiles : alltrue([
        for e in p.set_as_path_prepend_as : can(tonumber(e.order)) && tonumber(e.order) >= 0 && tonumber(e.order) <= 31
      ])
    ])
    error_message = "Every action_rule_profiles[*].set_as_path_prepend_as[*].order must be numeric, 0-31."
  }
  validation {
    condition = alltrue([
      for k, p in var.action_rule_profiles : alltrue([
        for ck, cv in p.set_communities : contains(["community", "criteria"], ck)
      ])
    ])
    error_message = "Every action_rule_profiles[*].set_communities key must be one of: community, criteria."
  }
  validation {
    condition = alltrue([
      for k, p in var.action_rule_profiles :
      !contains(keys(p.set_communities), "criteria") || contains(["append", "replace"], p.set_communities["criteria"])
    ])
    error_message = "action_rule_profiles[*].set_communities[\"criteria\"], if set, must be \"append\" or \"replace\"."
  }
  validation {
    condition = alltrue([
      for k, p in var.action_rule_profiles : alltrue([
        for dk, dv in p.set_dampening : contains(["half_life", "reuse", "suppress", "max_suppress_time"], dk)
      ])
    ])
    error_message = "Every action_rule_profiles[*].set_dampening key must be one of: half_life, reuse, suppress, max_suppress_time."
  }
  validation {
    condition = alltrue([
      for k, p in var.action_rule_profiles : alltrue([
        for cck, ccv in p.additional_communities : ccv.set_criteria == "append"
      ])
    ])
    error_message = "Every action_rule_profiles[*].additional_communities[*].set_criteria must be \"append\" (the only value the live provider schema accepts)."
  }
}

variable "l3out_route_tag_policies" {
  description = <<-EOT
    Tenant-scoped route-tag policies (resource aci_l3out_route_tag_policy,
    class l3extRouteTagPol, DN uni/tn-{name}/rttag-{name}), as a map keyed by
    policy name. Used to mark or identify routes redistributed via this
    profile's l3out_redistribute_policies. Empty (the default) creates none.

    map(object({
      tag         = optional(string, null)                     # Tag number, 0-4294967295. null leaves the provider default (4294967295).
      annotation  = optional(string, "orchestrator:terraform")
      name_alias  = optional(string, null)
      description = optional(string, null)
    }))
  EOT

  type = map(object({
    tag         = optional(string, null)
    annotation  = optional(string, "orchestrator:terraform")
    name_alias  = optional(string, null)
    description = optional(string, null)
  }))
  default = {}

  validation {
    condition = alltrue([
      for k, p in var.l3out_route_tag_policies : length(k) >= 1 && length(k) <= 64 && can(regex("^[a-zA-Z0-9_.:-]+$", k))
    ])
    error_message = "Every l3out_route_tag_policies key must be 1-64 characters, matching ^[a-zA-Z0-9_.:-]+$ (ACI naming rules)."
  }
  validation {
    condition = alltrue([
      for k, p in var.l3out_route_tag_policies : p.tag == null || (can(tonumber(p.tag)) && tonumber(p.tag) >= 0 && tonumber(p.tag) <= 4294967295)
    ])
    error_message = "Every l3out_route_tag_policies[*].tag must be null or a numeric string from 0 to 4294967295."
  }
}

variable "l3out_redistribute_policies" {
  description = <<-EOT
    L3Out redistribute-policy bindings that reference this route control
    profile by name (resource aci_l3out_redistribute_policy, class
    l3extRsRedistributePol, DN
    uni/tn-{name}/out-{name}/rsredistributePol-[{profile}]-{source}), as a map
    keyed by a stable, caller-supplied natural key (e.g. "<l3out>-<source>").
    Each entry carries its own l3_outside_dn because the L3Out doing the
    redistribution need not be the same object as this profile's own parent_dn
    — a tenant-scoped profile can be referenced from any L3Out in the tenant.
    Empty (the default) creates no redistribute-policy bindings.

    map(object({
      l3_outside_dn = string                                     # REQUIRED. DN of the L3Out (uni/tn-{name}/out-{name}) this binding is created under.
      source        = string                                     # REQUIRED. attached-host | direct | static — the route source redistributed through this profile.
      annotation    = optional(string, "orchestrator:terraform")
      annotations   = optional(map(string), {})                  # ACI tagAnnotation {key,value} pairs, given as a {key = value} map. Empty manages none.
      tags          = optional(map(string), {})                  # ACI tagTag {key,value} pairs, given as a {key = value} map. Empty manages none.
    }))
  EOT

  type = map(object({
    l3_outside_dn = string
    source        = string
    annotation    = optional(string, "orchestrator:terraform")
    annotations   = optional(map(string), {})
    tags          = optional(map(string), {})
  }))
  default = {}

  validation {
    condition = alltrue([
      for k, r in var.l3out_redistribute_policies : can(regex("^uni/tn-[^/]+/out-[^/]+$", r.l3_outside_dn))
    ])
    error_message = "Every l3out_redistribute_policies[*].l3_outside_dn must be an L3Out DN of the form uni/tn-{name}/out-{name}."
  }
  validation {
    condition = alltrue([
      for k, r in var.l3out_redistribute_policies : contains(["attached-host", "direct", "static"], r.source)
    ])
    error_message = "Every l3out_redistribute_policies[*].source must be one of: attached-host, direct, static."
  }
}
