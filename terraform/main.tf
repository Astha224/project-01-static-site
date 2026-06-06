# ─────────────────────────────────────────────
# S3 BUCKET
# ─────────────────────────────────────────────

resource "aws_s3_bucket" "portfolio" {
  bucket = var.bucket_name

  tags = {
    Project = var.project_name
  }
}

# Block ALL public access — objects are served only via CloudFront
resource "aws_s3_bucket_public_access_block" "portfolio" {
  bucket = aws_s3_bucket.portfolio.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning — good practice, lets you roll back accidental overwrites
resource "aws_s3_bucket_versioning" "portfolio" {
  bucket = aws_s3_bucket.portfolio.id

  versioning_configuration {
    status = "Enabled"
  }
}


# ─────────────────────────────────────────────
# CLOUDFRONT ORIGIN ACCESS CONTROL (OAC)
# ─────────────────────────────────────────────

# OAC is the modern replacement for OAI (deprecated by AWS).
# It signs requests from CloudFront to S3 using SigV4, so S3 can
# verify the request genuinely came from your CloudFront distribution.
resource "aws_cloudfront_origin_access_control" "portfolio" {
  name                              = "${var.project_name}-oac"
  description                       = "OAC for portfolio S3 bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"   # always sign every request
  signing_protocol                  = "sigv4"
}


# ─────────────────────────────────────────────
# CLOUDFRONT DISTRIBUTION
# ─────────────────────────────────────────────

resource "aws_cloudfront_distribution" "portfolio" {
  enabled             = true
  is_ipv6_enabled     = true
  default_root_object = "index.html"
  comment             = "${var.project_name} distribution"

  # S3 as the origin — note: use the bucket's regional domain name, NOT the website endpoint
  origin {
    domain_name              = aws_s3_bucket.portfolio.bucket_regional_domain_name
    origin_id                = "S3-${var.bucket_name}"
    origin_access_control_id = aws_cloudfront_origin_access_control.portfolio.id
  }

  # Default cache behaviour — redirect HTTP to HTTPS
  default_cache_behavior {
    target_origin_id       = "S3-${var.bucket_name}"
    viewer_protocol_policy = "redirect-to-https"  # never serve plain HTTP
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true  # gzip/brotli compression — faster page loads

    forwarded_values {
      query_string = false
      cookies {
        forward = "none"
      }
    }

    # Cache for 1 day by default; after you upload new files, run a cache invalidation
    min_ttl     = 0
    default_ttl = 86400
    max_ttl     = 31536000
  }

  # Serve from all CloudFront edge locations globally
  price_class = "PriceClass_All"

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  # HTTPS viewer certificate — using CloudFront's default cert (free, no domain needed)
  viewer_certificate {
    cloudfront_default_certificate = true
  }

  tags = {
    Project = var.project_name
  }

  depends_on = [aws_s3_bucket_public_access_block.portfolio]
}


# ─────────────────────────────────────────────
# S3 BUCKET POLICY — allow only CloudFront OAC
# ─────────────────────────────────────────────

data "aws_iam_policy_document" "cloudfront_oac_access" {
  statement {
    sid    = "AllowCloudFrontServicePrincipal"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.portfolio.arn}/*"]

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.portfolio.arn]
    }
  }
}

resource "aws_s3_bucket_policy" "portfolio" {
  bucket = aws_s3_bucket.portfolio.id
  policy = data.aws_iam_policy_document.cloudfront_oac_access.json

  depends_on = [aws_s3_bucket_public_access_block.portfolio]
}
