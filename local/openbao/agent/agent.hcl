# Renders application secrets from OpenBao to .properties files in local/secrets
# The policy & approle used here are created in local/iac/openbao/main.tf

vault {
  address = "http://ob:8200"
}

auto_auth {
  method "approle" {
    config = {
      role_id_file_path   = "/agent/role-id"
      secret_id_file_path = "/agent/secret-id"

      # Mounted read only, and needed again whenever the agent restarts
      remove_secret_id_file_after_reading = false
    }
  }
}

template_config {
  # KV secrets have no lease, so changes are picked up by polling
  static_secret_render_interval = "30s"
  exit_on_retry_failure         = true
}

template {
  source               = "/agent/templates/bff.properties.ctmpl"
  destination          = "/secrets/bff.properties"
  perms                = "0600"
  error_on_missing_key = true
}

template {
  source               = "/agent/templates/api.properties.ctmpl"
  destination          = "/secrets/api.properties"
  perms                = "0600"
  error_on_missing_key = true
}
