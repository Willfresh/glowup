<?php

namespace Database\Factories;

use App\Models\Salon;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

/** @extends Factory<Salon> */
class SalonFactory extends Factory
{
    public function definition(): array
    {
        $name = 'Salon '.fake()->unique()->lastName();

        return [
            'user_id' => User::factory()->salonOwner(),
            'name' => $name,
            'slug' => Str::slug($name).'-'.Str::lower(Str::random(4)),
            'type' => fake()->randomElement(Salon::TYPES),
            'description' => fake()->sentence(12),
            'city' => 'Lomé',
            'district' => 'Bè',
            'address' => fake()->streetAddress(),
            // Lomé centre ± ~5 km
            'latitude' => 6.1375 + fake()->randomFloat(4, -0.04, 0.04),
            'longitude' => 1.2123 + fake()->randomFloat(4, -0.04, 0.04),
            'seats' => 1,
        ];
    }

    public function approved(): static
    {
        return $this->afterMaking(function (Salon $salon) {
            $salon->status = 'approved';
            $salon->approved_at = now();
        });
    }

    /** Ouvert du lundi au samedi, 09:00–18:00 (heure locale). */
    public function withStandardHours(): static
    {
        return $this->afterCreating(function (Salon $salon) {
            foreach (range(1, 6) as $day) {
                $salon->openingHours()->create(['weekday' => $day, 'opens_at' => '09:00', 'closes_at' => '18:00']);
            }
        });
    }
}
