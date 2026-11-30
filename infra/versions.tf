terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
  }
}

provider "aws" {
  region = "eu-north-1"

  # tag every resource created by this stack
  default_tags {
    tags = {
      project    = "ley-lab"
      managed_by = "terraform"
    }
  }
}
