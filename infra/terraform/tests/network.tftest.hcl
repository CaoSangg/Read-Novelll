mock_provider "aws" {}
run "isolated_database" {
  command = plan
  module {
    source = "./modules/network"
  }
  variables {
    name       = "test"
    az         = "ap-southeast-1a"
    region     = "ap-southeast-1"
    admin_ip   = "192.0.2.4"
    db_role    = "arn:aws:iam::123456789012:role/db"
    backup_arn = "arn:aws:s3:::example-backup"
  }
  assert {
    condition     = aws_vpc.this.cidr_block == "10.0.0.0/16" && aws_subnet.this["db"].cidr_block == "10.0.2.0/24" && aws_subnet.this["app"].cidr_block == "10.0.1.0/24" && alltrue([for s in aws_subnet.this : s.availability_zone == var.az && !s.map_public_ip_on_launch])
    error_message = "Require disjoint subnets within the same AZ."
  }
  assert {
    condition     = aws_vpc_security_group_ingress_rule.app["admin"].cidr_ipv4 == "192.0.2.4/32" && toset([for r in aws_vpc_security_group_ingress_rule.app : r.from_port if r.cidr_ipv4 == "0.0.0.0/0"]) == toset([80, 443])
    error_message = "Only public HTTP and HTTPS are allowed."
  }
  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.db) == 2 && alltrue([for r in aws_vpc_security_group_ingress_rule.db : r.cidr_ipv4 == null && r.cidr_ipv6 == null && contains([22, 5432], r.from_port) && r.from_port == r.to_port]) && aws_vpc_endpoint.backup.vpc_endpoint_type == "Gateway" && aws_vpc_security_group_egress_rule.backup.to_port == 443
    error_message = "Database access must use SG references and an S3 Gateway."
  }
}
