# No access keys here, so secrets stay out of state. Create them with `aws iam create-access-key`.

resource "aws_iam_user" "this" {
  name = var.name
  path = var.path
  tags = var.tags
}

resource "aws_iam_policy" "this" {
  name        = "${var.name}-policy"
  path        = var.path
  description = var.policy_description
  policy      = var.policy_json
  tags        = var.tags
}

resource "aws_iam_user_policy_attachment" "this" {
  user       = aws_iam_user.this.name
  policy_arn = aws_iam_policy.this.arn
}
