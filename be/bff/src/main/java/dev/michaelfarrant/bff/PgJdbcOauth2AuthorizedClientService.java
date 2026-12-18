package dev.michaelfarrant.bff;

import org.jspecify.annotations.Nullable;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClient;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClientService;
import org.springframework.security.oauth2.core.OAuth2AccessToken;
import org.springframework.security.oauth2.core.OAuth2RefreshToken;

import java.time.Clock;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.Optional;

/**
 * Inspired by <a href="https://github.com/spring-projects/spring-security/blob/main/oauth2/oauth2-client/src/main/java/org/springframework/security/oauth2/client/JdbcOAuth2AuthorizedClientService.java">...</a>
 */
public class PgJdbcOauth2AuthorizedClientService implements OAuth2AuthorizedClientService {

    private final JdbcClient jdbcClient;
    private final Clock clock;
    private final OAuth2AuthorizedClientRowMapper rowMapper;

    public PgJdbcOauth2AuthorizedClientService(
            JdbcClient jdbcClient,
            Clock clock,
            OAuth2AuthorizedClientRowMapper rowMapper) {
        this.jdbcClient = jdbcClient;
        this.clock = clock;
        this.rowMapper = rowMapper;
    }

    private final String SELECT_AUTHORIZED_CLIENT_SQL =
            """
            SELECT
                client_registration_id,
                principal_name,
                access_token_type,
                access_token,
                lower(validity) AS valid_from,
                upper(validity) as valid_to,
                access_token_scopes,
                refresh_token,
                refresh_token_issued_at,
                created_at
            FROM public.oauth2_authorized_client
            WHERE client_registration_id = :client_registration_id
            AND principal_name = :principal_name;
            """;

    @Override
    public @Nullable <T extends OAuth2AuthorizedClient> T loadAuthorizedClient(String clientRegistrationId, String principalName) {

        Optional<OAuth2AuthorizedClient> clientOptional
            = jdbcClient
                .sql(SELECT_AUTHORIZED_CLIENT_SQL)
                    .param("client_registration_id", clientRegistrationId)
                    .param("principal_name", principalName)
                    .query(rowMapper)
                    .optional();

        return (T) clientOptional.orElse(null);
    }

    private final String UPSERT_AUTHORIZED_CLIENT_SQL =
            """
            INSERT INTO public.oauth2_authorized_client (
                client_registration_id,
                principal_name,
                access_token_type,
                access_token,
                validity,
                access_token_scopes,
                refresh_token,
                refresh_token_issued_at,
                created_at)
            VALUES (
                :client_registration_id,
                :principal_name,
                :access_token_type,
                :access_token,
                tstzrange(:valid_from, :valid_to),
                :access_token_scopes,
                :refresh_token,
                :refresh_token_issued_at,
                :created_at)
            ON CONFLICT (client_registration_id, principal_name) DO UPDATE SET
                access_token_type = :access_token_type,
                access_token = :access_token,
                validity = tstzrange(:valid_from, :valid_to),
                access_token_scopes = :access_token_scopes,
                refresh_token = :refresh_token,
                refresh_token_issued_at = :refresh_token_issued_at;
            """;

    @Override
    public void saveAuthorizedClient(OAuth2AuthorizedClient authorizedClient, Authentication principal) {

        OAuth2AccessToken accessToken = authorizedClient.getAccessToken();
        OAuth2RefreshToken refreshToken = authorizedClient.getRefreshToken();
        boolean hasRefreshToken = refreshToken != null;

        String[] scopesArray = accessToken.getScopes().toArray(String[]::new);

        jdbcClient
            .sql(UPSERT_AUTHORIZED_CLIENT_SQL)
                .param("client_registration_id", authorizedClient.getClientRegistration().getRegistrationId())
                .param("principal_name", principal.getName())
                .param("access_token_type", accessToken.getTokenType().getValue())
                .param("access_token", accessToken.getTokenValue())
                .param("access_token_scopes", scopesArray)
                .param("valid_from", atUtc(accessToken.getIssuedAt()))
                .param("valid_to", atUtc(accessToken.getExpiresAt()))
                .param("refresh_token", hasRefreshToken ? refreshToken.getTokenValue() : null )
                .param("refresh_token_issued_at", hasRefreshToken ? atUtc(refreshToken.getIssuedAt()) : null)
                .param("created_at", atUtc(clock.instant()))
                .update();

    }

    @Nullable
    private static OffsetDateTime atUtc(Instant instant) {
        if(instant == null){
            return null;
        }
        return OffsetDateTime
                .ofInstant(instant, ZoneOffset.UTC)
                .truncatedTo(ChronoUnit.MICROS);
    }

    private final String DELETE_AUTHORIZED_CLIENT_SQL =
        """
        DELETE FROM public.oauth2_authorized_client
        WHERE client_registration_id = :client_registration_id
        AND principal_name = :principal_name;
        """;

    @Override
    public void removeAuthorizedClient(String clientRegistrationId, String principalName) {
        jdbcClient
            .sql(DELETE_AUTHORIZED_CLIENT_SQL)
                .param("client_registration_id", clientRegistrationId)
                .param("principal_name", principalName)
                .update();
    }
}
