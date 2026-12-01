variable "name" {
  description = "IAM user name. The managed policy is named \"<name>-policy\"."
  type        = string
}

variable "path" {
  description = "IAM path for the user and its policy."
  type        = string
  default     = "/"
}

variable "policy_json" {
  description = "IAM policy document (JSON) attached to the user."
  type        = string
}

variable "policy_description" {
  description = "Description of the managed policy."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags for the user and policy, merged with the provider's default tags."
  type        = map(string)
  default     = {}
}
