# terraform

AWS resources shared by the stacks in this repo, run with the `personal` AWS CLI profile in `us-east-2`. State is local (`terraform.tfstate`, gitignored) and holds no secrets.

## Layout

```
terraform/
├── versions.tf          # Terraform and AWS provider versions, provider config, default tags
├── variables.tf         # Root inputs (profile, region, bucket name, folder per stack)
├── main.tf              # Module calls: the backups bucket and one IAM user per stack
├── outputs.tf           # Values to copy into each stack's backup config
├── terraform.tfvars     # Real values, gitignored (copy terraform.tfvars.example)
└── modules/
    ├── s3-bucket/       # Private, encrypted, versioned bucket with optional Object Lock and prevent_destroy
    └── iam-user/        # IAM user with one managed policy, no access keys
```

Modules are generic. What is specific to this repo (bucket settings, per-stack folders and policies) lives in the root `main.tf`.

## Usage

```bash
cp terraform.tfvars.example terraform.tfvars   # then put in the real bucket name
terraform init
terraform plan -out=review.tfplan
terraform apply review.tfplan
```

The backups bucket was created by hand and adopted into state with `import` blocks, removed after that first apply. State is local only: if `terraform.tfstate` is lost, import the bucket again before planning, or Terraform will try to create it:

```bash
B=$(sed -E 's/.*"(.*)"/\1/' terraform.tfvars)
terraform import module.backups_bucket.aws_s3_bucket.this "$B"
terraform import module.backups_bucket.aws_s3_bucket_versioning.this "$B"
terraform import module.backups_bucket.aws_s3_bucket_server_side_encryption_configuration.this "$B"
terraform import 'module.backups_bucket.aws_s3_bucket_object_lock_configuration.this[0]' "$B"
terraform import module.backups_bucket.aws_s3_bucket_public_access_block.this "$B"
terraform import module.backups_bucket.aws_s3_bucket_ownership_controls.this "$B"
```

The IAM user and policy can be imported the same way (`terraform import module.immich_backup_user.aws_iam_user.this immich-backup`).

## Adding another stack's backup

In `main.tf`, add a `module "<stack>_backup_user"` call using `./modules/iam-user` with a policy document limited to that stack's folder, copying the Immich one. Add a variable for the folder and outputs for its repository URL and key command.

## The backups bucket

- **Object Lock, COMPLIANCE mode, 1 year:** every object version written is kept for a year and nobody, not even the root user, can delete it sooner. Deletes only add delete markers, so removed data is still billed until its lock expires. Anything uploaded by mistake also stays for a year.
- **Versioning** is on (required by Object Lock). No lifecycle rule exists yet, so noncurrent versions are kept after their lock expires. A lifecycle rule takes over the whole bucket's lifecycle configuration, so it needs to cover every folder.
- **Access** is private: public access blocked, ACLs disabled, SSE-S3 encryption with SSE-C blocked.
- **prevent_destroy** on the bucket: Terraform refuses any plan that would delete it.

## Access keys

Keys are not created by Terraform, so their secrets stay out of state. After apply, create the Immich backup key with the command from `terraform output immich_backup_create_access_key_command` and put it in `immich/backup/backup.env`.
