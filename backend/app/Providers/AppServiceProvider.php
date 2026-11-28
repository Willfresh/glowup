<?php

namespace App\Providers;

use App\Push\FcmPushSender;
use App\Push\LogPushSender;
use App\Push\PushSender;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        // Push : journal en développement, Firebase quand le projet est configuré.
        $this->app->bind(PushSender::class, fn () => config('glowup.push_driver') === 'fcm'
            ? new FcmPushSender
            : new LogPushSender);
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        //
    }
}
