<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('reviews', function (Blueprint $table) {
            $table->text('salon_reply')->nullable()->after('comment');
            $table->timestamp('replied_at')->nullable()->after('salon_reply');
            $table->string('report_reason')->nullable()->after('reported_at');
            $table->foreignId('reported_by')->nullable()->after('report_reason')->constrained('users')->nullOnDelete();
            $table->string('moderation_reason')->nullable()->after('reported_by');
            $table->index(['salon_id', 'status']);
        });
    }

    public function down(): void
    {
        Schema::table('reviews', function (Blueprint $table) {
            $table->dropConstrainedForeignId('reported_by');
            $table->dropIndex(['salon_id', 'status']);
            $table->dropColumn(['salon_reply', 'replied_at', 'report_reason', 'moderation_reason']);
        });
    }
};
