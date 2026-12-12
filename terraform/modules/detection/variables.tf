variable "log_group_name" { type = string }
variable "alert_email" { type = string }

variable "topic_name" {
  type    = string
  default = "security-alerts"
}
variable "unauthorized_alarm_actions_enabled" {
  type    = bool
  default = true
}