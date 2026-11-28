<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** Espace salon : compte professionnel actif uniquement (risque S7). */
class EnsureProAccount
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();
        abort_unless($user && $user->isSalon(), 403, 'Réservé aux comptes professionnels.');
        abort_unless($user->isActive(), 403, 'Ce compte est suspendu.');

        return $next($request);
    }
}
