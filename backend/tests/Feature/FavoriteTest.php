<?php

namespace Tests\Feature;

use App\Models\Salon;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class FavoriteTest extends TestCase
{
    use RefreshDatabase;

    public function test_add_list_and_remove_favorites(): void
    {
        $salon = Salon::factory()->approved()->create();
        Sanctum::actingAs(User::factory()->create());

        $this->putJson("/api/v1/salons/{$salon->slug}/favorite")->assertNoContent();
        $this->putJson("/api/v1/salons/{$salon->slug}/favorite")->assertNoContent(); // idempotent

        $this->getJson('/api/v1/me/favorites')->assertOk()->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.slug', $salon->slug);
        $this->getJson("/api/v1/salons/{$salon->slug}")->assertJsonPath('data.is_favorite', true);

        $this->deleteJson("/api/v1/salons/{$salon->slug}/favorite")->assertNoContent();
        $this->getJson('/api/v1/me/favorites')->assertJsonCount(0, 'data');
        $this->getJson("/api/v1/salons/{$salon->slug}")->assertJsonPath('data.is_favorite', false);
    }

    public function test_guest_cannot_favorite_and_hidden_salons_are_refused(): void
    {
        $salon = Salon::factory()->approved()->create();
        $this->putJson("/api/v1/salons/{$salon->slug}/favorite")->assertUnauthorized();

        Sanctum::actingAs(User::factory()->create());
        $pending = Salon::factory()->create();
        $this->putJson("/api/v1/salons/{$pending->slug}/favorite")->assertNotFound();
    }
}
