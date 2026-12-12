variable "region" {
  type    = string
  default = "us-east-1"
}

variable "management_account_id" { type = string }
variable "security_account_id" { type = string }
variable "workload_account_id" { type = string }

variable "log_bucket_name" { type = string }
variable "trail_name" { type = string }
variable "kms_key_id" { type = string }
variable "cw_log_group_name" { type = string }
variable "alert_email" { type = string }
variable "sns_subscription_arn" { type = string }
variable "workload_sns_subscription_arn" { type = string }
variable "security_ou_id" { type = string }
variable "workload_ou_id" { type = string }
variable "scp_protect_logging_id" { type = string }
variable "scp_deny_leave_close_id" { type = string }
variable "scp_restrict_region_id" { type = string }
variable "scp_protect_s3_bpa_id" { type = string }
variable "unauthorized_alarm_actions_enabled" { type = bool }