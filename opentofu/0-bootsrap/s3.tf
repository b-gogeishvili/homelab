resource "aws_s3_bucket" "homelab" {
  bucket = "lab-tofu-s3-ec1"
}

resource "aws_s3_bucket_versioning" "homelab_versioning" {
  bucket = aws_s3_bucket.homelab.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "homelab_access" {
  bucket                  = aws_s3_bucket.homelab.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
