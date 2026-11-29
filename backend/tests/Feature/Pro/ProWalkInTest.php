<?php

namespace Tests\Feature\Pro;

use App\Models\Booking;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use App\Notifications\BookingCancelledBySalon;
use App\Notifications\Channels\SmsChannel;
use Illuminate\Support\Facades\Notification;
use Laravel\Sanctum\Sanctum;

/**
 * Rendez-vous ajoutés par le salon (appel, client de passage) : CONCEPTION §15, risques S10 à S12.
 * « Maintenant » = lundi 7 décembre 2026, 07:00 à Lomé ; salon lun-sam 09:00-18:00, 2 postes.
 */
class ProWalkInTest extends ProTestCase
{
    private Service $service;

    protected function setUp(): void
    {
        parent::setUp();
        $this->service = Service::factory()->for($this->salon)->create(['name' => 'Tresses', 'price' => 15000, 'duration_min' => 60]);
    }

    private function add(array $body = [])
    {
        return $this->postJson('/api/v1/pro/bookings', $body + [
            'service_id' => $this->service->id,
            'starts_at' => '2026-12-07T10:00:00Z',
            'client_name' => 'Ama K.',
            'client_phone' => '+228 90 12 34 56',
        ]);
    }

    public function test_salon_adds_a_booking_paid_on_site_that_blocks_the_slot(): void
    {
        Notification::fake();
        Sanctum::actingAs($this->owner);

        $this->add()->assertCreated()
            ->assertJsonPath('data.status', 'confirmed')
            ->assertJsonPath('data.payment_status', 'on_site')
            ->assertJsonPath('data.source', 'salon')
            ->assertJsonPath('data.client.name', 'Ama K.')
            ->assertJsonPath('data.client.phone', '+22890123456')
            ->assertJsonPath('data.price', 15000);

        // Visible dans l'agenda.
        $this->getJson('/api/v1/pro/bookings?from=2026-12-07')->assertJsonPath('data.0.client.name', 'Ama K.');

        // 2 postes : un 2e passe, le 3e est refusé (S10 : mêmes règles que l'appli).
        $this->add(['client_name' => 'Kossi'])->assertCreated();
        $this->add(['client_name' => 'Trop'])->assertStatus(409);
        $this->getJson("/api/v1/salons/{$this->salon->slug}/slots?service_id={$this->service->id}&date=2026-12-07")
            ->assertJsonMissing(['time' => '10:00']);
        // Rien pour le salon (c'est lui qui saisit) ; le client reçoit un SMS (voir SmsTest).
        Notification::assertNothingSentTo($this->owner);
    }

    public function test_walk_in_can_start_now_without_the_client_lead_time(): void
    {
        $this->travelTo(now()->setTime(10, 10));
        Sanctum::actingAs($this->owner);

        // Une cliente en ligne ne pourrait pas réserver 10:00 (délai d'une heure) ; le salon, si.
        $this->add(['starts_at' => '2026-12-07T10:00:00Z'])->assertCreated();
        // Mais pas un rendez-vous déjà fini ni hors des horaires.
        $this->add(['starts_at' => '2026-12-07T08:00:00Z'])->assertStatus(409);
        $this->add(['starts_at' => '2026-12-07T18:30:00Z'])->assertStatus(409);
    }

    public function test_input_is_validated_and_service_must_belong_to_the_salon(): void
    {
        Sanctum::actingAs($this->owner);

        $this->add(['client_name' => '', 'client_phone' => 'abc', 'starts_at' => 'demain'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['client_name', 'client_phone', 'starts_at']);

        $other = Service::factory()->for(Salon::factory()->approved())->create();
        $this->add(['service_id' => $other->id])->assertNotFound();
    }

    public function test_client_or_stranger_cannot_add_bookings(): void
    {
        Sanctum::actingAs(User::factory()->create());
        $this->add()->assertForbidden();
    }

    public function test_walk_in_lifecycle_without_client_account(): void
    {
        Notification::fake();
        Sanctum::actingAs($this->owner);
        $ref = $this->add()->json('data.reference');
        $this->assertNull(Booking::where('reference', $ref)->value('user_id'));

        // S11 : annulation par le salon sans compte client à prévenir, ni remboursement à faire.
        $this->postJson("/api/v1/pro/bookings/{$ref}/cancel", ['reason' => 'Cliente a appelé'])
            ->assertOk()->assertJsonPath('data.payment_status', 'on_site');

        $ref2 = $this->add(['starts_at' => '2026-12-07T09:00:00Z'])->json('data.reference');
        $this->travelTo(now()->setTime(9, 30));
        $this->postJson("/api/v1/pro/bookings/{$ref2}/complete")->assertOk()->assertJsonPath('data.status', 'completed');
        Notification::assertNothingSentTo($this->owner);
        // Le client sans compte est prévenu de l'annulation par SMS.
        Notification::assertSentOnDemand(BookingCancelledBySalon::class,
            fn ($n, $channels, $to) => $to->routeNotificationFor(SmsChannel::class) === '+22890123456');

        // S12 : compté dans le chiffre du salon, pas comme paiement en ligne.
        $this->getJson('/api/v1/pro/stats')->assertOk()
            ->assertJsonPath('data.month.revenue', 15000)
            ->assertJsonPath('data.month.bookings', 1);
    }

    public function test_salon_sees_its_own_free_slots_without_client_lead_time(): void
    {
        $this->travelTo(now()->setTime(10, 10));
        Sanctum::actingAs($this->owner);

        $times = array_column($this->getJson("/api/v1/pro/slots?service_id={$this->service->id}&date=2026-12-07")
            ->assertOk()->json('data.slots'), 'time');
        $this->assertSame('10:00', $times[0]); // une cliente en ligne commencerait à 11:30
    }
}
