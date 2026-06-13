variable "project_name"       { type = string }
variable "environment"        { type = string }
variable "owner"              { type = string }
variable "aws_region"         { type = string  default = "us-east-1" }
variable "vpc_cidr"           { type = string  default = "10.0.0.0/16" }
variable "availability_zones" { type = list(string) }
