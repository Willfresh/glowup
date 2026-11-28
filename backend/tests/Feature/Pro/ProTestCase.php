<?php

namespace Tests\Feature\Pro;

use App\Models\Booking;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Str;
use Tests\TestCase;

/**
 * Base des tests de l'espace salon.
 * « Maintenant » = lundi 7 décembre 2026, 07:00 à Lomé (UTC+0).
 */
abstract class ProTestCase extends TestCase
{
    use RefreshDatabase;

    protected User $owner;

    protected Salon $salon;

    protected function setUp(): void
    {
        parent::setUp();
        Carbon::setTestNow(Carbon::parse('2026-12-07 07:00:00', 'UTC'));
        $this->owner = User::factory()->salonOwner()->create();
        $this->salon = Salon::factory()->approved()->withStandardHours()->create(['user_id' => $this->owner->id, 'seats' => 2]);
    }

    /** Réservation posée directement en base (pas de passage par le paiement). */
    protected function booking(array $attrs = [], ?Service $service = null): Booking
    {
        $service ??= Service::factory()->for($this->salon)->create(['price' => 5000, 'duration_min' => 60]);
        $starts = Carbon::parse($attrs['starts_at'] ?? '2026-12-08 10:00:00', 'UTC');
        unset($attrs['starts_at']);

        return Booking::forceCreate(array_merge([
            'reference' => 'GU'.Str::upper(Str::random(6)),
            'user_id' => User::factory()->create()->id,
            'salon_id' => $service->salon_id,
            'service_id' => $service->id,
            'starts_at' => $starts,
            'ends_at' => $starts->copy()->addMinutes($service->duration_min),
            'price' => $service->price,
            'status' => 'confirmed',
            'payment_status' => 'paid',
        ], $attrs));
    }
}
