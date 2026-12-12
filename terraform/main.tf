module "logging" {
  source = "./modules/logging"

  providers = {
    aws.security   = aws.security
    aws.management = aws.management
  }

  region                = var.region
  log_bucket_name       = var.log_bucket_name
  trail_name            = var.trail_name
  management_account_id = var.management_account_id
  security_account_id   = var.security_account_id
  workload_account_id   = var.workload_account_id
  cw_log_group_name     = var.cw_log_group_name
}
module "detection" {
  source = "./modules/detection"

  providers = {
    aws = aws.management
  }

  log_group_name                     = module.logging.log_group_name
  alert_email                        = var.alert_email
  unauthorized_alarm_actions_enabled = var.unauthorized_alarm_actions_enabled
}
module "response" {
  source = "./modules/response"

  providers = {
    aws = aws.workload
  }

  region      = var.region
  account_id  = var.workload_account_id
  alert_email = var.alert_email
}
module "guardrail" {
  source = "./modules/guardrail"

  providers = {
    aws = aws.management
  }

  security_ou_id = var.security_ou_id
  workload_ou_id = var.workload_ou_id
}