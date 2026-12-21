ui = true
cluster_addr = "http://127.0.0.1:8201"

seal "static" {
  current_key_id = "local-dev-static"
  current_key    = "file:///bao/config/local-dev-unseal.key"
}

storage "raft" {
  path    = "/openbao/file"
  node_id = "dev_node"
}

listener "tcp" {
  address     = "0.0.0.0:8200"
  tls_disable = "true"
}

# Only runs the first time the server is initialised, changes need a new volume.
# Keep to the minimum opentofu needs to login, everything else is in local/iac/openbao
initialize "bootstrap" {

  request "enable_approle" {
    operation = "update"
    path      = "sys/auth/approle"
    data = { type = "approle" }
  }

  request "create_policy" {
    operation = "update"
    path      = "sys/policies/acl/tofu-policy"
    data = {
      policy = <<-EOP
        path "*" {
          capabilities = ["create", "read", "update", "delete", "list", "sudo"]
        }
      EOP
    }
  }

  request "create_approle" {
    operation = "update"
    path      = "auth/approle/role/tofu-role"
    data = { token_policies = ["tofu-policy"] }
  }

  # Force a known Role ID
  request "set_role_id" {
    operation = "update"
    path      = "auth/approle/role/tofu-role/role-id"
    data = { role_id = "local-dev-tofu-role-id" }
  }

  # Force a known Secret ID
  request "set_secret_id" {
    operation = "update"
    path      = "auth/approle/role/tofu-role/custom-secret-id"
    data = { secret_id = "local-dev-tofu-secret-id" }
  }
}
