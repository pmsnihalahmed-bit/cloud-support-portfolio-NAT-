variable "public_key_path" {
  description = "Path to the SSH Public key used for EC2 key pair"
  type         = string
  default      = "~/.ssh/project1-nat.pub"
}
