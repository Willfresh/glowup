<?php

namespace Tests\Feature;

use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Note de réservation (C7) et modification du profil (P1, P2) — CONCEPTION §16. */
class ProfileAndNoteTest extends TestCase
{
    use RefreshDatabase;

    private User $client;

    protected function setUp(): void
    {
        parent::setUp();
        Carbon::setTestNow(Carbon::parse('2026-12-07 07:00:00', 'UTC'));
        $this->client = User::factory()->create(['name' => 'Ama Mensah', 'phone' => '+22890000001', 'email' => 'ama@exemple.tg', 'password' => 'secret-123']);
    }

    public function test_booking_note_reaches_the_salon_agenda(): void
    {
        $owner = User::factory()->salonOwner()->create();
        $salon = Salon::factory()->approved()->withStandardHours()->create(['user_id' => $owner->id]);
        $service = Service::factory()->for($salon)->create();
        Sanctum::actingAs($this->client);

        $this->postJson('/api/v1/bookings', [
            'salon' => $salon->slug, 'service_id' => $service->id, 'starts_at' => '2026-12-08T10:00:00Z',
            'note' => '  Tresses jusqu\'à la taille, j\'apporte les mèches.  ',
        ])->assertCreated()->assertJsonPath('data.note', 'Tresses jusqu\'à la taille, j\'apporte les mèches.');

        $this->postJson('/api/v1/bookings', [
            'salon' => $salon->slug, 'service_id' => $service->id, 'starts_at' => '2026-12-09T10:00:00Z', 'note' => str_repeat('a', 281),
        ])->assertUnprocessable()->assertJsonValidationErrors(['note']);

        Sanctum::actingAs($owner);
        $this->getJson('/api/v1/pro/bookings?from=2026-12-08')
            ->assertJsonPath('data.0.note', 'Tresses jusqu\'à la taille, j\'apporte les mèches.');

        // Le salon peut aussi noter un RDV qu'il saisit.
        $this->postJson('/api/v1/pro/bookings', [
            'service_id' => $service->id, 'starts_at' => '2026-12-08T14:00:00Z', 'client_name' => 'Kossi', 'note' => 'Vient avec sa fille',
        ])->assertCreated()->assertJsonPath('data.note', 'Vient avec sa fille');
    }

    public function test_name_changes_freely(): void
    {
        Sanctum::actingAs($this->client);

        $this->patchJson('/api/v1/me', ['name' => '  Ama K. Mensah '])->assertOk()->assertJsonPath('data.name', 'Ama K. Mensah');
        $this->patchJson('/api/v1/me', ['name' => 'A'])->assertUnprocessable()->assertJsonValidationErrors(['name']);
    }

    public function test_changing_phone_or_email_requires_the_current_password(): void
    {
        Sanctum::actingAs($this->client);

        // P1 : sans mot de passe, refusé.
        $this->patchJson('/api/v1/me', ['phone' => '+228 99 00 00 01'])->assertUnprocessable()->assertJsonValidationErrors(['current_password']);
        $this->patchJson('/api/v1/me', ['phone' => '+228 99 00 00 01', 'current_password' => 'faux'])
            ->assertUnprocessable()->assertJsonValidationErrors(['current_password']);

        $this->patchJson('/api/v1/me', ['phone' => '+228 99 00 00 01', 'current_password' => 'secret-123'])
            ->assertOk()->assertJsonPath('data.phone', '+22899000001');
        $this->patchJson('/api/v1/me', ['email' => 'nouvel@exemple.tg', 'current_password' => 'secret-123'])
            ->assertOk()->assertJsonPath('data.email', 'nouvel@exemple.tg');

        // Le même numéro qu'avant, renvoyé tel quel : pas de mot de passe demandé.
        $this->patchJson('/api/v1/me', ['name' => 'Ama', 'phone' => '+22899000001'])->assertOk();
    }

    public function test_identifiers_stay_unique_and_at_least_one_remains(): void
    {
        User::factory()->create(['phone' => '+22891111111', 'email' => 'pris@exemple.tg']);
        Sanctum::actingAs($this->client);

        $this->patchJson('/api/v1/me', ['phone' => '+22891111111', 'current_password' => 'secret-123'])
            ->assertUnprocessable()->assertJsonValidationErrors(['phone']);
        $this->patchJson('/api/v1/me', ['email' => 'pris@exemple.tg', 'current_password' => 'secret-123'])
            ->assertUnprocessable()->assertJsonValidationErrors(['email']);

        // P2 : on peut retirer l'e-mail, pas les deux identifiants.
        $this->patchJson('/api/v1/me', ['email' => null, 'current_password' => 'secret-123'])->assertOk();
        $this->patchJson('/api/v1/me', ['phone' => null, 'current_password' => 'secret-123'])
            ->assertUnprocessable()->assertJsonValidationErrors(['phone']);
    }
}
