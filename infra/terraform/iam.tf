resource "aws_iam_role" "host" {
  for_each = var.key_names
  name     = "${local.name}-${each.key}"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "sts:AssumeRole", Principal = { Service = "ec2.amazonaws.com" } }]
  })
}
resource "aws_iam_instance_profile" "host" {
  for_each = aws_iam_role.host
  name     = each.value.name
  role     = each.value.name
}
locals {
  token = {
    Effect    = "Allow"
    Action    = "ecr:GetAuthorizationToken"
    Resource  = "*"
    Condition = { StringEquals = { "aws:RequestedRegion" = var.region } }
  }
}
resource "aws_iam_role_policy" "pull" {
  role = aws_iam_role.host["app"].id
  name = "pull"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [local.token, {
      Effect   = "Allow"
      Action   = ["ecr:BatchCheckLayerAvailability", "ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer"]
      Resource = aws_ecr_repository.app.arn
    }]
  })
}
resource "aws_iam_role_policy" "backup" {
  role = aws_iam_role.host["db"].id
  name = "backup"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = ["s3:PutObject", "s3:GetObject", "s3:GetObjectVersion", "s3:AbortMultipartUpload"]
      Resource  = "${aws_s3_bucket.backup.arn}/postgres/*"
      Condition = { StringEquals = { "aws:SourceVpce" = module.network.endpoint } }
    }]
  })
}
data "aws_iam_openid_connect_provider" "github" {
  count = var.enable_publisher ? 1 : 0
  url   = "https://token.actions.githubusercontent.com"
}
resource "aws_iam_role" "publisher" {
  count = var.enable_publisher ? 1 : 0
  name  = "${local.name}-publish"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = data.aws_iam_openid_connect_provider.github[0].arn }
      Condition = { StringEquals = {
        "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        "token.actions.githubusercontent.com:sub" = "repo:CaoSangg/Read-Novelll:environment:publish-${var.environment}"
      } }
    }]
  })
}
resource "aws_iam_role_policy" "publish" {
  count = var.enable_publisher ? 1 : 0
  role  = aws_iam_role.publisher[0].id
  name  = "publish"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [local.token, {
      Effect   = "Allow"
      Action   = ["ecr:BatchCheckLayerAvailability", "ecr:InitiateLayerUpload", "ecr:UploadLayerPart", "ecr:CompleteLayerUpload", "ecr:PutImage", "ecr:BatchGetImage", "ecr:DescribeImages", "ecr:DescribeImageScanFindings"]
      Resource = aws_ecr_repository.app.arn
    }]
  })
}
