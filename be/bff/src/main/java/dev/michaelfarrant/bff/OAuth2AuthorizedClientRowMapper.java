package dev.michaelfarrant.bff;

import org.springframework.dao.DataRetrievalFailureException;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClient;
import org.springframework.security.oauth2.client.registration.ClientRegistration;
import org.springframework.security.oauth2.client.registration.ClientRegistrationRepository;
import org.springframework.security.oauth2.core.OAuth2AccessToken;
import org.springframework.security.oauth2.core.OAuth2RefreshToken;

import java.sql.Array;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.Collections;
import java.util.HashSet;
import java.util.Set;

public class OAuth2AuthorizedClientRowMapper implements RowMapper<OAuth2AuthorizedClient> {

    private final ClientRegistrationRepository clientRegistrationRepository;

    public OAuth2AuthorizedClientRowMapper(ClientRegistrationRepository clientRegistrationRepository) {
        this.clientRegistrationRepository = clientRegistrationRepository;
    }

    @Override
    public OAuth2AuthorizedClient mapRow(ResultSet rs, int rowNum) throws SQLException {

        String clientRegistrationId = rs.getString("client_registration_id");
        ClientRegistration clientRegistration = clientRegistrationRepository.findByRegistrationId(clientRegistrationId);
        throwIfClientRegistrationNotFound(clientRegistrationId, clientRegistration);

        OAuth2AccessToken.TokenType tokenType = getTokenType(rs.getString("access_token_type"));
        String accessTokenValue = rs.getString("access_token");

        Instant validFrom = rs.getObject("valid_from", OffsetDateTime.class).toInstant();
        Instant validTo = rs.getObject("valid_to", OffsetDateTime.class).toInstant();

        Set<String> scopes = asSet(rs.getArray("access_token_scopes"));

        OAuth2AccessToken accessToken = new OAuth2AccessToken(tokenType, accessTokenValue, validFrom, validTo, scopes);
        OAuth2RefreshToken refreshToken = null;
        String refreshTokenValue = rs.getString("refresh_token");

        if (refreshTokenValue != null) {
            OffsetDateTime refreshTokenIssuedAt = rs.getObject("refresh_token_issued_at", OffsetDateTime.class);
            Instant refreshTokenIssuedAtInstant = refreshTokenIssuedAt != null ? refreshTokenIssuedAt.toInstant() : null;
            refreshToken = new OAuth2RefreshToken(refreshTokenValue, refreshTokenIssuedAtInstant);

        }

        String principalName = rs.getString("principal_name");

        return new OAuth2AuthorizedClient(clientRegistration, principalName, accessToken, refreshToken);

    }

    private static OAuth2AccessToken.TokenType getTokenType(String tokenType) {
        if (OAuth2AccessToken.TokenType.DPOP.getValue().equalsIgnoreCase(tokenType)) {
            return OAuth2AccessToken.TokenType.DPOP;
        }
        return OAuth2AccessToken.TokenType.BEARER;
    }

    private Set<String> asSet(Array array) throws SQLException {
        if (array == null) {
            return Collections.emptySet();
        }

        HashSet<String> scopes = new HashSet<>();

        try (ResultSet arrayResultSet = array.getResultSet()) {
            while (arrayResultSet.next()) {
                scopes.add(arrayResultSet.getString(2));
            }
        }

        return scopes;
    }

    private static void throwIfClientRegistrationNotFound(String clientRegistrationId, ClientRegistration clientRegistration) {
        if (clientRegistration == null) {
            throw new DataRetrievalFailureException("Client registration not found for id: " + clientRegistrationId);
        }
    }
}
