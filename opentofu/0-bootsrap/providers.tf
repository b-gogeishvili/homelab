terraform {
  required_providers {
    aws = {
      source = "opentofu/aws"
    }
  }
}

provider "aws" {
  region = "eu-central-1"

  default_tags {
    tags = {
      ManagedBy = "OpenTofu"
      Project   = "homelab"
      Domain    = "steamland"
      Layer     = "bootstrap"
    }
  }
}

