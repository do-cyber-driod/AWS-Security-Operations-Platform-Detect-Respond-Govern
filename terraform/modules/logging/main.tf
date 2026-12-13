# The organization ID is looked up, so nobody has to type it from a screenshot.
data "aws_organizations_organization" "current" {
  provider = aws.management
}

locals {
  org_id    = data.aws_organizations_organization.current.id
  trail_arn = "arn:aws:cloudtrail:${var.region}:${var.management_account_id}:trail/${var.trail_name}"
}

# ---------------------------------------------------------------- KMS
resource "aws_kms_key" "trail" {
  provider = aws.security

  enable_key_rotation = true

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "key-consolepolicy-3"
    Statement = [
      {
        Sid       = "Enable IAM User Permissions"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${var.security_account_id}:root" }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "AllowCloudTrailEncrypt"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "kms:GenerateDataKey*"
        Resource  = "*"
        Condition = {
          StringEquals = { "aws:SourceArn" = local.trail_arn }
          StringLike = {
            "kms:EncryptionContext:aws:cloudtrail:arn" = [
              "arn:aws:cloudtrail:*:${var.management_account_id}:trail/*",
              "arn:aws:cloudtrail:*:${var.security_account_id}:trail/*",
              "arn:aws:cloudtrail:*:${var.workload_account_id}:trail/*",
            ]
          }
        }
      },
      {
        Sid       = "AllowCloudTrailDescribeKey"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "kms:DescribeKey"
        Resource  = "*"
      },
    ]
  })
}

resource "aws_kms_alias" "trail" {
  provider      = aws.security
  name          = "alias/TrailKey"
  target_key_id = aws_kms_key.trail.key_id
}

# ---------------------------------------------------------------- S3 log bucket
resource "aws_s3_bucket" "logs" {
  #checkov:skip=CKV2_AWS_62:No consumers need object event notifications
  #checkov:skip=CKV_AWS_18:Known gap. Server access logging needs a dedicated access-log bucket. Planned
  #checkov:skip=CKV_AWS_144:Known gap. Cross-region replication is out of scope for a single-region lab
  provider = aws.security
  bucket   = var.log_bucket_name
}

resource "aws_s3_bucket_versioning" "logs" {
  provider = aws.security
  bucket   = aws_s3_bucket.logs.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "logs" {
  provider = aws.security
  bucket   = aws_s3_bucket.logs.id

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "logs" {
  provider = aws.security
  bucket   = aws_s3_bucket.logs.id

  transition_default_minimum_object_size = "all_storage_classes_128K"

  rule {
    id     = "After 90  days" # two spaces, matching the deployed rule exactly
    status = "Enabled"

    filter {}

    transition {
      days          = 90
      storage_class = "GLACIER_IR"
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

resource "aws_s3_bucket_policy" "logs" {
  provider = aws.security
  bucket   = aws_s3_bucket.logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "CloudTrailAclCheck"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "s3:GetBucketAcl"
        Resource  = "arn:aws:s3:::${var.log_bucket_name}"
        Condition = { StringEquals = { "aws:SourceArn" = local.trail_arn } }
      },
      {
        Sid       = "CloudTrailWrite"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource = [
          "arn:aws:s3:::${var.log_bucket_name}/AWSLogs/${var.management_account_id}/*",
          "arn:aws:s3:::${var.log_bucket_name}/AWSLogs/${local.org_id}/*",
        ]
        Condition = {
          StringEquals = {
            "aws:SourceArn" = local.trail_arn
            "s3:x-amz-acl"  = "bucket-owner-full-control"
          }
        }
      },
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          "arn:aws:s3:::${var.log_bucket_name}",
          "arn:aws:s3:::${var.log_bucket_name}/*",
        ]
        Condition = { Bool = { "aws:SecureTransport" = "false" } }
      },
    ]
  })
}
# ---------------------------------------------------------------- CloudWatch Logs delivery (management account)
resource "aws_cloudwatch_log_group" "trail" {
  #checkov:skip=CKV_AWS_158:Known gap. Needs a dedicated customer-managed key and a CloudWatch Logs key policy. Planned
  provider          = aws.management
  name              = var.cw_log_group_name
  retention_in_days = 365
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  provider = aws.security
  bucket   = aws_s3_bucket.logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.trail.arn
    }
  }
}

resource "aws_iam_role" "trail_cloudwatch" {
  provider    = aws.management
  name        = "TrailCloudWatch"
  path        = "/service-role/"
  description = "Role for config CloudWatchLogs for trail TrackTrail"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "cloudtrail.amazonaws.com" }
      Action    = "sts:AssumeRole"
      Condition = {
        StringEquals = {
          "aws:SourceAccount" = var.management_account_id
          "aws:SourceArn"     = local.trail_arn
        }
      }
    }]
  })
}

# ---------------------------------------------------------------- Organization trail
resource "aws_cloudtrail" "org" {
  #checkov:skip=CKV_AWS_252:Delivery problems are caught by CloudWatch alarms so no SNS notification is needed
  provider = aws.management

  name                          = var.trail_name
  s3_bucket_name                = aws_s3_bucket.logs.id
  include_global_service_events = true
  is_multi_region_trail         = true
  is_organization_trail         = true
  enable_log_file_validation    = true
  kms_key_id                    = aws_kms_key.trail.arn

  cloud_watch_logs_group_arn = "${aws_cloudwatch_log_group.trail.arn}:*"
  cloud_watch_logs_role_arn  = aws_iam_role.trail_cloudwatch.arn

  advanced_event_selector {
    name = "Management events selector"
    field_selector {
      field  = "eventCategory"
      equals = ["Management"]
    }
  }

  depends_on = [aws_s3_bucket_policy.logs]
}
# ---------------------------------------------------------------- CloudWatch Logs delivery policy
locals {
  cw_policy_name = "Cloudtrail-CW-access-policy-TrackTrail-06a3601b-cf01-4ab3-bdc7-859d4597f128"
  log_group_arn  = "arn:aws:logs:${var.region}:${var.management_account_id}:log-group:${var.cw_log_group_name}"
}

resource "aws_iam_policy" "trail_cloudwatch" {
  provider    = aws.management
  name        = local.cw_policy_name
  path        = "/service-role/"
  description = "Policy for config CloudWatchLogs for trail TrackTrail, created by CloudTrail console"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AWSCloudTrailCreateLogStream2014110"
        Effect = "Allow"
        Action = ["logs:CreateLogStream"]
        Resource = [
          "${local.log_group_arn}:log-stream:${var.management_account_id}_CloudTrail_${var.region}*",
          "${local.log_group_arn}:log-stream:${local.org_id}_*",
        ]
      },
      {
        Sid    = "AWSCloudTrailPutLogEvents20141101"
        Effect = "Allow"
        Action = ["logs:PutLogEvents"]
        Resource = [
          "${local.log_group_arn}:log-stream:${var.management_account_id}_CloudTrail_${var.region}*",
          "${local.log_group_arn}:log-stream:${local.org_id}_*",
        ]
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "trail_cloudwatch" {
  provider   = aws.management
  role       = aws_iam_role.trail_cloudwatch.name
  policy_arn = aws_iam_policy.trail_cloudwatch.arn
}