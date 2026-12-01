variable "aws_profile" {
  description = "AWS CLI profile Terraform runs as."
  type        = string
  default     = "personal"
}

variable "aws_region" {
  description = "Region of the backups bucket."
  type        = string
  default     = "us-east-2"
}

variable "backups_bucket_name" {
  description = "Name of the existing all-backups bucket (contains the account ID, so it lives in terraform.tfvars)."
  type        = string
}

variable "immich_backup_prefix" {
  description = "Folder in the backups bucket that holds the Immich restic repository. The Immich backup key can only touch this folder."
  type        = string
  default     = "immich"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9._-]*$", var.immich_backup_prefix))
    error_message = "Use a single folder name without slashes, e.g. \"immich\"."
  }
}
