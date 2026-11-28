<?php

namespace Tests\Feature\Pro;

use App\Models\Category;
use App\Models\Salon;
use App\Models\Service;
use Laravel\Sanctum\Sanctum;

/** Prestations (risques S1, S4, S5). */
class ProServicesTest extends ProTestCase
{
    public function test_owner_creates_lists_and_updates_services(): void
    {
        $cat = Category::factory()->create();
        Sanctum::actingAs($this->owner);

        $id = $this->postJson('/api/v1/pro/services', [
            'name' => 'Tresses collées',
            'category_id' => $cat->id,
            'price' => 7500,
            'duration_min' => 90,
        ])->assertCreated()
            ->assertJsonPath('data.price', 7500)
            ->assertJsonPath('data.is_active', true)
            ->json('data.id');

        $this->getJson('/api/v1/pro/services')->assertOk()->assertJsonCount(1, 'data');

        $this->patchJson("/api/v1/pro/services/$id", ['price' => 8000, 'is_active' => false])
            ->assertOk()
            ->assertJsonPath('data.price', 8000)
            ->assertJsonPath('data.is_active', false);

        // Une prestation masquée n'apparaît plus sur la fiche publique.
        $this->getJson('/api/v1/salons/'.$this->salon->slug)->assertJsonCount(0, 'data.services');
    }

    public function test_service_validation(): void
    {
        Sanctum::actingAs($this->owner);

        $this->postJson('/api/v1/pro/services', ['name' => '', 'price' => -5, 'duration_min' => 7, 'category_id' => 999])
            ->assertJsonValidationErrors(['name', 'price', 'duration_min', 'category_id']);
        // La durée suit le pas des créneaux (multiples de 15 min, 8 h max).
        $this->postJson('/api/v1/pro/services', ['name' => 'x', 'price' => 1000, 'duration_min' => 600])
            ->assertJsonValidationErrors(['duration_min']);
    }

    public function test_cannot_touch_services_of_another_salon(): void
    {
        $foreign = Service::factory()->for(Salon::factory())->create();
        Sanctum::actingAs($this->owner);

        $this->patchJson("/api/v1/pro/services/{$foreign->id}", ['price' => 1])->assertNotFound();
        $this->deleteJson("/api/v1/pro/services/{$foreign->id}")->assertNotFound();
        $this->assertNotSame(1, $foreign->fresh()->price);
    }

    public function test_price_change_does_not_affect_existing_bookings(): void
    {
        $b = $this->booking();
        Sanctum::actingAs($this->owner);

        $this->patchJson("/api/v1/pro/services/{$b->service_id}", ['price' => 99000])->assertOk();
        $this->assertSame(5000, $b->fresh()->price);
    }

    public function test_service_with_bookings_cannot_be_deleted_only_hidden(): void
    {
        $b = $this->booking();
        $unused = Service::factory()->for($this->salon)->create();
        Sanctum::actingAs($this->owner);

        $this->deleteJson("/api/v1/pro/services/{$b->service_id}")->assertStatus(409);
        $this->assertDatabaseHas('services', ['id' => $b->service_id]);

        $this->deleteJson("/api/v1/pro/services/{$unused->id}")->assertNoContent();
        $this->assertDatabaseMissing('services', ['id' => $unused->id]);
    }
}
