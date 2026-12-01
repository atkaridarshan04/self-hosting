output "name" {
  description = "IAM user name."
  value       = aws_iam_user.this.name
}

output "arn" {
  description = "IAM user ARN."
  value       = aws_iam_user.this.arn
}

output "policy_arn" {
  description = "ARN of the attached managed policy."
  value       = aws_iam_policy.this.arn
}
