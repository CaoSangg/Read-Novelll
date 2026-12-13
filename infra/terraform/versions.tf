terraform {
  required_version = ">= 1.10.0, < 2.0.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  # Configure the separately bootstrapped state bucket before any real plan.
  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_id]
  default_tags {
    tags = {
      Project     = "S-ReadNovel"
      Environment = var.environment
      ManagedBy   = "Terraform"
      Owner       = "CaoSangg"
      Phase       = "1.5"
    }
  }
}
module "network" {
  source     = "./modules/network"
  name       = local.name
  az         = var.az
  region     = var.region
  admin_ip   = var.admin_ip
  backup_arn = aws_s3_bucket.backup.arn
  db_role    = aws_iam_role.host["db"].arn
}
