# iac to configure a local openbao server
# Owns the structure (mounts, policies, roles & users), other stacks only write secret values

terraform {
  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "5.11.0"
    }
  }

  backend "local" {
    path = "/tofu/state/tofu.state"
  }
}

# This login is created when the server is first initialised, see local/openbao/server/bao.hcl
provider "vault" {
  address = "http://ob:8200"
  auth_login {
    path = "/auth/approle/login"
    parameters = {
      role_id   = "local-dev-tofu-role-id"
      secret_id = "local-dev-tofu-secret-id"
    }
  }
}

locals {
  # The approle auth method is enabled in local/openbao/server/bao.hcl
  approle_path = "approle"
}

resource "vault_mount" "app_secrets" {
  path        = "app-secrets"
  type        = "kv-v2"
  description = "Application secrets"
}


# Keycloak IaC - writes the client secrets, see local/iac/keycloak
resource "vault_policy" "tofu_keycloak" {
  name = "tofu-keycloak-policy"

  policy = <<-EOP
    path "${vault_mount.app_secrets.path}/data/dev/keycloak/*" {
      capabilities = ["create", "read", "update", "delete"]
    }

    # needed to delete all versions of a secret
    path "${vault_mount.app_secrets.path}/metadata/dev/keycloak/*" {
      capabilities = ["read", "delete"]
    }
  EOP
}

resource "vault_approle_auth_backend_role" "tofu_keycloak" {
  backend        = local.approle_path
  role_name      = "tofu-keycloak-role"
  role_id        = "local-dev-tofu-keycloak-role-id"
  token_policies = [vault_policy.tofu_keycloak.name]
}

resource "vault_approle_auth_backend_role_secret_id" "tofu_keycloak" {
  backend   = local.approle_path
  role_name = vault_approle_auth_backend_role.tofu_keycloak.role_name
  secret_id = "local-dev-tofu-keycloak-secret-id"
}


# OpenBao agent - reads the app secrets, see local/openbao/agent
resource "vault_policy" "app_agent" {
  name = "app-agent-policy"

  policy = <<-EOP
    path "${vault_mount.app_secrets.path}/data/dev/keycloak/bff-client" {
      capabilities = ["read"]
    }

    path "${vault_mount.app_secrets.path}/data/dev/keycloak/service-account-api-client" {
      capabilities = ["read"]
    }
  EOP
}

# role_id & secret_id must match the files in local/openbao/agent
resource "vault_approle_auth_backend_role" "app_agent" {
  backend        = local.approle_path
  role_name      = "app-agent-role"
  role_id        = "local-dev-agent-role-id"
  token_policies = [vault_policy.app_agent.name]
}

resource "vault_approle_auth_backend_role_secret_id" "app_agent" {
  backend   = local.approle_path
  role_name = vault_approle_auth_backend_role.app_agent.role_name
  secret_id = "local-dev-agent-secret-id"
}


# Admin UI - http://ob.localhost, login with admin / password123
resource "vault_auth_backend" "userpass" {
  type = "userpass"
}

resource "vault_policy" "ui_admin" {
  name = "ui-admin-policy"

  policy = <<-EOP
    path "*" {
      capabilities = ["create", "read", "update", "delete", "list", "sudo"]
    }
  EOP
}

resource "vault_generic_endpoint" "ui_admin_user" {
  path                 = "auth/${vault_auth_backend.userpass.path}/users/admin"
  ignore_absent_fields = true # the password is never returned

  data_json = jsonencode({
    password       = "password123"
    token_policies = [vault_policy.ui_admin.name]
  })
}
