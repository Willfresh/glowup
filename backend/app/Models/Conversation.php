<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

/** Une conversation par couple cliente–salon (CONCEPTION §16). */
class Conversation extends Model
{
    protected $guarded = ['id'];

    protected function casts(): array
    {
        return [
            'last_message_at' => 'datetime', 'client_archived_at' => 'datetime', 'salon_archived_at' => 'datetime',
            'client_muted' => 'boolean', 'salon_muted' => 'boolean', 'auto_replied_at' => 'datetime',
        ];
    }

    public function client(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    public function salon(): BelongsTo
    {
        return $this->belongsTo(Salon::class);
    }

    public function messages(): HasMany
    {
        return $this->hasMany(Message::class);
    }

    public function lastMessage(): HasOne
    {
        return $this->hasOne(Message::class)->latestOfMany();
    }

    /** Messages de l'autre côté pas encore lus par [side]. */
    public function unreadFor(string $side): int
    {
        $readId = (int) ($side === 'client' ? $this->client_read_id : $this->salon_read_id);

        // Le message d'absence automatique ne compte pas comme un message à lire.
        return $this->messages()->where('side', '!=', $side)->where('kind', '!=', 'auto')->where('id', '>', $readId)->count();
    }
}
