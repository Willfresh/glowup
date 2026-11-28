<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Salon;
use App\Models\Service;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class SalonSearchTest extends TestCase
{
    use RefreshDatabase;

    public function test_only_approved_salons_are_listed(): void
    {
        $ok = Salon::factory()->approved()->create();
        Salon::factory()->create(); // en attente de validation
        Salon::factory()->create()->forceFill(['status' => 'suspended'])->save();

        $this->getJson('/api/v1/salons')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.slug', $ok->slug);
    }

    public function test_filter_by_city_and_text(): void
    {
        Salon::factory()->approved()->create(['city' => 'Lomé', 'name' => 'Maison Akossiwa']);
        Salon::factory()->approved()->create(['city' => 'Kara', 'name' => 'Kara Style']);

        $this->getJson('/api/v1/salons?city=Kara')->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Kara Style');
        $this->getJson('/api/v1/salons?q=akossiwa')->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Maison Akossiwa');
    }

    public function test_filter_by_category_uses_active_services(): void
    {
        $tresses = Category::factory()->create(['slug' => 'tresses']);
        $a = Salon::factory()->approved()->create();
        $b = Salon::factory()->approved()->create();
        Service::factory()->for($a)->create(['category_id' => $tresses->id]);
        Service::factory()->for($b)->create(['category_id' => $tresses->id, 'is_active' => false]);

        $this->getJson('/api/v1/salons?category=tresses')
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.slug', $a->slug);
    }

    public function test_near_sorts_by_distance_and_limits_radius(): void
    {
        // Point de référence : Lomé centre (6.1375, 1.2123)
        $near = Salon::factory()->approved()->create(['latitude' => 6.1380, 'longitude' => 1.2130]);
        $mid = Salon::factory()->approved()->create(['latitude' => 6.1700, 'longitude' => 1.2300]);
        Salon::factory()->approved()->create(['latitude' => 9.5511, 'longitude' => 1.1861]); // Kara ~380 km

        $res = $this->getJson('/api/v1/salons?lat=6.1375&lng=1.2123&radius_km=20')->assertOk();

        $res->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.slug', $near->slug)
            ->assertJsonPath('data.1.slug', $mid->slug);
        $this->assertLessThan(1, $res->json('data.0.distance_km'));
    }

    public function test_show_returns_details_only_for_approved_salons(): void
    {
        $salon = Salon::factory()->approved()->withStandardHours()->create();
        Service::factory()->for($salon)->create(['name' => 'Tresses', 'price' => 7500]);
        Service::factory()->for($salon)->create(['name' => 'Archivée', 'is_active' => false]);

        $this->getJson("/api/v1/salons/{$salon->slug}")
            ->assertOk()
            ->assertJsonPath('data.slug', $salon->slug)
            ->assertJsonCount(1, 'data.services')
            ->assertJsonPath('data.services.0.price', 7500)
            ->assertJsonCount(6, 'data.opening_hours');

        $pending = Salon::factory()->create();
        $this->getJson("/api/v1/salons/{$pending->slug}")->assertNotFound();
    }

    public function test_categories_are_listed_in_order(): void
    {
        Category::factory()->create(['name' => 'B', 'position' => 2]);
        Category::factory()->create(['name' => 'A', 'position' => 1]);

        $this->getJson('/api/v1/categories')->assertOk()->assertJsonPath('data.0.name', 'A');
    }
}
