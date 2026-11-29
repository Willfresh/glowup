<?php

namespace Tests\Feature;

use App\Models\City;
use App\Models\Salon;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/** Module « Villes et proximité » — risques L1 à L7 (docs/CONCEPTION.md §13). */
class CitiesTest extends TestCase
{
    use RefreshDatabase;

    public function test_reference_list_ships_with_many_togolese_cities(): void
    {
        $this->assertGreaterThanOrEqual(30, City::count());
        foreach (['Lomé', 'Kara', 'Sokodé', 'Kpalimé', 'Atakpamé', 'Dapaong', 'Tsévié', 'Aného'] as $name) {
            $this->assertDatabaseHas('cities', ['name' => $name]);
        }
        $this->assertDatabaseHas('cities', ['slug' => 'lome', 'region' => 'Maritime']);
    }

    public function test_public_list_only_shows_cities_with_visible_salons_sorted_by_count(): void
    {
        Salon::factory()->approved()->count(2)->create(['city' => 'Lomé']);
        Salon::factory()->approved()->create(['city' => 'Kpalimé', 'latitude' => 6.90, 'longitude' => 0.63]);
        Salon::factory()->create(['city' => 'Sokodé']); // en attente : ne compte pas

        $this->getJson('/api/v1/cities')
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.name', 'Lomé')
            ->assertJsonPath('data.0.slug', 'lome')
            ->assertJsonPath('data.0.salons_count', 2)
            ->assertJsonPath('data.1.name', 'Kpalimé')
            ->assertJsonStructure(['data' => [['name', 'slug', 'region', 'latitude', 'longitude', 'salons_count']]]);
    }

    public function test_all_flag_returns_the_whole_reference_list(): void
    {
        $this->getJson('/api/v1/cities?all=1')
            ->assertOk()
            ->assertJsonCount(City::count(), 'data');
    }

    public function test_city_filter_accepts_slug_or_name(): void
    {
        Salon::factory()->approved()->create(['city' => 'Kpalimé', 'name' => 'Kpalimé Beauté']);
        Salon::factory()->approved()->create(['city' => 'Lomé']);

        $this->getJson('/api/v1/salons?city=kpalime')->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Kpalimé Beauté');
        $this->getJson('/api/v1/salons?city=Kpalimé')->assertJsonCount(1, 'data');
    }

    public function test_near_reports_radius_and_nearest_city(): void
    {
        Salon::factory()->approved()->create(['latitude' => 6.1380, 'longitude' => 1.2130]);

        $this->getJson('/api/v1/salons?lat=6.14&lng=1.21')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('meta.radius_km', 10)
            ->assertJsonPath('meta.expanded', false)
            ->assertJsonPath('meta.city.name', 'Lomé');
    }

    /** L3 : aucun salon à 10 km → le rayon s'élargit jusqu'aux plus proches. */
    public function test_near_widens_radius_when_nothing_close(): void
    {
        $lome = Salon::factory()->approved()->create(['latitude' => 6.1380, 'longitude' => 1.2130]);

        // Kpalimé, ~105 km de Lomé, sans salon.
        $res = $this->getJson('/api/v1/salons?lat=6.90&lng=0.63')->assertOk();

        $res->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.slug', $lome->slug)
            ->assertJsonPath('meta.expanded', true)
            ->assertJsonPath('meta.radius_km', 200)
            ->assertJsonPath('meta.city.name', 'Kpalimé');
        $this->assertGreaterThan(90, $res->json('data.0.distance_km'));
    }

    /** L5 : hors du Togo → liste vide, sans erreur. */
    public function test_near_far_away_returns_empty_list(): void
    {
        Salon::factory()->approved()->create();

        $this->getJson('/api/v1/salons?lat=48.85&lng=2.35') // Paris
            ->assertOk()
            ->assertJsonCount(0, 'data')
            ->assertJsonPath('meta.radius_km', 400)
            ->assertJsonPath('meta.expanded', true);
    }

    /** L1 : la position reçue n'est enregistrée nulle part. */
    public function test_position_is_never_stored(): void
    {
        $user = User::factory()->create();
        $before = $user->fresh()->toArray();

        $this->actingAs($user)->getJson('/api/v1/salons?lat=6.1375&lng=1.2123')->assertOk();

        $this->assertSame($before, $user->fresh()->toArray());
        $this->assertDatabaseMissing('cities', ['latitude' => 6.1375]);
    }

    /** L4 : la ville d'un salon doit exister dans le référentiel. */
    public function test_pro_salon_city_must_exist_in_reference_list(): void
    {
        $owner = User::factory()->salonOwner()->create();
        $this->actingAs($owner);

        $this->postJson('/api/v1/pro/salon', ['name' => 'Atlantide', 'type' => 'coiffure', 'city' => 'Atlantis'])
            ->assertStatus(422)
            ->assertJsonValidationErrors(['city']);

        $this->postJson('/api/v1/pro/salon', ['name' => 'Sokodé Style', 'type' => 'coiffure', 'city' => 'Sokodé'])
            ->assertCreated();
    }

    /** L7 : un slug de ville inconnu ne correspond à rien. */
    public function test_unknown_city_slug_returns_no_salon(): void
    {
        Salon::factory()->approved()->create();

        $this->getJson('/api/v1/salons?city=atlantis')->assertOk()->assertJsonCount(0, 'data');
    }
}
