terraform {
  required_providers {
    aws = {
      source = "opentofu/aws"
    }
  }
}

provider "aws" {
  region = var.region
  allowed_account_ids = [
    var.account_id
  ]

  default_tags {
    tags = {
      ManagedBy = "OpenTofu"
      Project   = "homelab"
      Domain    = "steamland"
      Layer     = "bootstrap"
    }
  }
}

