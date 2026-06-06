# Project 01 — Static Website Hosting on AWS

Host a portfolio website on S3, served globally via CloudFront CDN over HTTPS — fully provisioned with Terraform.

## Architecture

```
Browser → CloudFront (HTTPS, CDN, edge cache) → S3 (private bucket, OAC)
```

| Layer | Service | Purpose |
|---|---|---|
| DNS / URL | CloudFront domain | `*.cloudfront.net` HTTPS URL, no custom domain needed |
| CDN | CloudFront | Global edge caching, HTTPS termination, HTTP→HTTPS redirect |
| Security | Origin Access Control (OAC) | Only CloudFront can read from S3 — direct bucket access denied |
| Storage | S3 | Private bucket, versioning enabled, all public access blocked |
| IaC | Terraform | All resources provisioned as code, zero manual console clicks |

## Why OAC over OAI?

OAC (Origin Access Control) is the modern replacement for OAI (Origin Access Identity), which AWS deprecated in 2022. OAC signs every CloudFront → S3 request using SigV4, so S3 can cryptographically verify the request came from your specific distribution — not just any CloudFront distribution.

## Project Structure

```
project-01-static-site/
├── terraform/
│   ├── providers.tf      # AWS provider (us-east-1), version pins
│   ├── variables.tf      # bucket_name, project_name, region
│   ├── main.tf           # S3, public access block, versioning, OAC, CloudFront, bucket policy
│   └── outputs.tf        # cloudfront_url, distribution_id, bucket_name
└── website/
    └── index.html        # Portfolio site
```

## Deploy from Scratch

### Prerequisites
- Terraform >= 1.3.0
- AWS CLI v2, configured with `aws configure`
- IAM user with S3, CloudFront, and ACM permissions

### 1 — Provision infrastructure

```bash
cd terraform/
terraform init
terraform plan
terraform apply
```

Terraform creates: S3 bucket → public access block → versioning → OAC → CloudFront distribution → bucket policy. CloudFront deployment takes ~5 minutes.

### 2 — Upload website files

```bash
aws s3 sync ../website/ s3://$(terraform output -raw s3_bucket_name)/ \
  --exclude "*" \
  --include "*.html" \
  --content-type "text/html; charset=utf-8"
```

### 3 — Invalidate CloudFront cache

```bash
aws cloudfront create-invalidation \
  --distribution-id $(terraform output -raw cloudfront_distribution_id) \
  --paths "/*"
```

### 4 — Open the site

```bash
terraform output cloudfront_url
```

## Updating the Site

Every time you change website files, repeat steps 2 and 3 above. The invalidation clears the 24-hour edge cache immediately so visitors see the new version without waiting for TTL to expire.

## Key Design Decisions

**Private S3 bucket** — all four public access block flags enabled. S3 never serves files directly; only CloudFront can read them via OAC. A direct request to the S3 URL returns `AccessDenied`.

**TTL = 86400s (24hrs)** — files are cached at CloudFront edge locations for 24 hours. Fast for visitors, low S3 request cost. Use cache invalidation on every deploy to clear stale copies.

**`bucket_regional_domain_name` not website endpoint** — OAC only works with the regional S3 REST endpoint. Using the S3 website endpoint breaks OAC and results in 403 errors.

**`content-type` on upload** — set explicitly on `aws s3 sync`. Without it, S3 may auto-detect `.html` as `binary/octet-stream`, causing browsers to download files instead of rendering them.

## Cost Estimate

| Service | Free Tier | Beyond Free Tier |
|---|---|---|
| S3 storage | 5 GB free | ~$0.023/GB/month |
| S3 requests | 20,000 GET free | ~$0.0004/1000 requests |
| CloudFront | 1 TB transfer + 10M requests free | ~$0.0085/GB |
| ACM certificate | Always free | — |

**Estimated monthly cost for a portfolio site: $0** (well within free tier)

## Teardown

```bash
# Empty the bucket first (Terraform can't delete a non-empty bucket)
aws s3 rm s3://$(terraform output -raw s3_bucket_name) --recursive

# Destroy all resources
terraform destroy
```

## What I Learned

- How CloudFront edge caching works and the role of TTL vs cache invalidation
- OAC vs OAI — why SigV4 signing is more secure than the legacy identity model
- Why the ACM certificate must be in `us-east-1` regardless of the S3 bucket region
- Terraform provider aliasing for multi-region deployments
- The difference between S3's regional REST endpoint and website endpoint, and why it matters for OAC
