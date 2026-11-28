<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;

/** Jour de fermeture exceptionnelle (date locale du salon). */
#[Fillable(['date', 'reason'])]
class SalonClosure extends Model
{
    protected $table = 'closures';

    public $timestamps = false;
}
