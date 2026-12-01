<?php

namespace App\Http\Resources;

use App\Models\User;
use App\Support\Media;
use App\Support\Thumbs;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin User */
class UserResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'email' => $this->email,
            'phone' => $this->phone,
            'role' => $this->role,
            'photo' => Media::url($this->photo),
            'photo_thumb' => Thumbs::url($this->photo),
            // Profil haut de gamme (§20) : visibles de la personne elle-même seulement.
            'notification_prefs' => $this->notificationPrefs(),
            'beauty_profile' => $this->beauty_profile ?: (object) [],
            'share_beauty_profile' => (bool) $this->share_beauty_profile,
            'payment_provider' => $this->payment_provider,
            'payment_phone' => $this->payment_phone,
        ];
    }
}
