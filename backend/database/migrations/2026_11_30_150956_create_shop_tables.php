<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Boutique des salons : articles, commandes, paiement d'une commande (CONCEPTION §18). */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('products', function (Blueprint $table) {
            $table->id();
            $table->foreignId('salon_id')->constrained()->cascadeOnDelete();
            $table->string('name', 120);
            $table->text('description')->nullable();
            $table->unsignedInteger('price');
            $table->string('category', 20)->default('autre');
            $table->string('photo')->nullable();
            $table->boolean('in_stock')->default(true);
            $table->boolean('is_active')->default(true);
            $table->string('search_text', 400)->default(''); // nom + description, sans accents ni majuscules
            $table->timestamps();
            $table->index(['salon_id', 'is_active']);
        });

        Schema::create('orders', function (Blueprint $table) {
            $table->id();
            $table->string('reference', 8)->unique();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('salon_id')->constrained()->cascadeOnDelete();
            $table->string('status', 16)->default('pending'); // pending | confirmed | ready | completed | cancelled
            $table->string('fulfillment', 10);                 // pickup | delivery
            $table->decimal('delivery_lat', 9, 6)->nullable();
            $table->decimal('delivery_lng', 9, 6)->nullable();
            $table->string('delivery_address', 255)->nullable();
            $table->string('payment_mode', 10);                // on_site | online
            $table->string('payment_status', 12);              // on_site | unpaid | paid | refund_due | refunded
            $table->unsignedInteger('total');
            $table->string('note', 280)->nullable();
            $table->string('cancelled_by', 10)->nullable();
            $table->string('cancel_reason', 255)->nullable();
            $table->timestamp('cancelled_at')->nullable();
            $table->timestamps();
            $table->index(['salon_id', 'status']);
        });

        Schema::create('order_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('order_id')->constrained()->cascadeOnDelete();
            $table->foreignId('product_id')->nullable()->constrained()->nullOnDelete();
            $table->string('name', 120);
            $table->unsignedInteger('unit_price');
            $table->unsignedTinyInteger('quantity');
            $table->timestamps();
        });

        Schema::table('payments', function (Blueprint $table) {
            $table->foreignId('booking_id')->nullable()->change();
            $table->foreignId('order_id')->nullable()->after('booking_id')->constrained()->cascadeOnDelete();
        });
    }

    public function down(): void
    {
        Schema::table('payments', function (Blueprint $table) {
            $table->dropConstrainedForeignId('order_id');
        });
        Schema::dropIfExists('order_items');
        Schema::dropIfExists('orders');
        Schema::dropIfExists('products');
    }
};
