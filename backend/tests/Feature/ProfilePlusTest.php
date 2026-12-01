<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\Conversation;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use App\Notifications\BookingConfirmed;
use App\Notifications\Channels\PushChannel;
use App\Notifications\NewMessage;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Profil haut de gamme (CONCEPTION §20, risques H7 à H10). */
class ProfilePlusTest extends TestCase
{
    use RefreshDatabase;

    private User $client;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('public');
        Carbon::setTestNow(Carbon::parse('2026-12-07 07:00:00', 'UTC'));
        $this->client = User::factory()->create(['name' => 'Ama Mensah', 'phone' => '+22890000001', 'password' => 'secret-123']);
    }

    private function booking(Salon $salon, Service $service, string $start): Booking
    {
        return Booking::forceCreate([
            'reference' => 'GU'.Str::upper(Str::random(6)), 'user_id' => $this->client->id, 'salon_id' => $salon->id,
            'service_id' => $service->id, 'starts_at' => Carbon::parse($start, 'UTC'),
            'ends_at' => Carbon::parse($start, 'UTC')->addHour(), 'price' => 5000, 'status' => 'confirmed', 'payment_status' => 'paid',
        ]);
    }

    public function test_profile_photo_add_and_remove(): void
    {
        Sanctum::actingAs($this->client);
        $url = $this->post('/api/v1/me/photo', ['image' => UploadedFile::fake()->image('moi.jpg', 800, 800)], ['Accept' => 'application/json'])
            ->assertOk()->json('data.photo');
        $this->assertNotNull($url);
        $path = $this->client->fresh()->photo;
        Storage::disk('public')->assertExists($path);

        $this->deleteJson('/api/v1/me/photo')->assertOk()->assertJsonPath('data.photo', null);
        Storage::disk('public')->assertMissing($path);
        $this->post('/api/v1/me/photo', ['image' => UploadedFile::fake()->create('x.pdf', 10, 'application/pdf')], ['Accept' => 'application/json'])->assertStatus(422);
    }

    public function test_change_password_h8(): void
    {
        $other = $this->client->createToken('autre')->plainTextToken;
        $mine = $this->client->createToken('moi')->plainTextToken;

        $this->withToken($mine)->postJson('/api/v1/me/password', ['current_password' => 'faux', 'password' => 'nouveau-456', 'password_confirmation' => 'nouveau-456'])
            ->assertStatus(422)->assertJsonValidationErrors('current_password');
        $this->withToken($mine)->postJson('/api/v1/me/password', ['current_password' => 'secret-123', 'password' => 'court', 'password_confirmation' => 'court'])
            ->assertStatus(422)->assertJsonValidationErrors('password');
        $this->withToken($mine)->postJson('/api/v1/me/password', ['current_password' => 'secret-123', 'password' => 'nouveau-456', 'password_confirmation' => 'nouveau-456'])
            ->assertNoContent();

        // Les autres appareils sont déconnectés, celui-ci reste connecté.
        $this->assertSame(1, $this->client->tokens()->count());
        $this->postJson('/api/v1/auth/login', ['login' => '+22890000001', 'password' => 'nouveau-456', 'device_name' => 't'])->assertOk();
    }

    public function test_notification_preferences_cut_push_but_keep_the_in_app_list_h9(): void
    {
        Sanctum::actingAs($this->client);
        $this->getJson('/api/v1/me')->assertJsonPath('data.notification_prefs.messages', true);
        $this->patchJson('/api/v1/me', ['notification_prefs' => ['messages' => false, 'inconnu' => true]])
            ->assertOk()
            ->assertJsonPath('data.notification_prefs.messages', false)
            ->assertJsonPath('data.notification_prefs.bookings', true)
            ->assertJsonMissingPath('data.notification_prefs.inconnu');

        $this->client->deviceTokens()->create(['token' => 'tok', 'platform' => 'android']);
        $owner = User::factory()->salonOwner()->create();
        $salon = Salon::factory()->approved()->create(['user_id' => $owner->id]);
        $conversation = Conversation::create(['user_id' => $this->client->id, 'salon_id' => $salon->id]);
        $message = $conversation->messages()->create(['sender_id' => $owner->id, 'side' => 'salon', 'kind' => 'text', 'body' => 'Bonjour', 'created_at' => now()]);

        $via = (new NewMessage($message))->via($this->client->fresh());
        $this->assertContains('database', $via);
        $this->assertNotContains(PushChannel::class, $via);

        $service = Service::factory()->for($salon)->create();
        $booking = $this->booking($salon, $service, '2026-12-08 10:00:00');
        $this->assertContains(PushChannel::class, (new BookingConfirmed($booking))->via($this->client->fresh()));
    }

    public function test_saved_addresses_h10(): void
    {
        Sanctum::actingAs($this->client);
        $id = $this->postJson('/api/v1/me/addresses', ['label' => 'Maison', 'address' => 'Bè Kpota, rue des Palmiers, portail bleu', 'lat' => 6.13, 'lng' => 1.24])
            ->assertCreated()->assertJsonPath('data.label', 'Maison')->json('data.id');
        $this->postJson('/api/v1/me/addresses', ['label' => 'Bureau', 'address' => 'court'])->assertStatus(422);
        $this->getJson('/api/v1/me/addresses')->assertJsonCount(1, 'data');
        $this->patchJson("/api/v1/me/addresses/{$id}", ['label' => 'Chez moi'])->assertOk()->assertJsonPath('data.label', 'Chez moi');

        $intrus = User::factory()->create();
        Sanctum::actingAs($intrus);
        $this->patchJson("/api/v1/me/addresses/{$id}", ['label' => 'Vol'])->assertNotFound();
        $this->deleteJson("/api/v1/me/addresses/{$id}")->assertNotFound();

        Sanctum::actingAs($this->client);
        for ($i = 0; $i < 9; $i++) {
            $this->postJson('/api/v1/me/addresses', ['label' => "A{$i}", 'address' => 'Adresse assez longue '.$i])->assertCreated();
        }
        $this->postJson('/api/v1/me/addresses', ['label' => 'Trop', 'address' => 'Adresse assez longue'])->assertStatus(422);
        $this->deleteJson("/api/v1/me/addresses/{$id}")->assertNoContent();
    }

    public function test_beauty_profile_is_shared_only_with_consent_h7(): void
    {
        Sanctum::actingAs($this->client);
        $this->patchJson('/api/v1/me', ['beauty_profile' => [
            'hair_type' => 'crépus', 'hair_length' => 'mi-longs', 'sensitivities' => 'Allergie au henné', 'preferences' => 'Pas trop serré',
        ]])->assertOk()
            ->assertJsonPath('data.beauty_profile.hair_type', 'crépus')
            ->assertJsonPath('data.share_beauty_profile', false);
        $this->patchJson('/api/v1/me', ['beauty_profile' => ['sensitivities' => str_repeat('a', 281)]])->assertStatus(422);

        $owner = User::factory()->salonOwner()->create();
        $salon = Salon::factory()->approved()->create(['user_id' => $owner->id]);
        $service = Service::factory()->for($salon)->create();
        $this->booking($salon, $service, '2026-12-08 10:00:00');

        Sanctum::actingAs($owner);
        $this->getJson('/api/v1/pro/bookings?date=2026-12-08')->assertOk()->assertJsonPath('data.0.client.beauty_profile', null);

        Sanctum::actingAs($this->client);
        $this->patchJson('/api/v1/me', ['share_beauty_profile' => true])->assertOk();
        Sanctum::actingAs($owner);
        $this->getJson('/api/v1/pro/bookings?date=2026-12-08')->assertJsonPath('data.0.client.beauty_profile.sensitivities', 'Allergie au henné');
    }

    public function test_default_mobile_money_number(): void
    {
        Sanctum::actingAs($this->client);
        $this->patchJson('/api/v1/me', ['payment_provider' => 'flooz', 'payment_phone' => '96 00 00 01'])
            ->assertOk()->assertJsonPath('data.payment_provider', 'flooz')->assertJsonPath('data.payment_phone', '+22896000001');
        $this->patchJson('/api/v1/me', ['payment_provider' => 'paypal'])->assertStatus(422);
    }

    public function test_app_config_gives_support_contacts(): void
    {
        config(['glowup.support_whatsapp' => '+22890112233', 'glowup.support_email' => null]);
        $this->getJson('/api/v1/app-config')->assertOk()
            ->assertJsonPath('data.support_whatsapp', '22890112233')
            ->assertJsonPath('data.support_email', null);
    }
}
