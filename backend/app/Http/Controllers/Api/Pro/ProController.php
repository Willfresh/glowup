<?php

namespace App\Http\Controllers\Api\Pro;

use App\Http\Controllers\Controller;
use App\Models\Salon;
use Illuminate\Http\Request;

/** Base de l'espace salon : tout passe par le salon du compte connecté (S1). */
abstract class ProController extends Controller
{
    protected function salon(Request $request): Salon
    {
        $salon = $request->user()->salon;
        abort_if($salon === null, 404, 'Créez d\'abord votre salon.');

        return $salon;
    }
}
