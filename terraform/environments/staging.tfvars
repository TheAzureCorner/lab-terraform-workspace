# 🟡 staging - close to prod, so testing here means something.
#   terraform workspace select -or-create staging
#   terraform plan -var-file=environments/staging.tfvars

environment = "staging"

app_service_sku = "B2"
app_always_on   = true

storage_replication_type      = "GRS" # a copy in a second region
storage_public_network_access = "Enabled"
