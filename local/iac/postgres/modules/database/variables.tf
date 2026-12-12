variable "name" {
  description = "Database name. Also used as the prefix for every role this module creates (roles are cluster-wide, the prefix keeps them scoped to this database)."
  type        = string

  validation {
    # 63 char identifier limit minus the longest suffix ("_readwrite").
    condition     = can(regex("^[a-z][a-z0-9_]{0,52}$", var.name))
    error_message = "name must be lowercase snake_case, start with a letter and be at most 53 characters."
  }
}

variable "encoding" {
  description = "Database character encoding."
  type        = string
  default     = "UTF8"
}

variable "lc_collate" {
  description = "Database collation."
  type        = string
  default     = "en_US.UTF-8"
}

variable "lc_ctype" {
  description = "Database character classification."
  type        = string
  default     = "en_US.UTF-8"
}

variable "connection_limit" {
  description = "Maximum concurrent connections to the database. -1 for no limit."
  type        = number
  default     = -1
}

variable "login_roles" {
  description = <<-EOT
    LOGIN roles for real users / applications, keyed by a short name. Each is created as
    "<name>_<key>" and inherits exactly one NOLOGIN group role:
      owner     - DDL + DML. The login role also switches to <name>_owner at login (SET ROLE),
                  so every object it creates is owned by <name>_owner rather than the login role.
                  Use for applications that run their own schema migrations (e.g. Keycloak, Flyway, Liquibase).
      readwrite - DML only (SELECT/INSERT/UPDATE/DELETE on tables, sequence usage).
      readonly  - SELECT only.
    Passwords are supplied separately via login_role_passwords.
  EOT
  type = map(object({
    grant               = string
    connection_limit    = optional(number, -1)
    password_wo_version = optional(number, 1)
  }))
  default = {}

  validation {
    condition     = alltrue([for r in values(var.login_roles) : contains(["owner", "readwrite", "readonly"], r.grant)])
    error_message = "login_roles[*].grant must be one of: owner, readwrite, readonly."
  }

  validation {
    condition     = alltrue([for k in keys(var.login_roles) : can(regex("^[a-z][a-z0-9_]*$", k))])
    error_message = "login_roles keys must be lowercase snake_case and start with a letter."
  }
}

variable "login_role_passwords" {
  description = "Passwords for login_roles, keyed by the same key. Written with password_wo, so they are never stored in state; bump password_wo_version to rotate."
  type        = map(string)
  default     = {}
  sensitive   = true
}
