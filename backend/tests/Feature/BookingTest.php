<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/**
 * Réservation (risques R1 double réservation, R2 créneau bloqué par un impayé).
 * Lundi 7 décembre 2026, 07:00 à Lomé (UTC+0) ; salon ouvert 09:00–18:00, 1 poste.
 */
class BookingTest extends TestCase
{
    use RefreshDatabase;

    private Salon $salon;

    private Service $service;

    private User $client;

    protected function setUp(): void
    {
        parent::setUp();
        Carbon::setTestNow(Carbon::parse('2026-12-07 07:00:00', 'UTC'));
        $this->salon = Salon::factory()->approved()->withStandardHours()->create(['seats' => 1]);
        $this->service = Service::factory()->for($this->salon)->create(['duration_min' => 60, 'price' => 7500]);
        $this->client = User::factory()->create();
    }

    private function book(string $startsAt = '2026-12-08T10:00:00Z', ?Service $service = null)
    {
        return $this->postJson('/api/v1/bookings', [
            'salon' => $this->salon->slug,
            'service_id' => ($service ?? $this->service)->id,
            'starts_at' => $startsAt,
        ]);
    }

    public function test_guest_cannot_book(): void
    {
        $this->book()->assertUnauthorized();
    }

    public function test_client_books_a_free_slot_with_frozen_price(): void
    {
        Sanctum::actingAs($this->client);

        $res = $this->book()->assertCreated()
            ->assertJsonPath('data.status', 'pending_payment')
            ->assertJsonPath('data.price', 7500)
            ->assertJsonPath('data.starts_at', '2026-12-08T10:00:00Z')
            ->assertJsonPath('data.ends_at', '2026-12-08T11:00:00Z')
            ->assertJsonPath('data.salon.slug', $this->salon->slug);

        $this->assertMatchesRegularExpression('/^GU[A-Z0-9]{6}$/', $res->json('data.reference'));
        $this->assertSame('2026-12-07T07:15:00Z', $res->json('data.expires_at'));

        // Le prix est figé : un changement de tarif ne touche pas la réservation.
        $this->service->update(['price' => 9000]);
        $this->assertSame(7500, Booking::first()->price);
    }

    public function test_same_slot_cannot_be_booked_twice(): void
    {
        Sanctum::actingAs($this->client);
        $this->book()->assertCreated();

        Sanctum::actingAs(User::factory()->create());
        $this->book()->assertStatus(409);
        $this->book('2026-12-08T10:30:00Z')->assertStatus(409); // chevauchement
        $this->book('2026-12-08T11:00:00Z')->assertCreated();
    }

    public function test_retrying_the_same_booking_returns_it_instead_of_refusing(): void
    {
        // U4 : réponse perdue, la cliente renvoie la même demande : on lui rend sa réservation.
        Sanctum::actingAs($this->client);
        $ref = $this->book()->assertCreated()->json('data.reference');

        $this->book()->assertOk()->assertJsonPath('data.reference', $ref);
        $this->assertSame(1, Booking::count());
    }

    public function test_client_cannot_be_in_two_salons_at_the_same_time(): void
    {
        // R9 : une cliente ne peut pas avoir deux rendez-vous qui se chevauchent, même dans deux salons.
        $other = Salon::factory()->approved()->withStandardHours()->create(['seats' => 1, 'name' => 'Kossi Barber Club']);
        $otherService = Service::factory()->for($other)->create(['duration_min' => 60]);
        Sanctum::actingAs($this->client);
        $this->book('2026-12-08T10:00:00Z')->assertCreated();

        $res = $this->postJson('/api/v1/bookings', ['salon' => $other->slug, 'service_id' => $otherService->id, 'starts_at' => '2026-12-08T10:30:00Z']);
        $res->assertStatus(409);
        $this->assertStringContainsString($this->salon->name, $res->json('message'));

        // Juste après : accepté. Un RDV annulé ou expiré ne bloque pas.
        $this->postJson('/api/v1/bookings', ['salon' => $other->slug, 'service_id' => $otherService->id, 'starts_at' => '2026-12-08T11:00:00Z'])->assertCreated();
    }

    public function test_slot_must_be_a_real_available_slot(): void
    {
        Sanctum::actingAs($this->client);

        $this->book('2026-12-08T10:10:00Z')->assertStatus(409);   // hors grille
        $this->book('2026-12-08T17:30:00Z')->assertStatus(409);   // déborde la fermeture
        $this->book('2026-12-13T10:00:00Z')->assertStatus(409);   // dimanche fermé
        $this->book('2026-12-07T07:30:00Z')->assertStatus(409);   // délai minimum
    }

    public function test_inactive_service_or_unapproved_salon_is_refused(): void
    {
        Sanctum::actingAs($this->client);
        $inactive = Service::factory()->for($this->salon)->create(['is_active' => false]);
        $this->book(service: $inactive)->assertNotFound();

        $this->salon->forceFill(['status' => 'suspended'])->save();
        $this->book()->assertNotFound();
    }

    public function test_owner_cannot_book_own_salon(): void
    {
        Sanctum::actingAs($this->salon->owner);
        $this->book()->assertForbidden();
    }

    public function test_limit_of_simultaneous_unpaid_bookings(): void
    {
        Sanctum::actingAs($this->client);
        $this->book('2026-12-08T09:00:00Z')->assertCreated();
        $this->book('2026-12-08T11:00:00Z')->assertCreated();
        $this->book('2026-12-08T13:00:00Z')->assertCreated();
        $this->book('2026-12-08T15:00:00Z')->assertStatus(429);
    }

    public function test_unpaid_bookings_expire_and_free_the_slot(): void
    {
        Sanctum::actingAs($this->client);
        $ref = $this->book()->json('data.reference');

        Carbon::setTestNow(now()->addMinutes(16));
        $this->artisan('bookings:expire')->assertSuccessful();

        $this->assertSame('expired', Booking::where('reference', $ref)->value('status'));
        Sanctum::actingAs(User::factory()->create());
        $this->book()->assertCreated();
    }

    public function test_client_lists_and_reads_only_own_bookings(): void
    {
        Sanctum::actingAs($this->client);
        $ref = $this->book()->json('data.reference');

        $this->getJson('/api/v1/bookings')->assertOk()->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.reference', $ref);
        $this->getJson("/api/v1/bookings/{$ref}")->assertOk()
            ->assertJsonPath('data.service.name', $this->service->name);

        Sanctum::actingAs(User::factory()->create());
        $this->getJson('/api/v1/bookings')->assertJsonCount(0, 'data');
        $this->getJson("/api/v1/bookings/{$ref}")->assertNotFound();
    }

    public function test_cancellation_free_until_24_hours_before(): void
    {
        Sanctum::actingAs($this->client);
        $early = $this->book('2026-12-09T10:00:00Z')->json('data.reference');
        $late = $this->book('2026-12-08T09:00:00Z')->json('data.reference');
        Booking::whereIn('reference', [$early, $late])->update(['status' => 'confirmed', 'payment_status' => 'paid']);

        Carbon::setTestNow(Carbon::parse('2026-12-07 12:00:00', 'UTC'));

        $this->postJson("/api/v1/bookings/{$early}/cancel", ['reason' => 'Empêchement'])->assertOk()
            ->assertJsonPath('data.status', 'cancelled')
            ->assertJsonPath('data.payment_status', 'refund_due');

        // 21 h avant : trop tard pour annuler gratuitement.
        $this->postJson("/api/v1/bookings/{$late}/cancel")->assertUnprocessable();
    }

    public function test_unpaid_booking_can_always_be_cancelled(): void
    {
        Sanctum::actingAs($this->client);
        $ref = $this->book('2026-12-07T09:00:00Z')->json('data.reference');

        $this->postJson("/api/v1/bookings/{$ref}/cancel")->assertOk()
            ->assertJsonPath('data.status', 'cancelled')
            ->assertJsonPath('data.payment_status', 'unpaid');
    }
}
