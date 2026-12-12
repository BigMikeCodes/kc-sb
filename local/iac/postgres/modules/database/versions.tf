terraform {
  required_providers {
    # Version is pinned by the root module / lock file.
    postgresql = {
      source = "cyrilgdn/postgresql"
    }
  }
}
