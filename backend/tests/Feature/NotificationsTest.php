<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\DeviceToken;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use App\Notifications\BookingCancelledByClient;
use App\Notifications\BookingCancelledBySalon;
use App\Notifications\BookingConfirmed;
use App\Notifications\BookingReminder;
use App\Notifications\Channels\PushChannel;
use App\Notifications\Channels\SmsChannel;
use App\Notifications\NewBooking;
use App\Notifications\RefundIssued;
use App\Notifications\SalonApproved;
use App\Notifications\SalonRejected;
use App\Payments\PaymentManager;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Notifications (risques N1 à N7). « Maintenant » = lundi 7/12/2026 07:00 à Lomé (UTC+0). */
class NotificationsTest extends TestCase
{
    use RefreshDatabase;

    private Salon $salon;

    private Service $service;

    private User $client;

    protected function setUp(): void
    {
        parent::setUp();
        Carbon::setTestNow(Carbon::parse('2026-12-07 07:00:00', 'UTC'));
        config(['glowup.payment_driver' => 'fake', 'glowup.push_driver' => 'log']);
        $this->salon = Salon::factory()->approved()->withStandardHours()->create(['name' => 'Maison Test']);
        $this->service = Service::factory()->for($this->salon)->create(['name' => 'Tresses', 'price' => 7500]);
        $this->client = User::factory()->create(['name' => 'Ama Mensah', 'email' => 'ama@glowup.test', 'phone' => '+22890000001']);
    }

    private function booking(array $attrs = []): Booking
    {
        $starts = Carbon::parse($attrs['starts_at'] ?? '2026-12-09 10:00:00', 'UTC');
        unset($attrs['starts_at']);

        return Booking::forceCreate(array_merge([
            'reference' => 'GU'.Str::upper(Str::random(6)),
            'user_id' => $this->client->id,
            'salon_id' => $this->salon->id,
            'service_id' => $this->service->id,
            'starts_at' => $starts,
            'ends_at' => $starts->copy()->addHour(),
            'price' => 7500,
            'status' => 'confirmed',
            'payment_status' => 'paid',
            'created_at' => now()->subDays(3),
        ], $attrs));
    }

    /** Réservation impayée + paiement en attente, puis validation par le prestataire. */
    private function confirmByPayment(): array
    {
        $b = $this->booking(['status' => 'pending_payment', 'payment_status' => 'unpaid', 'expires_at' => now()->addMinutes(15)]);
        $p = app(PaymentManager::class)->start($b, 'tmoney', '+22890000001');
        $payload = ['provider_ref' => $p->provider_ref, 'status' => 'succeeded', 'amount' => 7500];

        return [$b, $p, $payload];
    }

    // ---------- Confirmation (N4, N5) ----------

    public function test_payment_confirmation_notifies_client_and_salon_once(): void
    {
        Notification::fake();
        [$b, $p, $payload] = $this->confirmByPayment();

        app(PaymentManager::class)->apply($p, $payload);
        app(PaymentManager::class)->apply($p->fresh(), $payload); // webhook rejoué

        Notification::assertSentToTimes($this->client, BookingConfirmed::class, 1);
        Notification::assertSentToTimes($this->salon->owner, NewBooking::class, 1);
    }

    public function test_failed_payment_notifies_nobody(): void
    {
        Notification::fake();
        [$b, $p, $payload] = $this->confirmByPayment();

        app(PaymentManager::class)->apply($p, ['status' => 'failed'] + $payload);

        Notification::assertNothingSent();
    }

    // ---------- Annulations ----------

    public function test_client_cancellation_notifies_salon(): void
    {
        Notification::fake();
        $b = $this->booking();
        Sanctum::actingAs($this->client);

        $this->postJson("/api/v1/bookings/{$b->reference}/cancel", ['reason' => 'Empêchement'])->assertOk();

        Notification::assertSentTo($this->salon->owner, BookingCancelledByClient::class);
        Notification::assertNotSentTo($this->client, BookingCancelledByClient::class);
    }

    public function test_salon_cancellation_notifies_client_with_reason_and_refund(): void
    {
        Notification::fake();
        $b = $this->booking();
        Sanctum::actingAs($this->salon->owner);

        $this->postJson("/api/v1/pro/bookings/{$b->reference}/cancel", ['reason' => 'Coiffeuse malade'])->assertOk();

        Notification::assertSentTo($this->client, BookingCancelledBySalon::class, function ($n) {
            $data = $n->toArray($this->client);

            return str_contains($data['body'], 'Coiffeuse malade') && str_contains($data['body'], 'rembours');
        });
    }

    // ---------- Rappels (N1, N2) ----------

    public function test_reminders_are_sent_once_at_24h_and_2h(): void
    {
        Notification::fake();
        $tomorrow = $this->booking(['starts_at' => '2026-12-08 06:30:00']);   // dans 23 h 30
        $soon = $this->booking(['starts_at' => '2026-12-07 08:30:00']);       // dans 1 h 30

        $this->artisan('bookings:remind')->assertSuccessful();
        $this->artisan('bookings:remind')->assertSuccessful(); // relancée : aucun doublon

        Notification::assertSentToTimes($this->client, BookingReminder::class, 2);
        Notification::assertSentTo($this->client, BookingReminder::class, fn ($n) => $n->booking->is($tomorrow) && $n->kind === '24h');
        Notification::assertSentTo($this->client, BookingReminder::class, fn ($n) => $n->booking->is($soon) && $n->kind === '2h');
        $this->assertNotNull($tomorrow->fresh()->reminded_24h_at);
        $this->assertNotNull($soon->fresh()->reminded_2h_at);
    }

    public function test_no_reminder_for_cancelled_or_last_minute_bookings(): void
    {
        Notification::fake();
        $this->booking(['starts_at' => '2026-12-08 06:30:00', 'status' => 'cancelled', 'payment_status' => 'refund_due']);
        $this->booking(['starts_at' => '2026-12-07 08:30:00', 'status' => 'pending_payment', 'payment_status' => 'unpaid', 'expires_at' => now()->addMinutes(10)]);
        $this->booking(['starts_at' => '2026-12-08 06:30:00', 'created_at' => now()->subMinutes(10)]); // réservé il y a 10 min

        $this->artisan('bookings:remind')->assertSuccessful();

        Notification::assertNotSentTo($this->client, BookingReminder::class);
    }

    // ---------- Admin ----------

    public function test_admin_decisions_and_refunds_are_notified(): void
    {
        Notification::fake();
        $admin = User::factory()->admin()->create();
        $pending = Salon::factory()->withStandardHours()->create();
        Service::factory()->for($pending)->create();
        $other = Salon::factory()->create();
        $refund = $this->booking(['status' => 'cancelled', 'payment_status' => 'refund_due']);
        Sanctum::actingAs($admin);

        $this->postJson("/api/v1/admin/salons/{$pending->id}/approve")->assertOk();
        $this->postJson("/api/v1/admin/salons/{$other->id}/reject", ['reason' => 'Ajoutez des photos.'])->assertOk();
        $this->postJson("/api/v1/admin/bookings/{$refund->reference}/refunded")->assertOk();

        Notification::assertSentTo($pending->owner, SalonApproved::class);
        Notification::assertSentTo($other->owner, SalonRejected::class, fn ($n) => str_contains($n->toArray($other->owner)['body'], 'Ajoutez des photos.'));
        Notification::assertSentTo($this->client, RefundIssued::class);
    }

    // ---------- Canaux (N3) ----------

    public function test_channels_depend_on_email_and_devices(): void
    {
        $b = $this->booking();
        $noEmail = User::factory()->create(['email' => null]);

        // SMS en plus pour la confirmation quand le compte a un téléphone (N6, §15).
        $this->assertSame(['database', SmsChannel::class, 'mail'], (new BookingConfirmed($b))->via($this->client));
        $noEmail->forceFill(['phone' => null])->save();
        $this->assertSame(['database'], (new BookingConfirmed($b))->via($noEmail));

        DeviceToken::forceCreate(['user_id' => $this->client->id, 'token' => 'tok-1', 'platform' => 'android']);
        $this->assertContains(PushChannel::class, (new BookingConfirmed($b))->via($this->client->fresh()));
    }

    public function test_push_never_shows_client_phone_on_lock_screen(): void
    {
        $b = $this->booking();
        $push = (new NewBooking($b))->toPush($this->salon->owner);

        $this->assertStringNotContainsString('+22890000001', $push['title'].$push['body']);
        $this->assertSame($b->reference, $push['data']['booking']);
    }

    public function test_mail_is_in_french_with_booking_details(): void
    {
        $b = $this->booking();
        $mail = (new BookingConfirmed($b))->toMail($this->client);
        $text = implode(' ', array_merge([$mail->subject], $mail->introLines, $mail->outroLines));

        $this->assertStringContainsString('Maison Test', $text);
        $this->assertStringContainsString('Tresses', $text);
        $this->assertStringContainsString('7 500', $text);
    }

    public function test_notifications_are_queued_after_commit(): void
    {
        $n = new BookingConfirmed($this->booking());
        $this->assertInstanceOf(ShouldQueue::class, $n);
        $this->assertTrue($n->afterCommit);
    }

    // ---------- API (N6, N7) ----------

    public function test_user_reads_only_own_notifications_and_marks_them_read(): void
    {
        $b = $this->booking();
        $this->client->notifyNow(new BookingConfirmed($b), ['database']);
        $this->salon->owner->notifyNow(new NewBooking($b), ['database']);
        Sanctum::actingAs($this->client);

        $res = $this->getJson('/api/v1/me/notifications')->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.type', 'booking.confirmed')
            ->assertJsonPath('data.0.link', "/booking/{$b->reference}")
            ->assertJsonPath('meta.unread', 1);
        $this->assertNull($res->json('data.0.read_at'));

        $this->postJson('/api/v1/me/notifications/read')->assertOk()->assertJsonPath('meta.unread', 0);
        $this->assertSame(1, $this->salon->owner->unreadNotifications()->count()); // pas touché
    }

    public function test_device_token_registration_moves_token_to_latest_user(): void
    {
        $this->postJson('/api/v1/me/devices', ['token' => 'x'])->assertUnauthorized();

        Sanctum::actingAs($this->client);
        $this->postJson('/api/v1/me/devices', ['token' => 'abc123', 'platform' => 'android'])->assertNoContent();
        $this->postJson('/api/v1/me/devices', ['token' => 'abc123', 'platform' => 'android'])->assertNoContent();
        $this->assertSame(1, DeviceToken::where('token', 'abc123')->count());

        $other = User::factory()->create();
        Sanctum::actingAs($other);
        $this->postJson('/api/v1/me/devices', ['token' => 'abc123', 'platform' => 'android'])->assertNoContent();
        $this->assertSame($other->id, DeviceToken::where('token', 'abc123')->value('user_id'));

        $this->postJson('/api/v1/me/devices/remove', ['token' => 'abc123'])->assertNoContent();
        $this->assertDatabaseMissing('device_tokens', ['token' => 'abc123']);
    }
}
