<?php

namespace Database\Factories;

use App\Models\User;
use App\Models\UserAddress;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<UserAddress> */
class UserAddressFactory extends Factory
{
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'label' => 'Maison',
            'address' => 'Bè Kpota, '.fake()->streetAddress(),
        ];
    }
}
