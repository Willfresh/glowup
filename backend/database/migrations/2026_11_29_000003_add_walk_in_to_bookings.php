<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Rendez-vous ajoutés par le salon (appel, client de passage) : pas de compte
 * client, nom et téléphone saisis par le salon (CONCEPTION §15, S10 à S12).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('bookings', function (Blueprint $table) {
            $table->foreignId('user_id')->nullable()->change();
            $table->string('source', 10)->default('app')->after('salon_id'); // app | salon
            $table->string('client_name', 80)->nullable()->after('source');
            $table->string('client_phone', 20)->nullable()->after('client_name');
        });
    }

    public function down(): void
    {
        Schema::table('bookings', function (Blueprint $table) {
            $table->dropColumn(['source', 'client_name', 'client_phone']);
        });
    }
};
