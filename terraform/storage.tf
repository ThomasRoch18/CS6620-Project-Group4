# ---------------------------------------
# S3 Artifact Storage
# ---------------------------------------

resource "aws_s3_bucket" "artifacts" {
  bucket = local.resource_names.artifacts_bucket

  tags = {
    Name = "${var.project_name}-artifacts"
  }
}

# Enable bucket versioning
resource "aws_s3_bucket_versioning" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Enable S3-managed encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Prevent public access
resource "aws_s3_bucket_public_access_block" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ---------------------------------------
# DynamoDB Job Tracking
# ---------------------------------------

resource "aws_dynamodb_table" "jobs" {
  name         = local.resource_names.jobs_table
  billing_mode = "PAY_PER_REQUEST"

  hash_key = "scanId"

  attribute {
    name = "scanId"
    type = "S"
  }

  attribute {
    name = "teamId"
    type = "S"
  }

  attribute {
    name = "createdAt"
    type = "S"
  }

  attribute {
    name = "activeStatus"
    type = "S"
  }

  attribute {
    name = "updatedAt"
    type = "S"
  }

  global_secondary_index {
    name            = "GSI1"
    hash_key        = "teamId"
    range_key       = "createdAt"
    projection_type = "ALL"
  }

  global_secondary_index {
    name            = "GSI2"
    hash_key        = "activeStatus"
    range_key       = "updatedAt"
    projection_type = "KEYS_ONLY"
  }

  stream_enabled   = true
  stream_view_type = "NEW_AND_OLD_IMAGES"

  ttl {
    attribute_name = "ttl"
    enabled        = true
  }

  tags = {
    Name = local.resource_names.jobs_table
  }
}
