terraform {
  required_version = ">= 1.10, < 2"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

variable "account_id" {
  type = string
  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "AWS 계정 번호를 확인하세요."
  }
}

locals {
  region = "ap-northeast-2"
}

provider "aws" {
  region              = local.region
  profile             = "woongs_full"
  allowed_account_ids = [var.account_id]
  default_tags {
    tags = {
      Project   = "hanip"
      Component = "studio-delivery"
      ManagedBy = "Terraform"
    }
  }
}
