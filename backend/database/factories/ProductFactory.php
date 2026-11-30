<?php

namespace Database\Factories;

use App\Models\Product;
use App\Models\Salon;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Product> */
class ProductFactory extends Factory
{
    public function definition(): array
    {
        return [
            'salon_id' => Salon::factory(),
            'name' => fake()->randomElement(['Mèches X-Pression', 'Beurre de karité', 'Huile de ricin', 'Bonnet en satin', 'Crème coiffante']),
            'description' => fake()->sentence(),
            'price' => fake()->numberBetween(2, 30) * 500,
            'category' => fake()->randomElement(Product::CATEGORIES),
            'in_stock' => true,
            'is_active' => true,
        ];
    }

    public function soldOut(): static
    {
        return $this->state(['in_stock' => false]);
    }

    public function hidden(): static
    {
        return $this->state(['is_active' => false]);
    }
}
