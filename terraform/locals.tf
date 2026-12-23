locals {
  # The workspace is the environment: dev, staging or prod.
  environment = terraform.workspace
  name_suffix = "${var.workload}-${local.environment}"

  tags = {
    environment = local.environment
    managed_by  = "terraform"
    workload    = var.workload
    workspace   = terraform.workspace
  }
}
