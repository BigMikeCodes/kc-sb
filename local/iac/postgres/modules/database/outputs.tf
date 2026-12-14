output "database" {
  description = "Database name."
  value       = postgresql_database.this.name
}

output "owner_role" {
  description = "NOLOGIN role that owns the database and its objects."
  value       = postgresql_role.owner.name
}

output "readwrite_role" {
  description = "NOLOGIN role with DML on all tables/sequences."
  value       = postgresql_role.readwrite.name
}

output "readonly_role" {
  description = "NOLOGIN role with SELECT on all tables/sequences."
  value       = postgresql_role.readonly.name
}

output "login_roles" {
  description = "LOGIN role names, keyed by the login_roles key."
  value       = { for k, r in postgresql_role.login : k => r.name }
}
