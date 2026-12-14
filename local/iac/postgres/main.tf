terraform {
  required_providers {
    postgresql = {
      source  = "cyrilgdn/postgresql"
      version = "1.27.0"
    }
  }
  backend "local" {
    path = "/tofu/state/tofu.state"
  }
}

provider "postgresql" {
  host     = "pg"
  port     = 5432
  database = "postgres"
  username = "postgres"
  password = "postgrespassword"
  sslmode  = "disable"
}


# Keycloak
# Keycloak runs its own Liquibase migrations, so its login role is granted the
# owner role (DDL) rather than readwrite.
module "kc_database" {
  source = "./modules/database"

  name = "kc"

  login_roles = {
    keycloak = { grant = "owner" } # => kc_keycloak
  }

  login_role_passwords = {
    keycloak = "password123"
  }
}
