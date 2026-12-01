<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Messagerie haut de gamme (CONCEPTION §20) : photos, cartes, créneau proposé, archive, sourdine, absence. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('messages', function (Blueprint $table) {
            $table->text('body')->nullable()->change();
            $table->string('kind', 8)->default('text')->after('side'); // text | photo | service | product | slot | auto
            $table->string('photo')->nullable()->after('body');
            $table->foreignId('service_id')->nullable()->after('booking_id')->constrained()->nullOnDelete();
            $table->foreignId('product_id')->nullable()->after('service_id')->constrained()->nullOnDelete();
            $table->timestamp('slot_at')->nullable()->after('product_id');
        });

        Schema::table('conversations', function (Blueprint $table) {
            $table->timestamp('client_archived_at')->nullable();
            $table->timestamp('salon_archived_at')->nullable();
            $table->boolean('client_muted')->default(false);
            $table->boolean('salon_muted')->default(false);
            $table->timestamp('auto_replied_at')->nullable();
        });

        Schema::table('salons', function (Blueprint $table) {
            $table->json('quick_replies')->nullable();
            $table->string('away_message', 280)->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('salons', fn (Blueprint $table) => $table->dropColumn(['quick_replies', 'away_message']));
        Schema::table('conversations', fn (Blueprint $table) => $table->dropColumn(['client_archived_at', 'salon_archived_at', 'client_muted', 'salon_muted', 'auto_replied_at']));
        Schema::table('messages', function (Blueprint $table) {
            $table->dropConstrainedForeignId('service_id');
            $table->dropConstrainedForeignId('product_id');
            $table->dropColumn(['kind', 'photo', 'slot_at']);
        });
    }
};
