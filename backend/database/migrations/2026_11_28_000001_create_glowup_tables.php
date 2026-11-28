<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Modèle de données GlowUp (docs/CONCEPTION.md §2).
 * Montants en entiers XOF ; dates en UTC.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('categories', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('slug')->unique();
            $table->string('icon', 64)->nullable();
            $table->unsignedSmallInteger('position')->default(0);
            $table->timestamps();
        });

        Schema::create('salons', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('name');
            $table->string('slug')->unique();
            $table->string('type', 24); // coiffure | institut | barbier | independant
            $table->text('description')->nullable();
            $table->string('phone', 32)->nullable();
            $table->string('city', 80)->index();
            $table->string('district', 80)->nullable();
            $table->string('address')->nullable();
            $table->decimal('latitude', 10, 7)->nullable();
            $table->decimal('longitude', 10, 7)->nullable();
            $table->string('cover')->nullable();
            $table->unsignedTinyInteger('seats')->default(1); // postes en parallèle
            $table->string('status', 16)->default('pending')->index(); // pending | approved | rejected | suspended
            $table->string('rejection_reason')->nullable();
            $table->timestamp('approved_at')->nullable();
            $table->decimal('rating_avg', 3, 2)->default(0);
            $table->unsignedInteger('rating_count')->default(0);
            $table->timestamps();
            $table->index(['latitude', 'longitude']);
        });

        Schema::create('salon_photos', function (Blueprint $table) {
            $table->id();
            $table->foreignId('salon_id')->constrained()->cascadeOnDelete();
            $table->string('path');
            $table->unsignedSmallInteger('position')->default(0);
            $table->timestamps();
        });

        Schema::create('opening_hours', function (Blueprint $table) {
            $table->id();
            $table->foreignId('salon_id')->constrained()->cascadeOnDelete();
            $table->unsignedTinyInteger('weekday'); // 1 = lundi … 7 = dimanche (ISO)
            $table->string('opens_at', 5); // HH:MM, heure locale du salon
            $table->string('closes_at', 5);
            $table->index(['salon_id', 'weekday']);
        });

        Schema::create('closures', function (Blueprint $table) {
            $table->id();
            $table->foreignId('salon_id')->constrained()->cascadeOnDelete();
            $table->date('date');
            $table->string('reason')->nullable();
            $table->unique(['salon_id', 'date']);
        });

        Schema::create('services', function (Blueprint $table) {
            $table->id();
            $table->foreignId('salon_id')->constrained()->cascadeOnDelete();
            $table->foreignId('category_id')->nullable()->constrained()->nullOnDelete();
            $table->string('name');
            $table->text('description')->nullable();
            $table->unsignedInteger('price'); // XOF
            $table->unsignedSmallInteger('duration_min');
            $table->string('image')->nullable();
            $table->boolean('is_active')->default(true);
            $table->timestamps();
        });

        Schema::create('bookings', function (Blueprint $table) {
            $table->id();
            $table->string('reference', 16)->unique();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('salon_id')->constrained()->cascadeOnDelete();
            $table->foreignId('service_id')->constrained()->cascadeOnDelete();
            $table->dateTime('starts_at');
            $table->dateTime('ends_at');
            $table->unsignedInteger('price'); // figé au moment de la réservation
            // pending_payment | confirmed | completed | cancelled | no_show | expired
            $table->string('status', 20)->default('pending_payment');
            $table->string('payment_status', 16)->default('unpaid'); // unpaid | paid | refunded
            $table->timestamp('expires_at')->nullable(); // fin du blocage si impayé
            $table->timestamp('cancelled_at')->nullable();
            $table->string('cancel_reason')->nullable();
            $table->timestamps();
            $table->index(['salon_id', 'starts_at']);
            $table->index(['user_id', 'starts_at']);
        });

        Schema::create('payments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('booking_id')->constrained()->cascadeOnDelete();
            $table->string('provider', 20); // paygate | flutterwave | fake
            $table->string('provider_ref')->nullable()->unique();
            $table->unsignedInteger('amount');
            $table->string('status', 16)->default('pending'); // pending | succeeded | failed
            $table->json('payload')->nullable();
            $table->timestamp('paid_at')->nullable();
            $table->timestamps();
        });

        Schema::create('reviews', function (Blueprint $table) {
            $table->id();
            $table->foreignId('booking_id')->unique()->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('salon_id')->constrained()->cascadeOnDelete();
            $table->unsignedTinyInteger('rating'); // 1..5
            $table->text('comment')->nullable();
            $table->string('status', 16)->default('visible'); // visible | hidden
            $table->timestamp('reported_at')->nullable();
            $table->timestamps();
        });

        Schema::create('disputes', function (Blueprint $table) {
            $table->id();
            $table->foreignId('booking_id')->constrained()->cascadeOnDelete();
            $table->foreignId('opened_by')->constrained('users')->cascadeOnDelete();
            $table->text('reason');
            $table->string('status', 16)->default('open'); // open | resolved | rejected
            $table->text('resolution')->nullable();
            $table->timestamps();
        });

        Schema::create('favorites', function (Blueprint $table) {
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('salon_id')->constrained()->cascadeOnDelete();
            $table->timestamps();
            $table->primary(['user_id', 'salon_id']);
        });

        Schema::create('device_tokens', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('token')->unique();
            $table->string('platform', 16);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        foreach (['device_tokens', 'favorites', 'disputes', 'reviews', 'payments', 'bookings',
            'services', 'closures', 'opening_hours', 'salon_photos', 'salons', 'categories'] as $t) {
            Schema::dropIfExists($t);
        }
    }
};
