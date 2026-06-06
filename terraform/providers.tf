terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Primary provider — us-east-1 (default for all resources including ACM + CloudFront)
provider "aws" {
  region = var.aws_region
}

# Aliased provider — ap-south-1 (Mumbai) if you need region-specific resources later
provider "aws" {
  alias  = "ap_south_1"
  region = "ap-south-1"
}
