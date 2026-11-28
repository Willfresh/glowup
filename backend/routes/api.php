<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\BookingController;
use App\Http\Controllers\Api\CategoryController;
use App\Http\Controllers\Api\FavoriteController;
use App\Http\Controllers\Api\PaymentWebhookController;
use App\Http\Controllers\Api\SalonController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    // Authentification (limitée en débit : force brute).
    Route::middleware('throttle:10,1')->group(function () {
        Route::post('auth/register', [AuthController::class, 'register']);
        Route::post('auth/login', [AuthController::class, 'login']);
    });

    // Public
    Route::get('categories', [CategoryController::class, 'index']);
    Route::get('salons', [SalonController::class, 'index']);
    Route::get('salons/{salon:slug}', [SalonController::class, 'show']);
    Route::get('salons/{salon:slug}/slots', [SalonController::class, 'slots'])->middleware('throttle:60,1');

    // Notifications des prestataires de paiement (authentifiées par signature / contre-appel).
    Route::post('webhooks/payments/{provider}', PaymentWebhookController::class)->middleware('throttle:120,1');

    // Connecté
    Route::middleware('auth:sanctum')->group(function () {
        Route::post('auth/logout', [AuthController::class, 'logout']);
        Route::get('me', [AuthController::class, 'me']);
        Route::patch('me', [AuthController::class, 'updateMe']);

        Route::get('me/favorites', [FavoriteController::class, 'index']);
        Route::put('salons/{salon:slug}/favorite', [FavoriteController::class, 'store']);
        Route::delete('salons/{salon:slug}/favorite', [FavoriteController::class, 'destroy']);

        Route::get('bookings', [BookingController::class, 'index']);
        Route::post('bookings', [BookingController::class, 'store'])->middleware('throttle:20,1');
        Route::get('bookings/{reference}', [BookingController::class, 'show']);
        Route::post('bookings/{reference}/cancel', [BookingController::class, 'cancel']);
        Route::post('bookings/{reference}/pay', [BookingController::class, 'pay'])->middleware('throttle:10,1');

        // Démo uniquement : simuler la réponse du prestataire (passerelle « fake »).
        if (config('glowup.payment_driver') === 'fake' && ! app()->isProduction()) {
            Route::post('dev/payments/{payment}/simulate', [BookingController::class, 'simulate']);
        }
    });
});
