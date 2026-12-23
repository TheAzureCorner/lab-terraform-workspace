# 🔵 dev - cheap and open, for trying things out.
#   terraform workspace select -or-create dev
#   terraform plan -var-file=environments/dev.tfvars

environment = "dev"

app_service_sku = "F1" # free
app_always_on   = false

storage_replication_type      = "LRS"
storage_public_network_access = "Enabled"
