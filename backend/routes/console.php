<?php

use App\Services\BookingService;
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
