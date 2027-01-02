terraform {
  backend "s3" {
    bucket       = var.bucket_name
    key          = "tofu/bootstrap/terraform.tfstate"
    region       = var.region
    use_lockfile = true
  }
}

