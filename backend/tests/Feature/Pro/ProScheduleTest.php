<?php

namespace Tests\Feature\Pro;

use App\Models\Salon;
use Laravel\Sanctum\Sanctum;

/** Horaires et fermetures (risque S3). */
class ProScheduleTest extends ProTestCase
{
    public function test_owner_replaces_the_whole_week(): void
    {
        Sanctum::actingAs($this->owner);

        $this->putJson('/api/v1/pro/hours', ['hours' => [
            ['weekday' => 2, 'opens_at' => '08:30', 'closes_at' => '19:00'],
            ['weekday' => 6, 'opens_at' => '10:00', 'closes_at' => '16:00'],
        ]])->assertOk()
            ->assertJsonCount(2, 'data.opening_hours')
            ->assertJsonPath('data.opening_hours.0.weekday', 2)
            ->assertJsonPath('data.opening_hours.0.opens_at', '08:30');

        $this->assertSame(2, $this->salon->openingHours()->count());

        // Le lundi est désormais fermé : aucun créneau.
        $service = $this->salon->services()->create(['name' => 'Coupe', 'price' => 2000, 'duration_min' => 30]);
        $this->getJson("/api/v1/salons/{$this->salon->slug}/slots?service_id={$service->id}&date=2026-12-14")
            ->assertJsonCount(0, 'data.slots');
    }

    public function test_new_hours_cannot_strand_upcoming_bookings(): void
    {
        $this->booking(); // mardi 8 déc. 10:00
        $this->booking(['starts_at' => '2026-12-01 10:00:00', 'status' => 'completed']); // passé : ignoré
        $this->booking(['starts_at' => '2026-12-09 10:00:00', 'status' => 'cancelled']); // annulé : ignoré
        Sanctum::actingAs($this->owner);
        $week = fn (array $days, string $open = '09:00') => ['hours' => array_map(
            fn ($d) => ['weekday' => $d, 'opens_at' => $open, 'closes_at' => '18:00'], $days,
        )];

        // Mardi retiré : le rendez-vous de mardi serait hors horaires.
        $this->putJson('/api/v1/pro/hours', $week([1, 3, 4, 5, 6]))
            ->assertStatus(409)
            ->assertJsonPath('message', fn ($m) => str_contains($m, '1 rendez-vous') && str_contains($m, 'mar. 8 déc. à 10:00'));
        // Ouverture repoussée à 11:00 : même problème.
        $this->putJson('/api/v1/pro/hours', $week([1, 2, 3, 4, 5, 6], '11:00'))->assertStatus(409);
        // Horaires qui gardent le rendez-vous : acceptés.
        $this->putJson('/api/v1/pro/hours', $week([2, 3]))->assertOk();
        $this->assertSame(2, $this->salon->openingHours()->count());
    }

    public function test_hours_are_validated(): void
    {
        Sanctum::actingAs($this->owner);

        $this->putJson('/api/v1/pro/hours', ['hours' => [
            ['weekday' => 8, 'opens_at' => '09:00', 'closes_at' => '18:00'],
        ]])->assertJsonValidationErrors('hours.0.weekday');

        $this->putJson('/api/v1/pro/hours', ['hours' => [
            ['weekday' => 1, 'opens_at' => '18:00', 'closes_at' => '09:00'],
        ]])->assertJsonValidationErrors('hours.0.closes_at');

        $this->putJson('/api/v1/pro/hours', ['hours' => [
            ['weekday' => 1, 'opens_at' => '9h', 'closes_at' => '18:00'],
        ]])->assertJsonValidationErrors('hours.0.opens_at');

        $this->putJson('/api/v1/pro/hours', ['hours' => [
            ['weekday' => 1, 'opens_at' => '09:00', 'closes_at' => '12:00'],
            ['weekday' => 1, 'opens_at' => '14:00', 'closes_at' => '18:00'],
        ]])->assertJsonValidationErrors('hours.1.weekday'); // une plage par jour au MVP

        $this->assertSame(6, $this->salon->openingHours()->count()); // rien n'a changé
    }

    public function test_closure_blocks_slots_and_can_be_removed(): void
    {
        Sanctum::actingAs($this->owner);
        $service = $this->salon->services()->create(['name' => 'Coupe', 'price' => 2000, 'duration_min' => 30]);
        $slots = "/api/v1/salons/{$this->salon->slug}/slots?service_id={$service->id}&date=2026-12-10";

        $id = $this->postJson('/api/v1/pro/closures', ['date' => '2026-12-10', 'reason' => 'Formation'])
            ->assertCreated()->json('data.id');
        $this->getJson($slots)->assertJsonCount(0, 'data.slots');

        $this->postJson('/api/v1/pro/closures', ['date' => '2026-12-10'])->assertJsonValidationErrors('date'); // doublon
        $this->postJson('/api/v1/pro/closures', ['date' => '2026-12-01'])->assertJsonValidationErrors('date'); // passé

        $this->deleteJson("/api/v1/pro/closures/$id")->assertNoContent();
        $this->getJson($slots)->assertJsonPath('data.slots.0.time', '09:00');
    }

    public function test_closure_refused_when_confirmed_bookings_exist_that_day(): void
    {
        $this->booking(['starts_at' => '2026-12-10 10:00:00']);
        $this->booking(['starts_at' => '2026-12-11 10:00:00', 'status' => 'cancelled', 'payment_status' => 'refund_due']);
        Sanctum::actingAs($this->owner);

        $this->postJson('/api/v1/pro/closures', ['date' => '2026-12-10'])
            ->assertStatus(409)
            ->assertJsonPath('message', fn ($m) => str_contains($m, '1 rendez-vous'));

        // Un RDV annulé ne bloque pas.
        $this->postJson('/api/v1/pro/closures', ['date' => '2026-12-11'])->assertCreated();
    }

    public function test_cannot_delete_closure_of_another_salon(): void
    {
        $closure = Salon::factory()->create()->closures()->create(['date' => '2026-12-20']);
        Sanctum::actingAs($this->owner);

        $this->deleteJson("/api/v1/pro/closures/{$closure->id}")->assertNotFound();
    }
}
