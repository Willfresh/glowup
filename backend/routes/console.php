<?php

use App\Models\Salon;
use App\Models\SalonPhoto;
use App\Services\BookingService;
use App\Support\Thumbs;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('bookings:expire', function (BookingService $bookings) {
    $count = $bookings->expireUnpaid();
    $this->info("{$count} réservation(s) impayée(s) expirée(s).");
})->purpose('Libère les créneaux des réservations non payées à temps (risque R2)');

// Production : cron « * * * * * php artisan schedule:run ».
Schedule::command('bookings:expire')->everyMinute()->withoutOverlapping();

Artisan::command('bookings:remind', function (BookingService $bookings) {
    $count = $bookings->sendReminders();
    $this->info("{$count} rappel(s) envoyé(s).");
})->purpose('Rappels aux clients 24 h et 2 h avant leur rendez-vous');

Schedule::command('bookings:remind')->everyFiveMinutes()->withoutOverlapping();

// Audit du 01/12/2026 (X1) : les jetons de connexion expirés sont effacés de la base.
Schedule::command('sanctum:prune-expired --hours=24')->daily();

Artisan::command('media:thumbs', function () {
    $paths = Salon::whereNotNull('cover')->pluck('cover')->merge(SalonPhoto::pluck('path'))->unique();
    $made = $paths->filter(fn ($p) => Thumbs::make($p) !== null)->count();
    $this->info("{$made} vignette(s) prête(s) sur {$paths->count()} image(s).");
})->purpose('Crée les vignettes manquantes des photos de salons (économie de données, U3)');
