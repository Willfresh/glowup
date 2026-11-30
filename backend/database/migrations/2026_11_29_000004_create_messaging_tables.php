<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Messagerie cliente ↔ salon et note de réservation (CONCEPTION §16). */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('conversations', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete(); // la cliente
            $table->foreignId('salon_id')->constrained()->cascadeOnDelete();
            $table->timestamp('last_message_at')->nullable();
            // Lu jusqu'à… (identifiant du dernier message lu) de chaque côté.
            $table->unsignedBigInteger('client_read_id')->default(0);
            $table->unsignedBigInteger('salon_read_id')->default(0);
            $table->timestamps();
            $table->unique(['user_id', 'salon_id']);
            $table->index(['salon_id', 'last_message_at']);
        });

        Schema::create('messages', function (Blueprint $table) {
            $table->id();
            $table->foreignId('conversation_id')->constrained()->cascadeOnDelete();
            $table->foreignId('sender_id')->constrained('users')->cascadeOnDelete();
            $table->string('side', 6); // client | salon
            $table->text('body');
            $table->foreignId('booking_id')->nullable()->constrained()->nullOnDelete();
            $table->timestamp('created_at')->nullable();
            $table->index(['conversation_id', 'id']);
        });

        Schema::table('bookings', function (Blueprint $table) {
            $table->string('note', 280)->nullable()->after('client_phone');
        });
    }

    public function down(): void
    {
        Schema::table('bookings', fn (Blueprint $table) => $table->dropColumn('note'));
        Schema::dropIfExists('messages');
        Schema::dropIfExists('conversations');
    }
};
