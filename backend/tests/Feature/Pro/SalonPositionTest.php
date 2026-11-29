<?php

namespace Tests\Feature\Pro;

use App\Models\Salon;
use App\Models\User;
use Laravel\Sanctum\Sanctum;

/** Position exacte du salon (CONCEPTION §13, risques L8 à L10). */
class SalonPositionTest extends ProTestCase
{
    public function test_new_salon_without_position_is_placed_at_city_centre_not_exact(): void
    {
        Sanctum::actingAs(User::factory()->salonOwner()->create());

        $this->postJson('/api/v1/pro/salon', ['name' => 'Chez Ama', 'type' => 'coiffure', 'city' => 'Kpalimé'])
            ->assertCreated()
            ->assertJsonPath('data.location_exact', false)
            ->assertJsonPath('data.latitude', 6.9)
            ->assertJsonPath('data.longitude', 0.6333);
    }

    public function test_owner_saves_exact_position(): void
    {
        Sanctum::actingAs($this->owner);

        $this->patchJson('/api/v1/pro/salon', ['latitude' => 6.1712345, 'longitude' => 1.2134567])
            ->assertOk()
            ->assertJsonPath('data.location_exact', true)
            ->assertJsonPath('data.latitude', 6.1712345);

        // Visible du public, pour le tri et « Voir sur la carte ».
        $this->getJson('/api/v1/salons/'.$this->salon->slug)
            ->assertJsonPath('data.location_exact', true);
    }

    public function test_position_needs_both_coordinates(): void
    {
        Sanctum::actingAs($this->owner);

        $this->patchJson('/api/v1/pro/salon', ['latitude' => 6.17])
            ->assertUnprocessable()->assertJsonValidationErrors(['longitude']);
    }

    public function test_position_outside_togo_is_refused(): void
    {
        Sanctum::actingAs($this->owner);

        // Paris.
        $this->patchJson('/api/v1/pro/salon', ['latitude' => 48.85, 'longitude' => 2.35])
            ->assertUnprocessable()->assertJsonValidationErrors(['latitude']);
    }

    public function test_position_far_from_the_chosen_city_is_refused(): void
    {
        Sanctum::actingAs($this->owner); // salon à Lomé

        // Kara, à ~380 km : la pro n'était sans doute pas dans son salon.
        $this->patchJson('/api/v1/pro/salon', ['latitude' => 9.5511, 'longitude' => 1.1861])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['latitude']);

        // Même position avec la bonne ville : accepté.
        $this->patchJson('/api/v1/pro/salon', ['city' => 'Kara', 'latitude' => 9.5511, 'longitude' => 1.1861])
            ->assertOk()->assertJsonPath('data.location_exact', true);
    }

    public function test_removing_position_goes_back_to_city_centre(): void
    {
        $this->salon->update(['latitude' => 6.1712, 'longitude' => 1.2134]);
        Sanctum::actingAs($this->owner);

        $this->patchJson('/api/v1/pro/salon', ['latitude' => null, 'longitude' => null])
            ->assertOk()
            ->assertJsonPath('data.location_exact', false)
            ->assertJsonPath('data.latitude', 6.1319);
    }

    public function test_changing_city_without_position_drops_the_old_exact_position(): void
    {
        $this->salon->update(['latitude' => 6.1712, 'longitude' => 1.2134]);
        Sanctum::actingAs($this->owner);

        $this->patchJson('/api/v1/pro/salon', ['city' => 'Kara'])
            ->assertOk()
            ->assertJsonPath('data.location_exact', false)
            ->assertJsonPath('data.latitude', 9.5511);
    }

    public function test_editing_other_fields_keeps_exact_position(): void
    {
        $this->salon->update(['latitude' => 6.1712, 'longitude' => 1.2134]);
        Sanctum::actingAs($this->owner);

        $this->patchJson('/api/v1/pro/salon', ['description' => 'Nouveau texte'])
            ->assertOk()
            ->assertJsonPath('data.location_exact', true)
            ->assertJsonPath('data.latitude', 6.1712);
        $this->assertTrue(Salon::find($this->salon->id)->location_exact);
    }
}
