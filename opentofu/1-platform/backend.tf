terraform {
  backend "s3" {
    bucket       = "lab-tofu-s3-ec1"
    key          = "tofu/platform/terraform.tfstate"
    region       = "eu-central-1"
    profile      = "lab"
    use_lockfile = true
  }
}

