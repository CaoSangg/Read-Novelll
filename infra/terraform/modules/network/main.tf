terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0, < 7.0"
    }
  }
}
variable "name" { type = string }
variable "az" { type = string }
variable "region" { type = string }
variable "admin_ip" { type = string }
variable "backup_arn" { type = string }
variable "db_role" { type = string }
