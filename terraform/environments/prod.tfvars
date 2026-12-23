# 🔴 prod - premium, zone + geo redundant, locked down.
#   terraform workspace select prod
#   terraform plan -var-file=environments/prod.tfvars

environment = "prod"

app_service_sku = "P1v3"
app_always_on   = true

storage_replication_type      = "GZRS"     # 3 zones here + a copy in a second region
storage_public_network_access = "Disabled" # a real workload would add a private endpoint
