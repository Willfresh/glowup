<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AuthTest extends TestCase
{
    use RefreshDatabase;

    public function test_client_can_register_with_phone_only(): void
    {
        $res = $this->postJson('/api/v1/auth/register', [
            'name' => 'Ama Koffi',
            'phone' => '+22890000001',
            'password' => 'secret-123',
        ]);

        $res->assertCreated()
            ->assertJsonPath('data.user.role', 'client')
            ->assertJsonStructure(['data' => ['token', 'user' => ['id', 'name', 'phone', 'email', 'role']]]);
    }

    public function test_register_requires_email_or_phone(): void
    {
        $this->postJson('/api/v1/auth/register', ['name' => 'X', 'password' => 'secret-123'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['phone']);
    }

    public function test_nobody_can_register_as_admin(): void
    {
        $this->postJson('/api/v1/auth/register', [
            'name' => 'Pirate', 'email' => 'p@x.tg', 'password' => 'secret-123',
            'role' => 'admin', 'account_type' => 'admin',
        ])->assertUnprocessable();

        $this->postJson('/api/v1/auth/register', [
            'name' => 'Pirate', 'email' => 'p@x.tg', 'password' => 'secret-123', 'role' => 'admin',
        ])->assertCreated()->assertJsonPath('data.user.role', 'client');
    }

    public function test_professional_account_gets_salon_role(): void
    {
        $this->postJson('/api/v1/auth/register', [
            'name' => 'Kossi Barber', 'phone' => '+22890000002', 'password' => 'secret-123',
            'account_type' => 'salon',
        ])->assertCreated()->assertJsonPath('data.user.role', 'salon');
    }

    public function test_login_with_email_or_phone(): void
    {
        User::factory()->create(['email' => 'ama@glowup.tg', 'phone' => '+22890000003', 'password' => 'secret-123']);

        $this->postJson('/api/v1/auth/login', ['login' => 'ama@glowup.tg', 'password' => 'secret-123'])
            ->assertOk()->assertJsonStructure(['data' => ['token']]);
        $this->postJson('/api/v1/auth/login', ['login' => '+22890000003', 'password' => 'secret-123'])
            ->assertOk();
        $this->postJson('/api/v1/auth/login', ['login' => 'ama@glowup.tg', 'password' => 'mauvais'])
            ->assertUnprocessable();
    }

    public function test_suspended_user_cannot_login(): void
    {
        $user = User::factory()->create(['email' => 's@glowup.tg', 'password' => 'secret-123']);
        $user->forceFill(['status' => 'suspended'])->save();

        $this->postJson('/api/v1/auth/login', ['login' => 's@glowup.tg', 'password' => 'secret-123'])
            ->assertForbidden();
    }

    public function test_me_requires_token_and_logout_revokes_it(): void
    {
        $this->getJson('/api/v1/me')->assertUnauthorized();

        $user = User::factory()->create(['email' => 'm@glowup.tg', 'password' => 'secret-123']);
        $token = $this->postJson('/api/v1/auth/login', ['login' => 'm@glowup.tg', 'password' => 'secret-123'])
            ->json('data.token');

        $this->withToken($token)->getJson('/api/v1/me')->assertOk()->assertJsonPath('data.id', $user->id);
        $this->withToken($token)->postJson('/api/v1/auth/logout')->assertNoContent();

        $this->app['auth']->forgetGuards();
        $this->withToken($token)->getJson('/api/v1/me')->assertUnauthorized();
    }
}
