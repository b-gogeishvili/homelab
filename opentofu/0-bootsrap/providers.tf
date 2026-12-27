terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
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

