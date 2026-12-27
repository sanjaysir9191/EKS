variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "environment" {
  type    = string
  default = "dev"
}

variable "cluster_name" {
  type    = string
  default = "eks-dev"
}

variable "kubernetes_version" {
  type    = string
  default = "1.36"
}

variable "vpc_cidr" {
  type        = string
  description = "Must be a /16: the subnet sizes are calculated from it."
  default     = "10.0.0.0/16"
}

variable "admin_cidrs" {
  type        = list(string)
  description = "Public IPs allowed to reach the Kubernetes API, for example [\"203.0.113.10/32\"]."

  validation {
    condition     = length(var.admin_cidrs) > 0 && !contains(var.admin_cidrs, "0.0.0.0/0")
    error_message = "Give your own IP as /32. Do not open the API to 0.0.0.0/0."
  }
}

variable "single_nat_gateway" {
  type        = bool
  description = "true = cheaper (lab). false = one NAT gateway per AZ (production)."
  default     = true
}

variable "deletion_protection" {
  type        = bool
  description = "Set to true in production."
  default     = false
}
