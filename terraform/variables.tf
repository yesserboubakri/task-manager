variable "my_ip_cidr" {
  description = "CIDR allowed to SSH into the instance, for example 203.0.113.10/32"
  type        = string

  validation {
    condition     = can(cidrhost(var.my_ip_cidr, 0)) && endswith(var.my_ip_cidr, "/32")
    error_message = "my_ip_cidr must be a single IPv4 address in CIDR form, for example 203.0.113.10/32."
  }
}
