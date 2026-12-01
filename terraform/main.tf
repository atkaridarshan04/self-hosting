# Shared backups bucket; each stack gets its own folder and an IAM user scoped to it.

module "backups_bucket" {
  source = "./modules/s3-bucket"

  name = var.backups_bucket_name

  object_lock = {
    mode  = "COMPLIANCE"
    years = 1
  }

  tags = {
    type = "backups"
    note = "DO_NOT_DELETE"
  }
}

# Immich (immich/backup/backup.sh)

module "immich_backup_user" {
  source = "./modules/iam-user"

  name               = "immich-backup"
  path               = "/backup/"
  policy_json        = data.aws_iam_policy_document.immich_backup.json
  policy_description = "restic access to the ${var.immich_backup_prefix}/ folder of the backups bucket for the Immich nightly backup"

  tags = {
    Project = "immich"
  }
}

# restic needs list/read/write/delete under its folder only. No version deletes, so Object Lock keeps everything.
data "aws_iam_policy_document" "immich_backup" {
  statement {
    sid       = "LocateBucket"
    actions   = ["s3:GetBucketLocation"]
    resources = [module.backups_bucket.arn]
  }

  statement {
    sid       = "ListRepositoryFolder"
    actions   = ["s3:ListBucket"]
    resources = [module.backups_bucket.arn]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = [var.immich_backup_prefix, "${var.immich_backup_prefix}/*"]
    }
  }

  statement {
    sid = "ReadWriteRepositoryObjects"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
      "s3:AbortMultipartUpload",
      "s3:ListMultipartUploadParts",
    ]
    resources = ["${module.backups_bucket.arn}/${var.immich_backup_prefix}/*"]
  }
}
