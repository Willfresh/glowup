<?php

/*
 * CORS (audit du 01/12/2026, risque X4) : seul le site GlowUp appelle l'API depuis un
 * navigateur. L'appli mobile n'est pas concernée (pas de CORS hors navigateur).
 * Plusieurs domaines possibles : CORS_ALLOWED_ORIGINS="https://glowup.tg,https://www.glowup.tg".
 */
return [
    'paths' => ['api/*'],
    'allowed_methods' => ['*'],
    'allowed_origins' => array_values(array_filter(array_map('trim', explode(',', (string) env(
        'CORS_ALLOWED_ORIGINS',
        env('GLOWUP_WEB_URL', 'http://localhost:3010'),
    ))))),
    'allowed_origins_patterns' => [],
    'allowed_headers' => ['*'],
    'exposed_headers' => [],
    'max_age' => 3600,
    'supports_credentials' => false,
];
