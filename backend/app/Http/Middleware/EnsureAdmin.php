<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** Espace admin : administrateur actif uniquement (risque A1). */
class EnsureAdmin
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();
        abort_unless($user && $user->isAdmin() && $user->isActive(), 403, 'Réservé aux administrateurs.');

        return $next($request);
    }
}
