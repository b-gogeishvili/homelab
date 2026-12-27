data "aws_iam_policy_document" "tofu_state_policy" {
  statement {
    actions = ["s3:ListBucket"]

    resources = [
      aws_s3_bucket.homelab.arn
    ]
  }

  statement {
    actions = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]

    resources = [
      "${aws_s3_bucket.homelab.arn}/tofu/bootstrap/*",
      "${aws_s3_bucket.homelab.arn}/tofu/platform/*",
      "${aws_s3_bucket.homelab.arn}/tofu/cluster/*"
    ]
  }
}

resource "aws_iam_role" "tofu_state" {
  name               = "lab-tofu-role-ec1"
  assume_role_policy = data.aws_iam_policy_document.tofu_state_policy.json
}
