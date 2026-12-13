locals {
  cidrs = { app = "10.0.1.0/24", db = "10.0.2.0/24" }
}
resource "aws_vpc" "this" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = var.name }
}
resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = var.name }
}
resource "aws_subnet" "this" {
  for_each                = local.cidrs
  vpc_id                  = aws_vpc.this.id
  availability_zone       = var.az
  cidr_block              = each.value
  map_public_ip_on_launch = false
  tags                    = { Name = "${var.name}-${each.key}" }
}
resource "aws_route_table" "this" {
  for_each = local.cidrs
  vpc_id   = aws_vpc.this.id
  tags     = { Name = "${var.name}-${each.key}" }
}
resource "aws_route_table_association" "this" {
  for_each       = aws_subnet.this
  subnet_id      = each.value.id
  route_table_id = aws_route_table.this[each.key].id
}
resource "aws_route" "internet" {
  route_table_id         = aws_route_table.this["app"].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}
resource "aws_vpc_endpoint" "backup" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${var.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.this["db"].id]
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = "*"
      Condition = { ArnEquals = { "aws:PrincipalArn" = var.db_role } }
      Action    = ["s3:PutObject", "s3:GetObject", "s3:GetObjectVersion", "s3:AbortMultipartUpload"]
      Resource  = "${var.backup_arn}/postgres/*"
    }]
  })
  tags = { Name = "${var.name}-s3" }
}
output "subnets" { value = { for k, s in aws_subnet.this : k => s.id } }
output "groups" { value = { for k, s in aws_security_group.this : k => s.id } }
output "endpoint" { value = aws_vpc_endpoint.backup.id }
