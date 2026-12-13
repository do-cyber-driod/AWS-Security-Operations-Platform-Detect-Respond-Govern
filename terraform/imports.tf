import {
  to = module.logging.aws_kms_key.trail
  id = var.kms_key_id
}

import {
  to = module.logging.aws_kms_alias.trail
  id = "alias/TrailKey"
}

import {
  to = module.logging.aws_s3_bucket.logs
  id = var.log_bucket_name
}

import {
  to = module.logging.aws_s3_bucket_versioning.logs
  id = var.log_bucket_name
}

import {
  to = module.logging.aws_s3_bucket_public_access_block.logs
  id = var.log_bucket_name
}

import {
  to = module.logging.aws_s3_bucket_lifecycle_configuration.logs
  id = var.log_bucket_name
}

import {
  to = module.logging.aws_s3_bucket_policy.logs
  id = var.log_bucket_name
}
import {
  to = module.logging.aws_cloudwatch_log_group.trail
  id = var.cw_log_group_name
}

import {
  to = module.logging.aws_iam_role.trail_cloudwatch
  id = "TrailCloudWatch"
}

import {
  to = module.logging.aws_cloudtrail.org
  id = "arn:aws:cloudtrail:${var.region}:${var.management_account_id}:trail/${var.trail_name}"
}
import {
  to = module.logging.aws_iam_policy.trail_cloudwatch
  id = "arn:aws:iam::${var.management_account_id}:policy/service-role/Cloudtrail-CW-access-policy-TrackTrail-06a3601b-cf01-4ab3-bdc7-859d4597f128"
}

import {
  to = module.logging.aws_iam_role_policy_attachment.trail_cloudwatch
  id = "TrailCloudWatch/arn:aws:iam::${var.management_account_id}:policy/service-role/Cloudtrail-CW-access-policy-TrackTrail-06a3601b-cf01-4ab3-bdc7-859d4597f128"
}
import {
  to = module.detection.aws_sns_topic.alerts
  id = "arn:aws:sns:${var.region}:${var.management_account_id}:security-alerts"
}

import {
  to = module.detection.aws_sns_topic_subscription.email
  id = var.sns_subscription_arn
}

import {
  to = module.detection.aws_cloudwatch_log_metric_filter.this["root"]
  id = "${var.cw_log_group_name}:Root Account Usage"
}
import {
  to = module.detection.aws_cloudwatch_log_metric_filter.this["unauthorized"]
  id = "${var.cw_log_group_name}:Unauthorized API calls"
}
import {
  to = module.detection.aws_cloudwatch_log_metric_filter.this["no_mfa"]
  id = "${var.cw_log_group_name}:Console Sign in Without MFA"
}
import {
  to = module.detection.aws_cloudwatch_log_metric_filter.this["iam_changes"]
  id = "${var.cw_log_group_name}:IAMChanges"
}

import {
  to = module.detection.aws_cloudwatch_metric_alarm.this["root"]
  id = "Signed in to root"
}
import {
  to = module.detection.aws_cloudwatch_metric_alarm.this["unauthorized"]
  id = "Unauthorized Api Calls"
}
import {
  to = module.detection.aws_cloudwatch_metric_alarm.this["no_mfa"]
  id = "No MFA on Signin"
}
import {
  to = module.detection.aws_cloudwatch_metric_alarm.this["iam_changes"]
  id = "IAM policy and role changes"
}
import {
  to = module.response.aws_sns_topic.alerts
  id = "arn:aws:sns:${var.region}:${var.workload_account_id}:security-alerts"
}
import {
  to = module.response.aws_sns_topic_subscription.email
  id = var.workload_sns_subscription_arn
}
import {
  to = module.response.aws_cloudwatch_log_group.lambda
  id = "/aws/lambda/s3-block-public-access-fix"
}
import {
  to = module.response.aws_iam_role.lambda
  id = "s3-block-public-access-fix-role-eqzsiu83"
}
import {
  to = module.response.aws_iam_role_policy.remediation
  id = "s3-block-public-access-fix-role-eqzsiu83:lambdaPolicy"
}
import {
  to = module.response.aws_iam_policy.lambda_logs
  id = "arn:aws:iam::${var.workload_account_id}:policy/service-role/AWSLambdaBasicExecutionRole-3d340038-e7e6-4f95-9bc6-f8bbc80f8831"
}
import {
  to = module.response.aws_iam_role_policy_attachment.lambda_logs
  id = "s3-block-public-access-fix-role-eqzsiu83/arn:aws:iam::${var.workload_account_id}:policy/service-role/AWSLambdaBasicExecutionRole-3d340038-e7e6-4f95-9bc6-f8bbc80f8831"
}
import {
  to = module.response.aws_lambda_function.fix
  id = "s3-block-public-access-fix"
}
import {
  to = module.response.aws_cloudwatch_event_rule.guardduty_s3
  id = "guardduty-s3-bpa-disabled"
}
import {
  to = module.response.aws_iam_role.eventbridge_invoke
  id = "Amazon_EventBridge_Invoke_Lambda_278937464"
}
import {
  to = module.response.aws_iam_policy.eventbridge_invoke
  id = "arn:aws:iam::${var.workload_account_id}:policy/service-role/Amazon_EventBridge_Invoke_Lambda_278937464"
}
import {
  to = module.response.aws_iam_role_policy_attachment.eventbridge_invoke
  id = "Amazon_EventBridge_Invoke_Lambda_278937464/arn:aws:iam::${var.workload_account_id}:policy/service-role/Amazon_EventBridge_Invoke_Lambda_278937464"
}
import {
  to = module.response.aws_cloudwatch_event_target.lambda
  id = "guardduty-s3-bpa-disabled/Idb8823a37-28ca-4a71-b7c9-d7637ad83f4e"
}
import {
  to = module.guardrail.aws_organizations_policy.protect_logging
  id = var.scp_protect_logging_id
}
import {
  to = module.guardrail.aws_organizations_policy.deny_leave_close
  id = var.scp_deny_leave_close_id
}
import {
  to = module.guardrail.aws_organizations_policy.restrict_region
  id = var.scp_restrict_region_id
}
import {
  to = module.guardrail.aws_organizations_policy.protect_s3_bpa
  id = var.scp_protect_s3_bpa_id
}
import {
  to = module.guardrail.aws_organizations_policy_attachment.protect_logging_security
  id = "${var.security_ou_id}:${var.scp_protect_logging_id}"
}
import {
  to = module.guardrail.aws_organizations_policy_attachment.protect_logging_workload
  id = "${var.workload_ou_id}:${var.scp_protect_logging_id}"
}
import {
  to = module.guardrail.aws_organizations_policy_attachment.restrict_region_security
  id = "${var.security_ou_id}:${var.scp_restrict_region_id}"
}
import {
  to = module.guardrail.aws_organizations_policy_attachment.restrict_region_workload
  id = "${var.workload_ou_id}:${var.scp_restrict_region_id}"
}
import {
  to = module.guardrail.aws_organizations_policy_attachment.protect_s3_bpa_workload
  id = "${var.workload_ou_id}:${var.scp_protect_s3_bpa_id}"
}
import {
  to = module.logging.aws_s3_bucket_server_side_encryption_configuration.logs
  id = var.log_bucket_name
}