# Test fixture: how the Platform declares var.vcluster (pkg/autoscaling/terraform/terraform.go).
variable "vcluster" {
  type      = any
  sensitive = true
}
