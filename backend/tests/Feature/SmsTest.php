<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use App\Notifications\BookingCancelledBySalon;
use App\Notifications\BookingConfirmed;
use App\Notifications\BookingReminder;
use App\Notifications\Channels\SmsChannel;
use App\Notifications\NewReview;
use App\Sms\SmsSender;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Notifications\AnonymousNotifiable;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Notification;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** SMS pour les messages qui comptent (CONCEPTION §15, risques N6 à N8). */
class SmsTest extends TestCase
{
    use RefreshDatabase;

    private Booking $booking;

    protected function setUp(): void
    {
        parent::setUp();
        Carbon::setTestNow(Carbon::parse('2026-12-07 07:00:00', 'UTC'));
        config(['glowup.sms_driver' => 'log']);
        $salon = Salon::factory()->approved()->withStandardHours()->create(['name' => 'Maison Akossiwa', 'seats' => 2]);
        $service = Service::factory()->for($salon)->create(['name' => 'Tresses box braids', 'price' => 15000, 'duration_min' => 60]);
        $this->booking = Booking::forceCreate([
            'reference' => 'GUAB12CD', 'user_id' => User::factory()->create(['phone' => '+22890112233'])->id,
            'salon_id' => $salon->id, 'service_id' => $service->id,
            'starts_at' => Carbon::parse('2026-12-08 10:00', 'UTC'), 'ends_at' => Carbon::parse('2026-12-08 11:00', 'UTC'),
            'price' => 15000, 'status' => 'confirmed', 'payment_status' => 'paid',
        ]);
    }

    public function test_only_important_messages_go_by_sms(): void
    {
        $user = $this->booking->user;
        $this->assertContains(SmsChannel::class, (new BookingConfirmed($this->booking))->via($user));
        $this->assertContains(SmsChannel::class, (new BookingReminder($this->booking, '24h'))->via($user));
        $this->assertContains(SmsChannel::class, (new BookingCancelledBySalon($this->booking))->via($user));
        $this->assertNotContains(SmsChannel::class, (new BookingReminder($this->booking, '2h'))->via($user)); // N8 : un seul rappel par SMS
        $this->assertNotContains(SmsChannel::class, (new NewReview($this->makeReview()))->via($this->booking->salon->owner));
    }

    public function test_sms_is_off_without_driver_or_phone(): void
    {
        config(['glowup.sms_driver' => 'none']);
        $this->assertNotContains(SmsChannel::class, (new BookingConfirmed($this->booking))->via($this->booking->user));

        config(['glowup.sms_driver' => 'log']);
        $this->booking->user->forceFill(['phone' => null])->save();
        $this->assertNotContains(SmsChannel::class, (new BookingConfirmed($this->booking))->via($this->booking->user->fresh()));
    }

    public function test_sms_text_fits_one_message_without_accents(): void
    {
        // N7 : un accent fait passer le SMS en Unicode (70 caractères) : on reste en 160 « simples ».
        foreach ([new BookingConfirmed($this->booking), new BookingReminder($this->booking, '24h'), new BookingCancelledBySalon($this->booking)] as $n) {
            $text = $n->toSms($this->booking->user);
            $this->assertLessThanOrEqual(160, strlen($text), $text);
            $this->assertMatchesRegularExpression('/^[\x20-\x7E]+$/', $text, $text);
        }
        $this->assertStringContainsString('GUAB12CD', (new BookingConfirmed($this->booking))->toSms($this->booking->user));
        $this->assertStringContainsString('Maison Akossiwa', (new BookingConfirmed($this->booking))->toSms($this->booking->user));
    }

    public function test_channel_sends_to_the_phone_number(): void
    {
        $sent = [];
        $this->app->instance(SmsSender::class, new class($sent) implements SmsSender
        {
            public function __construct(private array &$sent) {}

            public function send(string $phone, string $text): bool
            {
                $this->sent[] = [$phone, $text];

                return true;
            }
        });

        $this->booking->user->notifyNow(new BookingConfirmed($this->booking), [SmsChannel::class]);

        $this->assertCount(1, $sent);
        $this->assertSame('+22890112233', $sent[0][0]);
    }

    public function test_walk_in_client_with_phone_gets_confirmation_and_reminder_by_sms(): void
    {
        Notification::fake();
        $owner = $this->booking->salon->owner;
        Sanctum::actingAs($owner);

        $this->postJson('/api/v1/pro/bookings', [
            'service_id' => $this->booking->service_id, 'starts_at' => '2026-12-08T10:00:00Z',
            'client_name' => 'Ama K.', 'client_phone' => '+228 99 00 00 01',
        ])->assertCreated();
        $this->postJson('/api/v1/pro/bookings', [
            'service_id' => $this->booking->service_id, 'starts_at' => '2026-12-08T14:00:00Z', 'client_name' => 'Sans numéro',
        ])->assertCreated();

        Notification::assertSentOnDemand(BookingConfirmed::class,
            fn ($n, $channels, AnonymousNotifiable $to) => $channels === [SmsChannel::class] && $to->routeNotificationFor(SmsChannel::class) === '+22899000001');
        Notification::assertSentOnDemandTimes(BookingConfirmed::class, 1);

        // Rappel de la veille, lui aussi par SMS.
        $this->travelTo(Carbon::parse('2026-12-07 11:00', 'UTC'));
        $this->artisan('bookings:remind')->assertSuccessful();
        Notification::assertSentOnDemand(BookingReminder::class,
            fn ($n, $channels, AnonymousNotifiable $to) => $to->routeNotificationFor(SmsChannel::class) === '+22899000001');
    }

    private function makeReview()
    {
        return $this->booking->review()->forceCreate([
            'booking_id' => $this->booking->id, 'user_id' => $this->booking->user_id, 'salon_id' => $this->booking->salon_id,
            'rating' => 5, 'comment' => 'Super', 'status' => 'visible',
        ]);
    }
}
