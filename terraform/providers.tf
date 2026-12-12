provider "aws" {
  alias               = "management"
  profile             = "default"
  region              = var.region
  allowed_account_ids = [var.management_account_id]
}

provider "aws" {
  alias               = "security"
  profile             = "security-logging"
  region              = var.region
  allowed_account_ids = [var.security_account_id]
}

provider "aws" {
  alias               = "workload"
  profile             = "workload"
  region              = var.region
  allowed_account_ids = [var.workload_account_id]
}