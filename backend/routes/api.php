<?php

use App\Http\Controllers\Api\Admin\AdminController;
use App\Http\Controllers\Api\Admin\MessageModerationController;
use App\Http\Controllers\Api\Admin\ReviewModerationController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\BookingController;
use App\Http\Controllers\Api\CategoryController;
use App\Http\Controllers\Api\CityController;
use App\Http\Controllers\Api\ConversationController;
use App\Http\Controllers\Api\FavoriteController;
use App\Http\Controllers\Api\NotificationController;
use App\Http\Controllers\Api\OrderController;
use App\Http\Controllers\Api\PaymentWebhookController;
use App\Http\Controllers\Api\Pro;
use App\Http\Controllers\Api\ProductController;
use App\Http\Controllers\Api\ProfileController;
use App\Http\Controllers\Api\ReviewController;
use App\Http\Controllers\Api\SalonController;
use App\Http\Middleware\EnsureAdmin;
use App\Http\Middleware\EnsureProAccount;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    // Authentification (limitée en débit : force brute).
    Route::middleware('throttle:10,1')->group(function () {
        Route::post('auth/register', [AuthController::class, 'register']);
        Route::post('auth/login', [AuthController::class, 'login']);
    });

    // Public
    Route::get('categories', [CategoryController::class, 'index']);
    Route::get('cities', [CityController::class, 'index']);
    Route::get('app-config', [ProfileController::class, 'appConfig']);
    Route::get('salons', [SalonController::class, 'index']);
    Route::get('salons/{salon:slug}', [SalonController::class, 'show']);
    Route::get('salons/{salon:slug}/slots', [SalonController::class, 'slots'])->middleware('throttle:60,1');
    Route::get('salons/{salon:slug}/next-slots', [SalonController::class, 'nextSlots'])->middleware('throttle:60,1');
    Route::get('salons/{salon:slug}/reviews', [ReviewController::class, 'index']);

    // Boutique des salons (CONCEPTION §18).
    Route::get('salons/{salon:slug}/products', [ProductController::class, 'forSalon']);
    Route::get('products', [ProductController::class, 'index'])->middleware('throttle:60,1');
    Route::get('products/{product}', [ProductController::class, 'show'])->whereNumber('product');

    // Notifications des prestataires de paiement (authentifiées par signature / contre-appel).
    Route::post('webhooks/payments/{provider}', PaymentWebhookController::class)->middleware('throttle:120,1');

    // Connecté
    Route::middleware('auth:sanctum')->group(function () {
        Route::post('auth/logout', [AuthController::class, 'logout']);
        Route::get('me', [AuthController::class, 'me']);
        Route::patch('me', [AuthController::class, 'updateMe']);
        Route::post('me/photo', [ProfileController::class, 'photo'])->middleware('throttle:20,1');
        Route::delete('me/photo', [ProfileController::class, 'removePhoto']);
        Route::post('me/password', [ProfileController::class, 'password'])->middleware('throttle:5,1,password');
        Route::get('me/addresses', [ProfileController::class, 'addresses']);
        Route::post('me/addresses', [ProfileController::class, 'storeAddress']);
        Route::patch('me/addresses/{address}', [ProfileController::class, 'updateAddress'])->whereNumber('address');
        Route::delete('me/addresses/{address}', [ProfileController::class, 'destroyAddress'])->whereNumber('address');
        Route::delete('me', [AuthController::class, 'destroyMe'])->middleware('throttle:5,1,delete-me');

        Route::post('bookings/{reference}/review', [ReviewController::class, 'store'])->middleware('throttle:10,1');
        Route::post('reviews/{review}/report', [ReviewController::class, 'report'])->middleware('throttle:10,1');

        Route::get('me/notifications', [NotificationController::class, 'index']);
        Route::post('me/notifications/read', [NotificationController::class, 'read']);
        Route::post('me/devices', [NotificationController::class, 'registerDevice'])->middleware('throttle:20,1');
        Route::post('me/devices/remove', [NotificationController::class, 'removeDevice']);

        Route::get('me/favorites', [FavoriteController::class, 'index']);
        Route::put('salons/{salon:slug}/favorite', [FavoriteController::class, 'store']);
        Route::delete('salons/{salon:slug}/favorite', [FavoriteController::class, 'destroy']);

        // Messagerie, côté cliente (CONCEPTION §16).
        Route::get('conversations', [ConversationController::class, 'index']);
        Route::get('conversations/unread-count', [ConversationController::class, 'unreadCount']);
        Route::post('salons/{salon:slug}/conversation', [ConversationController::class, 'open'])->middleware('throttle:20,1,conv-open');
        Route::get('conversations/{conversation}/messages', [ConversationController::class, 'messages'])->whereNumber('conversation');
        Route::post('conversations/{conversation}/messages', [ConversationController::class, 'send'])->whereNumber('conversation')->middleware('throttle:30,1,messages');
        Route::post('conversations/{conversation}/read', [ConversationController::class, 'read'])->whereNumber('conversation');
        Route::post('conversations/{conversation}/archive', [ConversationController::class, 'archive'])->whereNumber('conversation');
        Route::post('conversations/{conversation}/mute', [ConversationController::class, 'mute'])->whereNumber('conversation');
        Route::post('conversations/{conversation}/messages/{message}/report', [ConversationController::class, 'report'])
            ->whereNumber(['conversation', 'message'])->middleware('throttle:10,1,reports');

        Route::get('bookings', [BookingController::class, 'index']);
        Route::post('bookings', [BookingController::class, 'store'])->middleware('throttle:20,1');
        Route::get('bookings/{reference}', [BookingController::class, 'show']);
        Route::post('bookings/{reference}/cancel', [BookingController::class, 'cancel']);
        Route::post('bookings/{reference}/pay', [BookingController::class, 'pay'])->middleware('throttle:10,1');

        Route::get('orders', [OrderController::class, 'index']);
        Route::post('orders', [OrderController::class, 'store'])->middleware('throttle:10,1,orders');
        Route::get('orders/{reference}', [OrderController::class, 'show']);
        Route::post('orders/{reference}/cancel', [OrderController::class, 'cancel']);
        Route::post('orders/{reference}/pay', [OrderController::class, 'pay'])->middleware('throttle:10,1,order-pay');

        // Espace salon (compte pro actif ; tout est limité à SON salon).
        Route::prefix('pro')->middleware(EnsureProAccount::class)->group(function () {
            Route::get('salon', [Pro\SalonController::class, 'show']);

            // Messagerie, côté salon : répondre, ou écrire à une cliente qui a réservé (C2).
            Route::get('conversations', [Pro\ConversationController::class, 'index']);
            Route::get('conversations/unread-count', [Pro\ConversationController::class, 'unreadCount']);
            Route::post('clients/{client}/conversation', [Pro\ConversationController::class, 'openForClient']);
            Route::post('bookings/{reference}/conversation', [Pro\ConversationController::class, 'openForBooking']);
            Route::post('orders/{reference}/conversation', [Pro\ConversationController::class, 'openForOrder']);
            Route::get('conversations/{conversation}/messages', [Pro\ConversationController::class, 'messages'])->whereNumber('conversation');
            Route::post('conversations/{conversation}/messages', [Pro\ConversationController::class, 'send'])->whereNumber('conversation')->middleware('throttle:30,1,messages');
            Route::post('conversations/{conversation}/read', [Pro\ConversationController::class, 'read'])->whereNumber('conversation');
            Route::post('conversations/{conversation}/archive', [Pro\ConversationController::class, 'archive'])->whereNumber('conversation');
            Route::post('conversations/{conversation}/mute', [Pro\ConversationController::class, 'mute'])->whereNumber('conversation');
            Route::get('quick-replies', [Pro\ConversationController::class, 'quickReplies']);
            Route::put('quick-replies', [Pro\ConversationController::class, 'saveQuickReplies']);
            Route::post('conversations/{conversation}/messages/{message}/report', [Pro\ConversationController::class, 'report'])
                ->whereNumber(['conversation', 'message'])->middleware('throttle:10,1,reports');
            Route::post('salon', [Pro\SalonController::class, 'store']);
            Route::patch('salon', [Pro\SalonController::class, 'update']);
            Route::middleware('throttle:30,1')->group(function () {
                Route::post('salon/cover', [Pro\SalonController::class, 'cover']);
                Route::post('salon/photos', [Pro\SalonController::class, 'addPhoto']);
            });
            Route::delete('salon/photos/{photo}', [Pro\SalonController::class, 'deletePhoto'])->whereNumber('photo');

            Route::get('services', [Pro\ServiceController::class, 'index']);
            Route::post('services', [Pro\ServiceController::class, 'store']);
            Route::patch('services/{service}', [Pro\ServiceController::class, 'update'])->whereNumber('service');
            Route::delete('services/{service}', [Pro\ServiceController::class, 'destroy'])->whereNumber('service');

            Route::put('hours', [Pro\ScheduleController::class, 'hours']);
            Route::post('closures', [Pro\ScheduleController::class, 'addClosure']);
            Route::delete('closures/{closure}', [Pro\ScheduleController::class, 'deleteClosure'])->whereNumber('closure');

            Route::get('bookings', [Pro\AgendaController::class, 'index']);
            Route::get('slots', [Pro\AgendaController::class, 'slots']);
            Route::post('bookings', [Pro\AgendaController::class, 'store'])->middleware('throttle:60,1');
            Route::post('bookings/{reference}/complete', [Pro\AgendaController::class, 'complete']);
            Route::post('bookings/{reference}/no-show', [Pro\AgendaController::class, 'noShow']);
            Route::post('bookings/{reference}/cancel', [Pro\AgendaController::class, 'cancel']);

            Route::get('products', [Pro\ProductController::class, 'index']);
            Route::post('products', [Pro\ProductController::class, 'store']);
            Route::patch('products/{product}', [Pro\ProductController::class, 'update'])->whereNumber('product');
            Route::delete('products/{product}', [Pro\ProductController::class, 'destroy'])->whereNumber('product');
            Route::post('products/{product}/photo', [Pro\ProductController::class, 'photo'])->whereNumber('product')->middleware('throttle:30,1');

            Route::get('orders', [Pro\OrderController::class, 'index']);
            Route::get('orders/{reference}', [Pro\OrderController::class, 'show']);
            Route::post('orders/{reference}/cancel', [Pro\OrderController::class, 'cancel']);
            Route::post('orders/{reference}/{action}', [Pro\OrderController::class, 'advance'])->whereIn('action', ['confirm', 'ready', 'complete']);

            Route::get('stats', Pro\StatsController::class);

            Route::get('reviews', [Pro\ReviewController::class, 'index']);
            Route::post('reviews/{review}/reply', [Pro\ReviewController::class, 'reply'])->whereNumber('review');
        });

        // Espace admin (web) : administrateur actif uniquement, actions journalisées.
        Route::prefix('admin')->middleware(EnsureAdmin::class)->controller(AdminController::class)->group(function () {
            Route::get('stats', 'stats');
            Route::get('salons', 'salons');
            Route::get('salons/{salon:id}', 'salon');
            Route::post('salons/{salon:id}/approve', 'approve');
            Route::post('salons/{salon:id}/reject', 'reject');
            Route::post('salons/{salon:id}/suspend', 'suspend');
            Route::post('salons/{salon:id}/reactivate', 'reactivate');
            Route::get('users', 'users');
            Route::post('users/{user}/suspend', 'suspendUser');
            Route::post('users/{user}/reactivate', 'reactivateUser');
            Route::get('refunds', 'refunds');
            Route::post('bookings/{reference}/refunded', 'markRefunded');
            Route::get('duplicate-payments', 'duplicatePayments');
            Route::get('order-refunds', 'orderRefunds');
            Route::post('orders/{reference}/refunded', 'markOrderRefunded');
            Route::post('payments/{payment}/refunded', 'markPaymentRefunded');
            Route::get('logs', 'logs');
        });
        Route::prefix('admin')->middleware(EnsureAdmin::class)->group(function () {
            Route::get('reviews', [ReviewModerationController::class, 'index']);
            Route::post('reviews/{review}/hide', [ReviewModerationController::class, 'hide']);
            Route::post('reviews/{review}/restore', [ReviewModerationController::class, 'restore']);
            Route::post('reviews/{review}/dismiss', [ReviewModerationController::class, 'dismiss']);
            Route::get('messages', [MessageModerationController::class, 'index']);
            Route::post('messages/{message}/hide', [MessageModerationController::class, 'hide']);
            Route::post('messages/{message}/dismiss', [MessageModerationController::class, 'dismiss']);
        });

        // Démo uniquement : simuler la réponse du prestataire (passerelle « fake »).
        if (config('glowup.payment_driver') === 'fake' && ! app()->isProduction()) {
            Route::post('dev/payments/{payment}/simulate', [BookingController::class, 'simulate']);
        }
    });
});
