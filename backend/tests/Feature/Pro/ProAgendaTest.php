<?php

namespace Tests\Feature\Pro;

use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;

/** Agenda et suivi des RDV (risques S1, S6, S9). */
class ProAgendaTest extends ProTestCase
{
    public function test_agenda_lists_own_bookings_in_period_with_client_contact(): void
    {
        $client = User::factory()->create(['name' => 'Kossi Mensah', 'phone' => '+22891234567']);
        $this->booking(['starts_at' => '2026-12-08 10:00:00', 'user_id' => $client->id]);
        $this->booking(['starts_at' => '2026-12-08 09:00:00']);
        $this->booking(['starts_at' => '2026-12-20 09:00:00']);                       // hors période
        $this->booking(['starts_at' => '2026-12-08 12:00:00', 'status' => 'expired', 'payment_status' => 'unpaid']); // jamais payé : masqué
        $foreign = Service::factory()->for(Salon::factory())->create();
        $this->booking(['starts_at' => '2026-12-08 11:00:00'], $foreign);            // autre salon (S1)
        Sanctum::actingAs($this->owner);

        $this->getJson('/api/v1/pro/bookings?from=2026-12-07&to=2026-12-13')->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.starts_at', '2026-12-08T09:00:00Z') // ordre chronologique
            ->assertJsonPath('data.1.client.name', 'Kossi Mensah')
            ->assertJsonPath('data.1.client.phone', '+22891234567');
    }

    public function test_agenda_defaults_to_today_and_next_days(): void
    {
        $this->booking(['starts_at' => '2026-12-07 15:00:00']);
        Sanctum::actingAs($this->owner);

        $this->getJson('/api/v1/pro/bookings')->assertOk()->assertJsonCount(1, 'data');
    }

    public function test_client_phone_is_not_visible_to_clients_of_the_public_api(): void
    {
        // S9 : la fiche publique ne révèle aucun client.
        $this->booking();
        $this->getJson('/api/v1/salons/'.$this->salon->slug)->assertJsonMissingPath('data.bookings');
    }

    public function test_complete_only_after_start(): void
    {
        $b = $this->booking(['starts_at' => '2026-12-07 09:00:00']);
        Sanctum::actingAs($this->owner);

        $this->postJson("/api/v1/pro/bookings/{$b->reference}/complete")->assertStatus(409); // S6

        Carbon::setTestNow(Carbon::parse('2026-12-07 09:30:00', 'UTC'));
        $this->postJson("/api/v1/pro/bookings/{$b->reference}/complete")->assertOk()
            ->assertJsonPath('data.status', 'completed');
        $this->postJson("/api/v1/pro/bookings/{$b->reference}/complete")->assertStatus(409); // déjà fait
    }

    public function test_no_show_only_after_start(): void
    {
        $b = $this->booking(['starts_at' => '2026-12-07 09:00:00']);
        Sanctum::actingAs($this->owner);

        $this->postJson("/api/v1/pro/bookings/{$b->reference}/no-show")->assertStatus(409);
        Carbon::setTestNow(Carbon::parse('2026-12-07 09:20:00', 'UTC'));
        $this->postJson("/api/v1/pro/bookings/{$b->reference}/no-show")->assertOk()
            ->assertJsonPath('data.status', 'no_show');
    }

    public function test_salon_cancel_requires_reason_and_marks_refund(): void
    {
        $b = $this->booking(['starts_at' => '2026-12-07 10:00:00']);
        Sanctum::actingAs($this->owner);

        $this->postJson("/api/v1/pro/bookings/{$b->reference}/cancel")->assertJsonValidationErrors('reason');
        $this->postJson("/api/v1/pro/bookings/{$b->reference}/cancel", ['reason' => 'Coupure de courant'])
            ->assertOk()
            ->assertJsonPath('data.status', 'cancelled')
            ->assertJsonPath('data.payment_status', 'refund_due');

        $this->assertSame('salon', $b->fresh()->cancelled_by);
    }

    public function test_cannot_act_on_bookings_of_another_salon(): void
    {
        $foreign = Service::factory()->for(Salon::factory())->create();
        $b = $this->booking(['starts_at' => '2026-12-07 06:00:00'], $foreign);
        Sanctum::actingAs($this->owner);

        $this->postJson("/api/v1/pro/bookings/{$b->reference}/complete")->assertNotFound();
        $this->postJson("/api/v1/pro/bookings/{$b->reference}/cancel", ['reason' => 'Indisponible'])->assertNotFound();
    }
}
