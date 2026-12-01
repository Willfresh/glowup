<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Profil haut de gamme (CONCEPTION §20) : préférences, profil beauté, mobile money, adresses. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->json('notification_prefs')->nullable();
            $table->json('beauty_profile')->nullable();
            $table->boolean('share_beauty_profile')->default(false);
            $table->string('payment_provider', 8)->nullable(); // tmoney | flooz
            $table->string('payment_phone', 20)->nullable();
        });

        Schema::create('user_addresses', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('label', 40);
            $table->string('address', 255);
            $table->decimal('lat', 9, 6)->nullable();
            $table->decimal('lng', 9, 6)->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('user_addresses');
        Schema::table('users', fn (Blueprint $table) => $table->dropColumn(['notification_prefs', 'beauty_profile', 'share_beauty_profile', 'payment_provider', 'payment_phone']));
    }
};
