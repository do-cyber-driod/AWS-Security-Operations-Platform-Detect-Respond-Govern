variable "region" { type = string }
variable "account_id" { type = string }
variable "alert_email" { type = string }

variable "bucket_prefix" {
  type    = string
  default = "dh-cyber-fake-bucket-"
}

# Matches the deployed function. If validate rejects it, run: terraform init -upgrade
variable "lambda_runtime" {
  type    = string
  default = "python3.15"
}