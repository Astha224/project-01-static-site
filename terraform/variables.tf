variable "aws_region" {
  description = "Primary AWS region"
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Globally unique S3 bucket name — must be lowercase, no underscores"
  type        = string
  default     = "asthagasthag-portfolio-site"
}

variable "project_name" {
  description = "Used as a prefix on resource tags"
  type        = string
  default     = "portfolio-static-site"
}
