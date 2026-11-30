<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\Conversation;
use App\Models\DeviceToken;
use App\Models\Review;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Suppression de compte (CONCEPTION §17, risques D1 à D5). */
class AccountDeletionTest extends TestCase
{
    use RefreshDatabase;

    private User $client;

    private Salon $salon;

    private Service $service;

    protected function setUp(): void
    {
        parent::setUp();
        Carbon::setTestNow(Carbon::parse('2026-12-07 07:00:00', 'UTC'));
        $this->client = User::factory()->create([
            'name' => 'Ama Mensah', 'phone' => '+22890000001', 'email' => 'ama@exemple.tg', 'password' => 'secret-123',
        ]);
        $this->salon = Salon::factory()->approved()->create();
        $this->service = Service::factory()->for($this->salon)->create();
    }

    private function booking(User $user, string $start, array $attrs = []): Booking
    {
        return Booking::forceCreate($attrs + [
            'reference' => 'GU'.Str::upper(Str::random(6)), 'user_id' => $user->id, 'salon_id' => $this->salon->id,
            'service_id' => $this->service->id, 'starts_at' => Carbon::parse($start, 'UTC'),
            'ends_at' => Carbon::parse($start, 'UTC')->addHour(), 'price' => 5000, 'status' => 'completed', 'payment_status' => 'paid',
        ]);
    }

    public function test_password_is_required(): void
    {
        Sanctum::actingAs($this->client);

        $this->deleteJson('/api/v1/me', ['password' => 'faux'])->assertUnprocessable()->assertJsonValidationErrors(['password']);
        $this->assertSame('active', $this->client->fresh()->status);
    }

    public function test_personal_data_is_erased_and_history_is_kept_anonymously(): void
    {
        $past = $this->booking($this->client, '2026-11-20 10:00');
        Review::forceCreate(['booking_id' => $past->id, 'user_id' => $this->client->id, 'salon_id' => $this->salon->id, 'rating' => 5, 'comment' => 'Top', 'status' => 'visible']);
        $this->client->favorites()->attach($this->salon->id);
        DeviceToken::forceCreate(['user_id' => $this->client->id, 'token' => 'tok-1', 'platform' => 'android']);
        $conv = Conversation::create(['user_id' => $this->client->id, 'salon_id' => $this->salon->id]);
        $conv->messages()->create(['sender_id' => $this->client->id, 'side' => 'client', 'body' => 'Bonjour', 'created_at' => now()]);
        $this->client->createToken('mobile');
        Sanctum::actingAs($this->client);

        $this->deleteJson('/api/v1/me', ['password' => 'secret-123'])->assertNoContent();

        $user = $this->client->fresh();
        $this->assertSame('deleted', $user->status);
        $this->assertSame([null, null, null], [$user->phone, $user->email, $user->photo]);
        $this->assertSame(User::DELETED_NAME, $user->name);
        $this->assertSame(0, $user->favorites()->count());
        $this->assertSame(0, DeviceToken::where('user_id', $user->id)->count());
        $this->assertSame(0, $user->tokens()->count());
        $this->assertSame(0, Conversation::where('user_id', $user->id)->count());
        // Historique gardé, sans nom : le salon a besoin de ses comptes, l'avis reste.
        $this->assertNotNull(Booking::find($past->id));
        $this->getJson("/api/v1/salons/{$this->salon->slug}")->assertJsonPath('data.reviews.0.author', User::DELETED_NAME);
    }

    public function test_phone_and_email_are_freed_and_login_is_impossible(): void
    {
        Sanctum::actingAs($this->client);
        $this->deleteJson('/api/v1/me', ['password' => 'secret-123'])->assertNoContent();
        app('auth')->forgetGuards();

        $this->postJson('/api/v1/auth/login', ['login' => '+22890000001', 'password' => 'secret-123', 'device_name' => 't'])->assertUnprocessable();
        // D5 : on peut se réinscrire avec le même numéro.
        $this->postJson('/api/v1/auth/register', [
            'name' => 'Ama M.', 'phone' => '+22890000001', 'password' => 'nouveau-123', 'device_name' => 't',
        ])->assertCreated();
    }

    public function test_refused_with_an_upcoming_paid_booking_or_a_pending_refund(): void
    {
        $upcoming = $this->booking($this->client, '2026-12-09 10:00', ['status' => 'confirmed']);
        Sanctum::actingAs($this->client);

        $this->deleteJson('/api/v1/me', ['password' => 'secret-123'])->assertStatus(409)
            ->assertJsonPath('message', fn ($m) => str_contains($m, 'rendez-vous à venir'));

        $upcoming->forceFill(['status' => 'cancelled', 'payment_status' => 'refund_due'])->save();
        $this->deleteJson('/api/v1/me', ['password' => 'secret-123'])->assertStatus(409)
            ->assertJsonPath('message', fn ($m) => str_contains($m, 'remboursement'));

        $upcoming->forceFill(['payment_status' => 'refunded'])->save();
        $this->deleteJson('/api/v1/me', ['password' => 'secret-123'])->assertNoContent();
    }

    public function test_salon_account_hides_the_salon_but_not_while_clients_are_expected(): void
    {
        $owner = User::factory()->salonOwner()->create(['password' => 'secret-123']);
        $this->salon->forceFill(['user_id' => $owner->id])->save();
        $expected = $this->booking($this->client, '2026-12-09 10:00', ['status' => 'confirmed']);
        Sanctum::actingAs($owner);

        $this->deleteJson('/api/v1/me', ['password' => 'secret-123'])->assertStatus(409)
            ->assertJsonPath('message', fn ($m) => str_contains($m, 'clientes'));

        $expected->forceFill(['status' => 'cancelled', 'payment_status' => 'refunded'])->save();
        $this->deleteJson('/api/v1/me', ['password' => 'secret-123'])->assertNoContent();
        $this->assertSame('deleted', $this->salon->fresh()->status);
        $this->getJson("/api/v1/salons/{$this->salon->slug}")->assertNotFound();
    }
}
