data "aws_ami" "ubuntu" {
  owners = ["099720109477"]
  filter {
    name   = "image-id"
    values = [var.ami_id]
  }
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-arm64-server-*"]
  }
  filter {
    name   = "architecture"
    values = ["arm64"]
  }
  filter {
    name   = "state"
    values = ["available"]
  }
}
resource "aws_instance" "host" {
  for_each                    = var.key_names
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  key_name                    = each.value
  subnet_id                   = module.network.subnets[each.key]
  vpc_security_group_ids      = [module.network.groups[each.key]]
  associate_public_ip_address = false
  iam_instance_profile        = aws_iam_instance_profile.host[each.key].name
  disable_api_termination     = true
  credit_specification {
    cpu_credits = "standard"
  }
  metadata_options {
    http_tokens                 = "required"
    http_endpoint               = "enabled"
    http_put_response_hop_limit = 1
  }
  root_block_device {
    volume_type = "gp3"
    volume_size = 20
    encrypted   = true
    tags        = { Name = "${local.name}-${each.key}-root" }
  }
  tags = { Name = "${local.name}-${each.key}", Role = each.key }
  lifecycle { prevent_destroy = true }
}
resource "aws_eip" "app" {
  domain     = "vpc"
  instance   = aws_instance.host["app"].id
  tags       = { Name = "${local.name}-app" }
  depends_on = [module.network]
}
resource "aws_ebs_volume" "data" {
  availability_zone = var.az
  type              = "gp3"
  size              = 50
  encrypted         = true
  final_snapshot    = true
  tags              = { Name = "${local.name}-pgdata", DataClass = "Persistent" }
  lifecycle { prevent_destroy = true }
}
resource "aws_volume_attachment" "data" {
  device_name  = "/dev/sdf"
  volume_id    = aws_ebs_volume.data.id
  instance_id  = aws_instance.host["db"].id
  force_detach = false
  lifecycle { prevent_destroy = true }
}
