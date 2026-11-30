<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Signalement et modération des messages (CONCEPTION §17, M1, M2). */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('messages', function (Blueprint $table) {
            $table->timestamp('reported_at')->nullable()->index();
            $table->string('report_reason', 255)->nullable();
            $table->timestamp('hidden_at')->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('messages', function (Blueprint $table) {
            $table->dropColumn(['reported_at', 'report_reason', 'hidden_at']);
        });
    }
};
