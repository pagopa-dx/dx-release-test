terraform {
  required_version = ">= 1.9.0"
}

output "message" {
  description = "Static value proving that the module was published."
  value       = "dx release smoke test"
}
