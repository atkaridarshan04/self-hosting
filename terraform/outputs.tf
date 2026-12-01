output "backups_bucket_arn" {
  description = "ARN of the shared backups bucket."
  value       = module.backups_bucket.arn
}

output "immich_backup_restic_repository" {
  description = "Value for RESTIC_REPOSITORY in immich/backup/backup.env."
  value       = "s3:s3.${module.backups_bucket.region}.amazonaws.com/${module.backups_bucket.id}/${var.immich_backup_prefix}"
}

output "immich_backup_create_access_key_command" {
  description = "Run once after apply, then copy AccessKeyId and SecretAccessKey into immich/backup/backup.env."
  value       = "aws iam create-access-key --user-name ${module.immich_backup_user.name} --profile ${var.aws_profile}"
}
