locals {
  iam_change_events = [
    "DeleteGroupPolicy", "DeleteRolePolicy", "DeleteUserPolicy",
    "PutGroupPolicy", "PutRolePolicy", "PutUserPolicy",
    "CreatePolicy", "DeletePolicy", "CreatePolicyVersion", "DeletePolicyVersion",
    "AttachRolePolicy", "DetachRolePolicy", "AttachUserPolicy", "DetachUserPolicy",
    "AttachGroupPolicy", "DetachGroupPolicy",
    "PutRolePermissionsBoundary", "DeleteRolePermissionsBoundary",
    "PutUserPermissionsBoundary", "DeleteUserPermissionsBoundary",
    "CreateRole", "DeleteRole", "UpdateAssumeRolePolicy",
  ]

  # One normalised namespace, one metric name per control.
  detections = {
    root = {
      filter_name = "Root Account Usage"
      alarm_name  = "Signed in to root"
      metric      = "RootAccountUsage"
      description = "Any activity by the root user"
      pattern     = "{$.userIdentity.type = \"Root\" && $.userIdentity.invokedBy NOT EXISTS && $.eventType != \"AwsServiceEvent\" }"
    }
    unauthorized = {
      filter_name = "Unauthorized API calls"
      alarm_name  = "Unauthorized Api Calls"
      metric      = "UnauthorizedApiCalls"
      description = "Access-denied or unauthorized API calls anywhere in the organization"
      pattern     = "{ ($.errorCode = \"*UnauthorizedOperation\") || ($.errorCode = \"AccessDenied*\") }"
    }
    no_mfa = {
      filter_name = "Console Sign in Without MFA"
      alarm_name  = "No MFA on Signin"
      metric      = "SignInWithoutMFA"
      description = "Successful console sign-in by an IAM user without MFA"
      pattern     = "{ ($.eventName = \"ConsoleLogin\") && ($.additionalEventData.MFAUsed != \"Yes\") && ($.userIdentity.type = \"IAMUser\") && ($.responseElements.ConsoleLogin = \"Success\") }"
    }
    iam_changes = {
      filter_name = "IAMChanges"
      alarm_name  = "IAM policy and role changes"
      metric      = "IAMChanges"
      description = "IAM policy, role, and permission boundary changes"
      pattern     = "{ ${join(" || ", [for e in local.iam_change_events : "($.eventName=${e})"])} }"
    }
  }
}

resource "aws_sns_topic" "alerts" {
  #checkov:skip=CKV_AWS_26:Known gap. CloudWatch alarms cannot publish to a topic encrypted with the AWS managed key. Needs a customer-managed key policy for CloudWatch
  name = var.topic_name
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

resource "aws_cloudwatch_log_metric_filter" "this" {
  for_each = local.detections

  name           = each.value.filter_name
  log_group_name = var.log_group_name
  pattern        = each.value.pattern

  metric_transformation {
    name      = each.value.metric
    namespace = "CISBenchmark"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "this" {
  for_each = local.detections

  alarm_name        = each.value.alarm_name
  alarm_description = each.value.description

  namespace           = "CISBenchmark"
  metric_name         = each.value.metric
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"

  actions_enabled = each.key == "unauthorized" ? var.unauthorized_alarm_actions_enabled : true
  alarm_actions   = [aws_sns_topic.alerts.arn]
}