<?php

namespace Tests\Feature\Pro;

use App\Models\Service;
use Laravel\Sanctum\Sanctum;

/** Revenus : seuls les RDV payés et honorés (ou à venir confirmés) comptent. */
class ProStatsTest extends ProTestCase
{
    public function test_stats_for_today_week_and_month(): void
    {
        $tresses = Service::factory()->for($this->salon)->create(['name' => 'Tresses', 'price' => 10000]);
        $coupe = Service::factory()->for($this->salon)->create(['name' => 'Coupe', 'price' => 3000]);

        // Aujourd'hui (lundi 7/12) : 2 RDV confirmés.
        $this->booking(['starts_at' => '2026-12-07 10:00:00'], $tresses);
        $this->booking(['starts_at' => '2026-12-07 14:00:00'], $coupe);
        // Plus tôt ce mois-ci, honoré.
        $this->booking(['starts_at' => '2026-12-02 10:00:00', 'status' => 'completed'], $tresses);
        // Ne comptent pas : annulé remboursé, absent, impayé expiré, mois précédent.
        $this->booking(['starts_at' => '2026-12-08 10:00:00', 'status' => 'cancelled', 'payment_status' => 'refund_due'], $tresses);
        $this->booking(['starts_at' => '2026-12-03 10:00:00', 'status' => 'no_show'], $coupe);
        $this->booking(['starts_at' => '2026-12-09 10:00:00', 'status' => 'expired', 'payment_status' => 'unpaid'], $coupe);
        $this->booking(['starts_at' => '2026-11-20 10:00:00', 'status' => 'completed'], $tresses);
        Sanctum::actingAs($this->owner);

        $this->getJson('/api/v1/pro/stats')->assertOk()
            ->assertJsonPath('data.today.bookings', 2)
            ->assertJsonPath('data.week.revenue', 13000)   // semaine du lundi 7
            ->assertJsonPath('data.month.revenue', 23000)
            ->assertJsonPath('data.month.bookings', 3)
            ->assertJsonPath('data.month.no_show', 1)
            ->assertJsonPath('data.top_services.0.name', 'Tresses')
            ->assertJsonPath('data.top_services.0.count', 2);
    }

    public function test_stats_require_a_salon(): void
    {
        $this->salon->delete();
        Sanctum::actingAs($this->owner);

        $this->getJson('/api/v1/pro/stats')->assertNotFound();
    }
}
