package dev.michaelfarrant.bff.config;

import dev.michaelfarrant.bff.OAuth2AuthorizedClientRowMapper;
import dev.michaelfarrant.bff.PgJdbcOauth2AuthorizedClientService;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClientService;
import org.springframework.security.oauth2.client.registration.ClientRegistrationRepository;
import org.springframework.security.oauth2.client.web.AuthenticatedPrincipalOAuth2AuthorizedClientRepository;
import org.springframework.security.oauth2.client.web.OAuth2AuthorizedClientRepository;

import java.time.Clock;

@Configuration
public class OAuth2BeanConfig {

    @Bean
    public Clock clock() {
        return Clock.systemUTC();
    }

    @Bean
    public OAuth2AuthorizedClientRowMapper oAuth2AuthorizedClientRowMapper(ClientRegistrationRepository clientRegistrationRepository) {
        return new OAuth2AuthorizedClientRowMapper(clientRegistrationRepository);
    }

    @Bean
    OAuth2AuthorizedClientService authorizedClientService(JdbcClient jdbcClient, Clock clock, OAuth2AuthorizedClientRowMapper rowMapper) {
        return new PgJdbcOauth2AuthorizedClientService(jdbcClient, clock, rowMapper);
    }

    @Bean
    public OAuth2AuthorizedClientRepository authorizedClientRepository(OAuth2AuthorizedClientService service) {
        return new AuthenticatedPrincipalOAuth2AuthorizedClientRepository(service);
    }

}
