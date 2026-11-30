<?php

namespace App\Services;

use App\Models\Booking;
use App\Models\Conversation;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\HttpException;

/**
 * Suppression de compte (CONCEPTION §17). La ligne `users` est gardée mais vidée
 * de toute donnée personnelle : les RDV passés et les avis restent cohérents
 * (comptes du salon, note), sans nom ni numéro (D4).
 */
class AccountService
{
    public function delete(User $user, string $password): void
    {
        // D1 : le téléphone a pu être prêté.
        if (! Hash::check($password, $user->password)) {
            throw ValidationException::withMessages(['password' => 'Mot de passe incorrect.']);
        }
        $this->refuseWhileSomethingIsPending($user);

        DB::transaction(function () use ($user) {
            $salon = $user->salon;
            if ($salon) {
                // Retiré du site ; ses conversations avec les clientes disparaissent.
                $salon->forceFill(['status' => 'deleted'])->save();
                Conversation::where('salon_id', $salon->id)->delete();
            }
            Conversation::where('user_id', $user->id)->delete();
            $user->favorites()->detach();
            $user->deviceTokens()->delete();
            $user->notifications()->delete();
            $user->tokens()->delete();
            if ($user->photo && ! str_starts_with($user->photo, 'http')) {
                Storage::disk('public')->delete($user->photo);
            }
            // D5 : téléphone et e-mail libérés (réinscription possible).
            $user->forceFill([
                'name' => $salon ? User::DELETED_SALON_NAME : User::DELETED_NAME,
                'email' => null,
                'phone' => null,
                'photo' => null,
                'password' => Hash::make(Str::random(40)),
                'status' => 'deleted',
            ])->save();
        });
    }

    private function refuseWhileSomethingIsPending(User $user): void
    {
        // D2 : un salon attend cette cliente.
        $upcoming = Booking::where('user_id', $user->id)->whereIn('status', ['confirmed', 'pending_payment'])
            ->where('starts_at', '>', now())->count();
        if ($upcoming > 0) {
            throw new HttpException(409, sprintf(
                'Vous avez %d rendez-vous à venir. Annulez-%s d\'abord, puis supprimez votre compte.',
                $upcoming, $upcoming > 1 ? 'les' : 'le',
            ));
        }
        // D3 : de l'argent à rendre.
        if (Booking::where('user_id', $user->id)->where('payment_status', 'refund_due')->exists()) {
            throw new HttpException(409, 'Un remboursement est en cours pour vous : attendez qu\'il soit effectué avant de supprimer votre compte.');
        }
        if ($salon = $user->salon) {
            $expected = Booking::where('salon_id', $salon->id)->whereIn('status', ['confirmed', 'pending_payment'])
                ->where('starts_at', '>', now())->count();
            if ($expected > 0) {
                throw new HttpException(409, sprintf(
                    '%d clientes ont un rendez-vous à venir dans votre salon. Honorez-les ou annulez-les d\'abord.',
                    $expected,
                ));
            }
        }
    }
}
