resource "aws_security_group" "this" {
  for_each    = local.cidrs
  name        = "${var.name}-${each.key}"
  description = "Explicit rules for ${each.key}"
  vpc_id      = aws_vpc.this.id
  tags        = { Name = "${var.name}-${each.key}" }
}
resource "aws_vpc_security_group_ingress_rule" "app" {
  for_each          = { http = 80, https = 443, admin = 22 }
  security_group_id = aws_security_group.this["app"].id
  ip_protocol       = "tcp"
  from_port         = each.value
  to_port           = each.value
  cidr_ipv4         = each.key == "admin" ? "${var.admin_ip}/32" : "0.0.0.0/0"
  description       = each.key
}
resource "aws_vpc_security_group_egress_rule" "updates" {
  for_each          = { http = 80, https = 443 }
  security_group_id = aws_security_group.this["app"].id
  ip_protocol       = "tcp"
  from_port         = each.value
  to_port           = each.value
  cidr_ipv4         = "0.0.0.0/0"
  description       = "Package mirrors, ACME and registries"
}
resource "aws_vpc_security_group_ingress_rule" "db" {
  for_each                     = { jump = 22, postgres = 5432 }
  security_group_id            = aws_security_group.this["db"].id
  referenced_security_group_id = aws_security_group.this["app"].id
  ip_protocol                  = "tcp"
  from_port                    = each.value
  to_port                      = each.value
  description                  = each.key
}
resource "aws_vpc_security_group_egress_rule" "to_db" {
  for_each                     = { jump = 22, postgres = 5432 }
  security_group_id            = aws_security_group.this["app"].id
  referenced_security_group_id = aws_security_group.this["db"].id
  ip_protocol                  = "tcp"
  from_port                    = each.value
  to_port                      = each.value
  description                  = each.key
}
resource "aws_vpc_security_group_egress_rule" "backup" {
  security_group_id = aws_security_group.this["db"].id
  prefix_list_id    = aws_vpc_endpoint.backup.prefix_list_id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  description       = "Regional S3 only"
}
