mock_provider "aws" {}

variables {
  account_id  = "123456789012"
  environment = "lab"
  region      = "us-east-1"
  az          = "us-east-1a"
  ami_id      = "ami-0123456789abcdef0"
  admin_ip    = "192.0.2.10"
  key_names   = { app = "test-app", db = "test-db" }
}

run "baseline" {
  command = plan
  assert {
    condition     = length(aws_instance.host) == 2 && alltrue([for h in aws_instance.host : !h.associate_public_ip_address && h.metadata_options[0].http_tokens == "required" && h.root_block_device[0].encrypted]) && aws_eip.app.domain == "vpc"
    error_message = "Require IMDSv2, encrypted roots, no automatically assigned public IPs and an App EIP."
  }
  assert {
    condition     = aws_ebs_volume.data.encrypted && aws_ebs_volume.data.size == 50 && aws_ebs_volume.data.availability_zone == var.az && !aws_volume_attachment.data.force_detach
    error_message = "Unsafe PostgreSQL volume."
  }
  assert {
    condition     = length(aws_iam_role.publisher) == 0 && length(aws_budgets_budget.monthly) == 0 && aws_ecr_repository.app.image_tag_mutability == "IMMUTABLE" && aws_s3_bucket_public_access_block.backup.block_public_policy
    error_message = "Optional integrations must be off, backups private and release tags immutable."
  }
}
run "invalid_admin" {
  command = plan
  variables { admin_ip = "0.0.0.0/0" }
  expect_failures = [var.admin_ip]
}
run "wrong_region" {
  command = plan
  variables { az = "ap-southeast-1a" }
  expect_failures = [var.az]
}
run "reviewed_integrations" {
  command = plan
  variables {
    enable_publisher = true
    budget_email     = "alerts@example.invalid"
  }
  assert {
    condition     = length(aws_iam_role.publisher) == 1 && one(aws_budgets_budget.monthly[0].notification).threshold == 80
    error_message = "Check optional publisher and budget threshold."
  }
}
