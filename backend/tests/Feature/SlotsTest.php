<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

/**
 * Créneaux disponibles (risques R1, R2, R8). Lomé = UTC+0, horaires 09:00–18:00
 * du lundi au samedi, pas de 30 min, délai minimum 60 min.
 */
class SlotsTest extends TestCase
{
    use RefreshDatabase;

    private Salon $salon;

    private Service $service;

    protected function setUp(): void
    {
        parent::setUp();
        // Lundi 7 décembre 2026, 07:00 à Lomé.
        Carbon::setTestNow(Carbon::parse('2026-12-07 07:00:00', 'UTC'));
        $this->salon = Salon::factory()->approved()->withStandardHours()->create(['seats' => 1]);
        $this->service = Service::factory()->for($this->salon)->create(['duration_min' => 60]);
    }

    private function slots(string $date, ?Service $service = null): array
    {
        $service ??= $this->service;

        return $this->getJson("/api/v1/salons/{$this->salon->slug}/slots?service_id={$service->id}&date={$date}")
            ->assertOk()
            ->json('data.slots.*.time');
    }

    private function book(string $start, string $status = 'confirmed', ?Carbon $expiresAt = null): void
    {
        $startsAt = Carbon::parse($start, 'UTC');
        Booking::forceCreate([
            'reference' => 'T'.uniqid(),
            'user_id' => User::factory()->create()->id,
            'salon_id' => $this->salon->id,
            'service_id' => $this->service->id,
            'starts_at' => $startsAt,
            'ends_at' => $startsAt->copy()->addMinutes(60),
            'price' => 5000,
            'status' => $status,
            'expires_at' => $expiresAt,
        ]);
    }

    public function test_full_day_respects_opening_hours_and_duration(): void
    {
        $slots = $this->slots('2026-12-08');

        $this->assertSame('09:00', $slots[0]);
        $this->assertSame('17:00', end($slots)); // 17:00 + 60 min = fermeture
        $this->assertCount(17, $slots);
    }

    public function test_longer_service_ends_before_closing(): void
    {
        $long = Service::factory()->for($this->salon)->create(['duration_min' => 90]);

        $this->assertSame('16:30', last($this->slots('2026-12-08', $long)));
    }

    public function test_closed_weekday_and_closure_have_no_slots(): void
    {
        $this->assertSame([], $this->slots('2026-12-13')); // dimanche

        $this->salon->closures()->create(['date' => '2026-12-09', 'reason' => 'Congé']);
        $this->assertSame([], $this->slots('2026-12-09'));
    }

    public function test_today_hides_past_slots_and_respects_lead_time(): void
    {
        Carbon::setTestNow(Carbon::parse('2026-12-07 10:10:00', 'UTC'));

        $this->assertSame('11:30', $this->slots('2026-12-07')[0]);
    }

    public function test_confirmed_booking_blocks_overlapping_slots(): void
    {
        $this->book('2026-12-08 10:00:00');
        $slots = $this->slots('2026-12-08');

        $this->assertContains('09:00', $slots);
        $this->assertNotContains('09:30', $slots);
        $this->assertNotContains('10:00', $slots);
        $this->assertNotContains('10:30', $slots);
        $this->assertContains('11:00', $slots);
    }

    public function test_capacity_allows_parallel_bookings(): void
    {
        $this->salon->forceFill(['seats' => 2])->save();
        $this->book('2026-12-08 10:00:00');

        $this->assertContains('10:00', $this->slots('2026-12-08'));
    }

    public function test_pending_payment_blocks_until_it_expires(): void
    {
        $this->book('2026-12-08 10:00:00', 'pending_payment', now()->addMinutes(10));
        $this->book('2026-12-08 14:00:00', 'pending_payment', now()->subMinute());
        $this->book('2026-12-08 16:00:00', 'cancelled');
        $slots = $this->slots('2026-12-08');

        $this->assertNotContains('10:00', $slots);
        $this->assertContains('14:00', $slots);
        $this->assertContains('16:00', $slots);
    }

    public function test_invalid_requests_are_rejected(): void
    {
        $other = Service::factory()->create();
        $base = "/api/v1/salons/{$this->salon->slug}/slots";

        $this->getJson("$base?service_id={$other->id}&date=2026-12-08")->assertNotFound();
        $this->getJson("$base?service_id={$this->service->id}&date=2026-12-06")->assertUnprocessable(); // passé
        $this->getJson("$base?service_id={$this->service->id}&date=2027-03-01")->assertUnprocessable(); // trop loin
        $this->getJson("$base?date=2026-12-08")->assertUnprocessable();
    }
}
