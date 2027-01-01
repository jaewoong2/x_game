locals {
  prefix = "studio/v1"
}

resource "aws_s3_bucket" "assets" {
  bucket = "hanip-studio-${var.account_id}-${local.region}"
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_public_access_block" "assets" {
  bucket                  = aws_s3_bucket.assets.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "assets" {
  bucket = aws_s3_bucket.assets.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "assets" {
  bucket = aws_s3_bucket.assets.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_cloudfront_origin_access_control" "studio" {
  name                              = "hanip-studio"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

data "aws_cloudfront_cache_policy" "optimized" {
  name = "Managed-CachingOptimized"
}

resource "aws_cloudfront_distribution" "studio" {
  enabled             = true
  is_ipv6_enabled     = true
  comment             = "hanip studio assets"
  price_class         = "PriceClass_200"
  http_version        = "http2and3"
  wait_for_deployment = true

  origin {
    origin_id                = "studio-s3"
    domain_name              = aws_s3_bucket.assets.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.studio.id
  }

  default_cache_behavior {
    target_origin_id       = "studio-s3"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    viewer_protocol_policy = "https-only"
    cache_policy_id        = data.aws_cloudfront_cache_policy.optimized.id
    compress               = false
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }
}

resource "aws_s3_bucket_policy" "assets" {
  bucket     = aws_s3_bucket.assets.id
  depends_on = [aws_s3_bucket_public_access_block.assets]
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "ReadStudioFromThisDistribution"
      Effect    = "Allow"
      Principal = { Service = "cloudfront.amazonaws.com" }
      Action    = "s3:GetObject"
      Resource  = "${aws_s3_bucket.assets.arn}/${local.prefix}/*"
      Condition = { StringEquals = { "AWS:SourceArn" = aws_cloudfront_distribution.studio.arn } }
    }]
  })
}

output "delivery" {
  value = {
    bucket          = aws_s3_bucket.assets.id
    region          = local.region
    distribution_id = aws_cloudfront_distribution.studio.id
    prefix          = local.prefix
    origin          = "https://${aws_cloudfront_distribution.studio.domain_name}/${local.prefix}"
  }
}
