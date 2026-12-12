# A single database with its own, database-scoped role hierarchy.
#
# Everything lives in the public schema, which on PG15+ is owned by pg_database_owner,
# so <name>_owner gets full control of it simply by owning the database.
#
# Postgres roles are cluster-wide, so every role is prefixed with the database name
# and access from PUBLIC is revoked, so roles from other databases cannot connect.
#
#   <name>_owner      NOLOGIN  owns the database and all objects (DDL)
#   <name>_readwrite  NOLOGIN  DML on all tables/sequences, incl. future ones
#   <name>_readonly   NOLOGIN  SELECT on all tables/sequences, incl. future ones
#   <name>_<key>      LOGIN    one per var.login_roles entry, member of exactly one group role above
#
# Privileges are only ever granted to the NOLOGIN group roles; login roles get access
# purely through membership.

locals {
  group_roles = {
    owner     = postgresql_role.owner.name
    readwrite = postgresql_role.readwrite.name
    readonly  = postgresql_role.readonly.name
  }
}

#
# Group (NOLOGIN) roles
#

resource "postgresql_role" "owner" {
  name  = "${var.name}_owner"
  login = false
}

resource "postgresql_role" "readwrite" {
  name  = "${var.name}_readwrite"
  login = false
}

resource "postgresql_role" "readonly" {
  name  = "${var.name}_readonly"
  login = false
}

#
# Database
#

resource "postgresql_database" "this" {
  name              = var.name
  owner             = postgresql_role.owner.name
  encoding          = var.encoding
  lc_collate        = var.lc_collate
  lc_ctype          = var.lc_ctype
  connection_limit  = var.connection_limit
  allow_connections = true
}

#
# Lock down PUBLIC (every role in the cluster)
#

# By default PUBLIC has CONNECT + TEMPORARY on every new database.
resource "postgresql_grant" "public_database" {
  database    = postgresql_database.this.name
  role        = "public"
  object_type = "database"
  privileges  = []
}

# PG15+ still grants USAGE on the public schema to PUBLIC.
resource "postgresql_grant" "public_schema" {
  database    = postgresql_database.this.name
  role        = "public"
  schema      = "public"
  object_type = "schema"
  privileges  = []
}

#
# readwrite
#

resource "postgresql_grant" "readwrite_database" {
  database    = postgresql_database.this.name
  role        = postgresql_role.readwrite.name
  object_type = "database"
  privileges  = ["CONNECT", "TEMPORARY"]
}

resource "postgresql_grant" "readwrite_schema" {
  database    = postgresql_database.this.name
  role        = postgresql_role.readwrite.name
  schema      = "public"
  object_type = "schema"
  privileges  = ["USAGE"]
}

# Existing objects.
resource "postgresql_grant" "readwrite_tables" {
  database    = postgresql_database.this.name
  role        = postgresql_role.readwrite.name
  schema      = "public"
  object_type = "table"
  privileges  = ["SELECT", "INSERT", "UPDATE", "DELETE"]
}

resource "postgresql_grant" "readwrite_sequences" {
  database    = postgresql_database.this.name
  role        = postgresql_role.readwrite.name
  schema      = "public"
  object_type = "sequence"
  privileges  = ["SELECT", "UPDATE", "USAGE"]
}

# Objects the owner role creates in future.
resource "postgresql_default_privileges" "readwrite_tables" {
  database    = postgresql_database.this.name
  owner       = postgresql_role.owner.name
  role        = postgresql_role.readwrite.name
  schema      = "public"
  object_type = "table"
  privileges  = ["SELECT", "INSERT", "UPDATE", "DELETE"]
}

resource "postgresql_default_privileges" "readwrite_sequences" {
  database    = postgresql_database.this.name
  owner       = postgresql_role.owner.name
  role        = postgresql_role.readwrite.name
  schema      = "public"
  object_type = "sequence"
  privileges  = ["SELECT", "UPDATE", "USAGE"]
}

#
# readonly
#

resource "postgresql_grant" "readonly_database" {
  database    = postgresql_database.this.name
  role        = postgresql_role.readonly.name
  object_type = "database"
  privileges  = ["CONNECT"]
}

resource "postgresql_grant" "readonly_schema" {
  database    = postgresql_database.this.name
  role        = postgresql_role.readonly.name
  schema      = "public"
  object_type = "schema"
  privileges  = ["USAGE"]
}

resource "postgresql_grant" "readonly_tables" {
  database    = postgresql_database.this.name
  role        = postgresql_role.readonly.name
  schema      = "public"
  object_type = "table"
  privileges  = ["SELECT"]
}

resource "postgresql_grant" "readonly_sequences" {
  database    = postgresql_database.this.name
  role        = postgresql_role.readonly.name
  schema      = "public"
  object_type = "sequence"
  privileges  = ["SELECT"]
}

resource "postgresql_default_privileges" "readonly_tables" {
  database    = postgresql_database.this.name
  owner       = postgresql_role.owner.name
  role        = postgresql_role.readonly.name
  schema      = "public"
  object_type = "table"
  privileges  = ["SELECT"]
}

resource "postgresql_default_privileges" "readonly_sequences" {
  database    = postgresql_database.this.name
  owner       = postgresql_role.owner.name
  role        = postgresql_role.readonly.name
  schema      = "public"
  object_type = "sequence"
  privileges  = ["SELECT"]
}

#
# Login roles
#

resource "postgresql_role" "login" {
  for_each = var.login_roles

  name             = "${var.name}_${each.key}"
  login            = true
  inherit          = true
  connection_limit = each.value.connection_limit
  roles            = [local.group_roles[each.value.grant]]

  # Owner-level logins switch to the owner role at login, so objects they create
  # (e.g. via migrations) are owned by <name>_owner and picked up by the default
  # privileges above, instead of being owned by the individual login role.
  assume_role = each.value.grant == "owner" ? postgresql_role.owner.name : null

  password_wo         = var.login_role_passwords[each.key]
  password_wo_version = each.value.password_wo_version

  lifecycle {
    precondition {
      condition     = length("${var.name}_${each.key}") <= 63
      error_message = "Login role name \"${var.name}_${each.key}\" exceeds Postgres' 63 character identifier limit."
    }
  }
}
