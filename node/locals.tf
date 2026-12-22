locals {
  vcluster_name      = nonsensitive(var.vcluster.instance.metadata.name)
  vcluster_namespace = nonsensitive(var.vcluster.instance.metadata.namespace)

  cluster_tag = {
    format("kubernetes.io/cluster/%s", local.vcluster_name) = "owned"
  }

  infrastructure = var.vcluster.networkEnvironment.outputs.infrastructure

  private_subnet_ids = nonsensitive(local.infrastructure["private_subnet_ids"])

  # Zones the node claim asks for. Karpenter adds a topology.kubernetes.io/zone requirement
  # when a pod is pinned to a zone, for example by an EBS volume. Empty means no preference.
  requested_zones = nonsensitive(distinct(flatten([
    for r in try(var.vcluster.nodeClaim.spec.requirements, []) : try(r.values, [])
    if try(r.key, "") == "topology.kubernetes.io/zone" && try(r.operator, "In") == "In"
  ])))

  # Without a zone request every subnet qualifies, so the pick is the same as before.
  eligible_subnet_ids = length(local.requested_zones) == 0 ? local.private_subnet_ids : [
    for id in local.private_subnet_ids : id
    if contains(local.requested_zones, data.aws_subnet.private[id].availability_zone)
  ]

  # null when no subnet is in a requested zone; the aws_instance precondition reports it.
  subnet_id             = try(local.eligible_subnet_ids[random_integer.subnet_index.result], null)
  instance_type         = nonsensitive(var.vcluster.nodeType.spec.properties["instance-type"])
  security_group_id     = nonsensitive(local.infrastructure["security_group_id"])
  user_data             = var.vcluster.userData != "" ? var.vcluster.userData : null
  instance_profile_name = nonsensitive(local.infrastructure["instance_profile_name"])
}
