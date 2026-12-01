variable "name" {
  description = "Bucket name."
  type        = string
}

variable "tags" {
  description = "Tags for the bucket, merged with the provider's default tags."
  type        = map(string)
  default     = {}
}

variable "versioning_enabled" {
  description = "Turn on object versioning. Must be true when object_lock is set."
  type        = bool
  default     = true
}

variable "object_lock" {
  description = "Default Object Lock retention for new object versions. Null creates the bucket without Object Lock. Set exactly one of days or years."
  type = object({
    mode  = string
    days  = optional(number)
    years = optional(number)
  })
  default = null

  validation {
    condition     = var.object_lock == null || contains(["GOVERNANCE", "COMPLIANCE"], try(var.object_lock.mode, ""))
    error_message = "object_lock.mode must be GOVERNANCE or COMPLIANCE."
  }

  validation {
    condition     = var.object_lock == null || ((try(var.object_lock.days, null) == null) != (try(var.object_lock.years, null) == null))
    error_message = "Set exactly one of object_lock.days or object_lock.years."
  }
}

variable "sse_algorithm" {
  description = "Default server-side encryption: AES256 (SSE-S3) or aws:kms."
  type        = string
  default     = "AES256"
}

variable "bucket_key_enabled" {
  description = "Use an S3 Bucket Key to reduce encryption request costs."
  type        = bool
  default     = true
}

variable "blocked_encryption_types" {
  description = "Encryption types requests may not use, e.g. [\"SSE-C\"]."
  type        = list(string)
  default     = ["SSE-C"]
}

variable "object_ownership" {
  description = "Object ownership setting. BucketOwnerEnforced disables ACLs."
  type        = string
  default     = "BucketOwnerEnforced"
}
