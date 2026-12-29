data "aws_iam_policy_document" "tofu_trust_policy" {
  statement {
    actions = [
      "sts:AssumeRole"
    ]

    principals {
      type = "AWS"
      identifiers = [
        "arn:aws:iam::${var.account_id}:root"
      ]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:PrincipalArn"
      values = [
        "arn:aws:iam::${var.account_id}:role/aws-reserved/sso.amazonaws.com/*Administrator*"
      ]
    }
  }
}

data "aws_iam_policy_document" "tofu_state_policy" {
  statement {
    sid = "ListBucket"

    actions = [
      "s3:ListBucket"
    ]

    resources = [
      aws_s3_bucket.homelab.arn
    ]
  }

  statement {
    sid = "ModifyBucketKeys"

    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject"
    ]

    resources = [
      "${aws_s3_bucket.homelab.arn}/tofu/bootstrap/*",
      "${aws_s3_bucket.homelab.arn}/tofu/platform/*",
      "${aws_s3_bucket.homelab.arn}/tofu/kubernetes/*"
    ]
  }
}

resource "aws_iam_role" "tofu_state" {
  name               = "lab-tofu-role"
  assume_role_policy = data.aws_iam_policy_document.tofu_trust_policy.json
}

resource "aws_iam_role_policy" "tofu_state" {
  name   = "lab-tofu-role-policy"
  role   = aws_iam_role.tofu_state.id
  policy = data.aws_iam_policy_document.tofu_state_policy.json
}
