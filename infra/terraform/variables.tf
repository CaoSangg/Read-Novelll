variable "region" {
  type = string
  validation {
    condition     = contains(["ap-southeast-1", "us-east-1"], var.region)
    error_message = "Choose an approved candidate after checking account restrictions."
  }
}
variable "account_id" {
  type = string
  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "Specify the reviewed AWS account ID."
  }
}
variable "az" {
  type = string
  validation {
    condition     = can(regex("^${var.region}[a-z]$", var.az))
    error_message = "Both subnets and the data volume must use one AZ in the selected region."
  }
}
variable "environment" {
  type = string
  validation {
    condition     = contains(["lab", "production"], var.environment)
    error_message = "Select lab or production explicitly."
  }
}
variable "instance_type" {
  type    = string
  default = "t4g.small"
  validation {
    condition     = var.instance_type == "t4g.small"
    error_message = "Review capacity and cost before changing the baseline."
  }
}
variable "ami_id" {
  type = string
  validation {
    condition     = can(regex("^ami-[0-9a-f]{17}$", var.ami_id))
    error_message = "Pin a regional Canonical Noble ARM64 AMI."
  }
}
variable "admin_ip" {
  type        = string
  description = "Single approved public IPv4 address without a mask."
  validation {
    condition     = can(cidrnetmask("${var.admin_ip}/32")) && !can(regex("^(0|10|127|169\\.254|172\\.(1[6-9]|2[0-9]|3[01])|192\\.168)\\.", var.admin_ip))
    error_message = "Provide one administrative public IPv4, never a CIDR."
  }
}
variable "key_names" {
  type = object({ app = string, db = string })
  validation {
    condition     = var.key_names.app != var.key_names.db && alltrue([for k in values(var.key_names) : length(trimspace(k)) > 0])
    error_message = "Use two distinct pre-approved EC2 key pair names."
  }
}
variable "budget_email" {
  type        = string
  default     = null
  description = "Null disables account-wide budget creation. Confirm billing access first."
}
variable "enable_publisher" {
  type        = bool
  default     = false
  description = "Requires a pre-existing, audited GitHub OIDC provider and protected environment."
}
locals {
  name = "readnovel-${var.environment}"
}
