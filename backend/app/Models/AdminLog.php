<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/** Trace d'une action admin (ajout seul). */
class AdminLog extends Model
{
    public const UPDATED_AT = null;

    protected $guarded = ['*'];

    protected function casts(): array
    {
        return ['details' => 'array', 'created_at' => 'datetime'];
    }

    public static function record(User $admin, string $action, string $type, int $id, array $details = []): self
    {
        return self::forceCreate([
            'admin_id' => $admin->id,
            'action' => $action,
            'subject_type' => $type,
            'subject_id' => $id,
            'details' => $details ?: null,
        ]);
    }

    public function admin(): BelongsTo
    {
        return $this->belongsTo(User::class, 'admin_id');
    }
}
