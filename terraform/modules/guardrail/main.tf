resource "aws_organizations_policy" "protect_logging" {
  name = "Protect-logging"
  type = "SERVICE_CONTROL_POLICY"

  content = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "ProtectLoggingAndOrg"
      Effect = "Deny"
      Action = [
        "cloudtrail:StopLogging",
        "cloudtrail:DeleteTrail",
        "cloudtrail:UpdateTrail",
        "cloudtrail:PutEventSelectors",
        "config:StopConfigurationRecorder",
        "config:DeleteConfigurationRecorder",
        "config:DeleteDeliveryChannel",
        "organizations:LeaveOrganization",
      ]
      Resource = "*"
    }]
  })
}

# Created but not attached to anything yet.
resource "aws_organizations_policy" "deny_leave_close" {
  name        = "DenyLeaveAndCloseAccount"
  description = "Prevents member accounts from leaving the organization and self closure"
  type        = "SERVICE_CONTROL_POLICY"

  content = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Deny"
      Action   = ["organizations:LeaveOrganization", "account:CloseAccount"]
      Resource = "*"
    }]
  })
}

resource "aws_organizations_policy" "restrict_region" {
  name        = "Restrict-Region"
  description = "This ploicy restrict the region of the OU to just us-east-1 and eu-west-1" # typo kept so the plan stays clean
  type        = "SERVICE_CONTROL_POLICY"

  content = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "DenyOutsideApprovedRegions"
      Effect = "Deny"
      NotAction = [
        "iam:*", "organizations:*", "sts:*", "route53:*", "route53domains:*",
        "cloudfront:*", "waf:*", "wafv2:*", "support:*", "budgets:*", "ce:*",
        "health:*", "trustedadvisor:*", "account:*", "globalaccelerator:*", "shield:*",
      ]
      Resource  = "*"
      Condition = { StringNotEquals = { "aws:RequestedRegion" = ["eu-west-1", "us-east-1"] } }
    }]
  })
}

resource "aws_organizations_policy" "protect_s3_bpa" {
  name = "ProtectS3BlockPublicAccess"
  type = "SERVICE_CONTROL_POLICY"

  content = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid      = "ProtectS3BlockPublicAccess"
      Effect   = "Deny"
      Action   = ["s3:PutBucketPublicAccessBlock", "s3:PutAccountPublicAccessBlock"]
      Resource = "*"
      Condition = {
        ArnNotLike = { "aws:PrincipalArn" = "arn:aws:iam::*:role/*s3-block-public-access-fix-role-*" }
      }
    }]
  })
}

# ---------------------------------------------------------------- attachments
resource "aws_organizations_policy_attachment" "protect_logging_security" {
  policy_id = aws_organizations_policy.protect_logging.id
  target_id = var.security_ou_id
}
resource "aws_organizations_policy_attachment" "protect_logging_workload" {
  policy_id = aws_organizations_policy.protect_logging.id
  target_id = var.workload_ou_id
}
resource "aws_organizations_policy_attachment" "restrict_region_security" {
  policy_id = aws_organizations_policy.restrict_region.id
  target_id = var.security_ou_id
}
resource "aws_organizations_policy_attachment" "restrict_region_workload" {
  policy_id = aws_organizations_policy.restrict_region.id
  target_id = var.workload_ou_id
}
resource "aws_organizations_policy_attachment" "protect_s3_bpa_workload" {
  policy_id = aws_organizations_policy.protect_s3_bpa.id
  target_id = var.workload_ou_id
}