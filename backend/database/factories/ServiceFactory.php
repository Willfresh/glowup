<?php

namespace Database\Factories;

use App\Models\Salon;
use App\Models\Service;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Service> */
class ServiceFactory extends Factory
{
    public function definition(): array
    {
        return [
            'salon_id' => Salon::factory(),
            'name' => fake()->randomElement(['Tresses', 'Coupe homme', 'Manucure', 'Soin visage', 'Brushing']),
            'description' => fake()->sentence(),
            'price' => fake()->numberBetween(2, 30) * 500,
            'duration_min' => 60,
            'is_active' => true,
        ];
    }
}
