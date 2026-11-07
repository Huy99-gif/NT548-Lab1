variable "name" {
  type    = string
  default = "lab01"
}

variable "vpc_cidr" {
  type = string
}

variable "public_subnet_cidr" {
  type = string
}

variable "private_subnet_cidr" {
  type = string
}

variable "az" {
  description = "Availability Zone cho 2 subnet"
  type        = string
}
