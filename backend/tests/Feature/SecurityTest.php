<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

/** Audit de sécurité du 01/12/2026 (CONCEPTION §21, risques X1 à X7). */
class SecurityTest extends TestCase
{
    use RefreshDatabase;

    private function login(string $login, string $password, string $ip = '10.0.0.1')
    {
        return $this->withServerVariables(['REMOTE_ADDR' => $ip])
            ->postJson('/api/v1/auth/login', ['login' => $login, 'password' => $password]);
    }

    private function meWith(string $token)
    {
        // Le garde Sanctum met l'utilisateur en cache entre deux appels d'un même test.
        $this->app['auth']->forgetGuards();

        return $this->withHeader('Authorization', 'Bearer '.$token)->getJson('/api/v1/me');
    }

    /** X1 : un jeton administrateur volé ne sert que 12 h. */
    public function test_admin_token_expires_after_twelve_hours(): void
    {
        User::factory()->admin()->create(['email' => 'boss@glowup.tg', 'password' => 'secret-123']);
        $token = $this->login('boss@glowup.tg', 'secret-123')->assertOk()->json('data.token');

        $this->meWith($token)->assertOk();
        Carbon::setTestNow(now()->addHours(13));
        $this->meWith($token)->assertUnauthorized();
    }

    /** X1 : les autres sessions durent, mais pas indéfiniment. */
    public function test_client_token_lasts_but_not_forever(): void
    {
        User::factory()->create(['email' => 'ama@glowup.tg', 'password' => 'secret-123']);
        $token = $this->login('ama@glowup.tg', 'secret-123')->json('data.token');

        Carbon::setTestNow(now()->addDays(30));
        $this->meWith($token)->assertOk();
        Carbon::setTestNow(now()->addDays(200));
        $this->meWith($token)->assertUnauthorized();
    }

    /** X2 : essais de mot de passe limités par compte, même en changeant d'adresse IP. */
    public function test_password_guessing_is_limited_per_account(): void
    {
        User::factory()->create(['phone' => '+22890000009', 'password' => 'secret-123']);

        foreach (range(1, 5) as $i) {
            $this->login('+228 90 00 00 09', 'mauvais-'.$i, '10.0.1.'.$i)->assertUnprocessable();
        }
        // Même le bon mot de passe est refusé pendant le blocage.
        $this->login('+22890000009', 'secret-123', '10.0.2.1')->assertStatus(429);

        Carbon::setTestNow(now()->addMinutes(16));
        $this->login('+22890000009', 'secret-123', '10.0.2.2')->assertOk();
    }

    public function test_successful_login_resets_the_counter(): void
    {
        User::factory()->create(['email' => 'kofi@glowup.tg', 'password' => 'secret-123']);

        foreach (range(1, 4) as $i) {
            $this->login('kofi@glowup.tg', 'non', '10.0.3.'.$i)->assertUnprocessable();
        }
        $this->login(' kofi@glowup.tg ', 'secret-123', '10.0.3.9')->assertOk();
        foreach (range(1, 4) as $i) {
            $this->login('kofi@glowup.tg', 'non', '10.0.4.'.$i)->assertUnprocessable();
        }
    }

    /** X4 : CORS limité au site GlowUp. */
    public function test_cors_only_allows_the_glowup_site(): void
    {
        config(['cors.allowed_origins' => ['https://glowup.tg']]);

        // Le navigateur bloque la lecture : l'origine autorisée annoncée n'est pas celle du site pirate.
        $pirate = $this->withHeader('Origin', 'https://pirate.example')->getJson('/api/v1/categories');
        $this->assertNotContains($pirate->headers->get('Access-Control-Allow-Origin'), ['*', 'https://pirate.example']);
        $this->withHeader('Origin', 'https://glowup.tg')->getJson('/api/v1/categories')
            ->assertHeader('Access-Control-Allow-Origin', 'https://glowup.tg');
    }

    /** X5 : en-têtes de sécurité sur chaque réponse de l'API. */
    public function test_api_sends_security_headers(): void
    {
        $this->getJson('/api/v1/categories')
            ->assertHeader('X-Content-Type-Options', 'nosniff')
            ->assertHeader('X-Frame-Options', 'DENY')
            ->assertHeader('Referrer-Policy', 'no-referrer');
    }

    /** X6 : une erreur 404 ne révèle pas la structure interne (noms de classes). */
    public function test_not_found_does_not_leak_internal_names(): void
    {
        $user = User::factory()->create();
        $res = $this->actingAs($user, 'sanctum')->getJson('/api/v1/bookings/GUINCONNU')->assertNotFound();

        $this->assertStringNotContainsString('App\\', (string) $res->json('message'));
        $this->assertSame('Introuvable.', $res->json('message'));
    }
}
