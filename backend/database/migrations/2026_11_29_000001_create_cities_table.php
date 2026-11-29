<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;

/**
 * Référentiel des villes (CONCEPTION §13). Livré avec les principales villes du
 * Togo, coordonnées du centre (approximatives, au km près) : la liste s'enrichit
 * en base, sans toucher au code.
 */
return new class extends Migration
{
    private const CITIES = [
        // [nom, région, latitude, longitude]
        ['Lomé', 'Maritime', 6.1319, 1.2228],
        ['Tsévié', 'Maritime', 6.4261, 1.2133],
        ['Aného', 'Maritime', 6.2280, 1.5919],
        ['Vogan', 'Maritime', 6.3333, 1.5333],
        ['Tabligbo', 'Maritime', 6.5833, 1.5000],
        ['Agbodrafo', 'Maritime', 6.2167, 1.4833],
        ['Afagnan', 'Maritime', 6.4833, 1.6333],
        ['Hahotoé', 'Maritime', 6.3667, 1.3833],
        ['Atakpamé', 'Plateaux', 7.5333, 1.1333],
        ['Kpalimé', 'Plateaux', 6.9000, 0.6333],
        ['Notsé', 'Plateaux', 6.9500, 1.1667],
        ['Badou', 'Plateaux', 7.5833, 0.6000],
        ['Anié', 'Plateaux', 7.7500, 1.2000],
        ['Amlamé', 'Plateaux', 7.4667, 0.9000],
        ['Agou Gadzépé', 'Plateaux', 6.8500, 0.7500],
        ['Danyi Apéyémé', 'Plateaux', 7.1500, 0.6833],
        ['Tohoun', 'Plateaux', 7.0333, 1.6833],
        ['Adéta', 'Plateaux', 7.1333, 0.7333],
        ['Sokodé', 'Centrale', 8.9833, 1.1333],
        ['Tchamba', 'Centrale', 9.0333, 1.4167],
        ['Sotouboua', 'Centrale', 8.5667, 0.9833],
        ['Blitta', 'Centrale', 8.3167, 0.9833],
        ['Kara', 'Kara', 9.5511, 1.1861],
        ['Bassar', 'Kara', 9.2500, 0.7833],
        ['Bafilo', 'Kara', 9.3500, 1.2667],
        ['Niamtougou', 'Kara', 9.7681, 1.1053],
        ['Kandé', 'Kara', 9.9572, 1.0447],
        ['Pagouda', 'Kara', 9.7500, 1.3167],
        ['Guérin-Kouka', 'Kara', 9.6833, 0.6167],
        ['Dapaong', 'Savanes', 10.8622, 0.2076],
        ['Mango', 'Savanes', 10.3592, 0.4708],
        ['Cinkassé', 'Savanes', 11.1000, 0.0167],
        ['Mandouri', 'Savanes', 10.8500, 0.8167],
    ];

    public function up(): void
    {
        Schema::create('cities', function (Blueprint $table) {
            $table->id();
            $table->string('name', 80)->unique();
            $table->string('slug', 80)->unique();
            $table->string('region', 40);
            $table->decimal('latitude', 10, 7);
            $table->decimal('longitude', 10, 7);
        });

        DB::table('cities')->insert(array_map(fn ($c) => [
            'name' => $c[0], 'slug' => Str::slug($c[0]), 'region' => $c[1], 'latitude' => $c[2], 'longitude' => $c[3],
        ], self::CITIES));
    }

    public function down(): void
    {
        Schema::dropIfExists('cities');
    }
};
