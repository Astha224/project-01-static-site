output "cloudfront_url" {
  description = "Your live website URL — open this in a browser after deploy"
  value       = "https://${aws_cloudfront_distribution.portfolio.domain_name}"
}

output "cloudfront_distribution_id" {
  description = "Distribution ID — needed for cache invalidations after file updates"
  value       = aws_cloudfront_distribution.portfolio.id
}

output "s3_bucket_name" {
  description = "S3 bucket name — used in the aws s3 sync upload command"
  value       = aws_s3_bucket.portfolio.id
}

output "s3_bucket_arn" {
  description = "S3 bucket ARN"
  value       = aws_s3_bucket.portfolio.arn
}
