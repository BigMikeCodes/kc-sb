CREATE TABLE IF NOT EXISTS public.oauth2_authorized_client (
    client_registration_id TEXT NOT NULL,
    principal_name TEXT NOT NULL,
    access_token_type TEXT NOT NULL,
    access_token TEXT NOT NULL,
    validity tstzrange NOT NULL,
    access_token_scopes TEXT[] DEFAULT '{}'::TEXT[],
    refresh_token TEXT DEFAULT NULL,
    refresh_token_issued_at timestamptz DEFAULT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (client_registration_id, principal_name)
);