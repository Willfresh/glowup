<?php

namespace App\Notifications;

use App\Notifications\Channels\PushChannel;
use App\Notifications\Channels\SmsChannel;
use Carbon\CarbonInterface;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\AnonymousNotifiable;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;
use Illuminate\Support\Str;

/**
 * Base des notifications GlowUp : un même contenu (titre, texte, lien) décliné
 * dans l'app (base de données), par e-mail et en push.
 *
 * - Envoyée en file d'attente, après validation de la transaction (risque N4).
 * - E-mail seulement si la personne a une adresse ; push seulement si un
 *   appareil est enregistré.
 */
abstract class GlowNotification extends Notification implements ShouldQueue
{
    use Queueable;

    /** À appeler dans chaque constructeur : envoi seulement une fois la transaction validée (N4). */
    protected function sendAfterCommit(): void
    {
        $this->afterCommit();
    }

    /** Identifiant stable, lu par les apps (ex. « booking.confirmed »). */
    abstract public function type(): string;

    abstract public function title(object $notifiable): string;

    /**
     * Catégorie réglable dans le profil (CONCEPTION §20) : `bookings`, `messages`,
     * `orders`, `reviews`. Null = toujours envoyée (remboursement, validation du salon : H9).
     */
    public function category(): ?string
    {
        return null;
    }

    abstract public function body(object $notifiable): string;

    /** Route de l'app à ouvrir (ex. « /booking/GUAB12CD »). */
    abstract public function link(): ?string;

    /** Texte du push : court et sans donnée personnelle sensible (risque N3). */
    public function pushBody(object $notifiable): string
    {
        return $this->body($notifiable);
    }

    /**
     * Aussi par SMS ? Réservé aux messages qui comptent (confirmation, rappel de
     * la veille, annulation par le salon) : un SMS coûte (N6).
     */
    public function sendsSms(): bool
    {
        return false;
    }

    /** SMS : une seule page de 160 caractères sans accents (N7). */
    public function toSms(object $notifiable): string
    {
        return self::sms('GlowUp : '.$this->title($notifiable).'. '.$this->body($notifiable));
    }

    protected static function sms(string $text): string
    {
        $text = str_replace(['«', '»', '’', '–', '…'], ['"', '"', "'", '-', '...'], $text);
        $ascii = (string) preg_replace('/[^\x20-\x7E]/', '', Str::ascii($text));
        $ascii = trim((string) preg_replace('/\s+/', ' ', $ascii));

        return strlen($ascii) <= 160 ? $ascii : rtrim(substr($ascii, 0, 157)).'...';
    }

    private function smsOn(object $notifiable): bool
    {
        return $this->sendsSms() && config('glowup.sms_driver') !== 'none'
            && (bool) ($notifiable->routeNotificationFor(SmsChannel::class) ?? ($notifiable->phone ?? null));
    }

    public function via(object $notifiable): array
    {
        // Client sans compte (ajouté par le salon) : SMS seulement.
        if ($notifiable instanceof AnonymousNotifiable) {
            return $this->smsOn($notifiable) ? [SmsChannel::class] : [];
        }
        $channels = ['database'];
        // H9 : catégorie coupée par la personne → seulement la liste dans l'appli.
        if (method_exists($notifiable, 'wantsNotification') && ! $notifiable->wantsNotification($this->category())) {
            return $channels;
        }
        if ($this->smsOn($notifiable)) {
            $channels[] = SmsChannel::class;
        }
        if (! empty($notifiable->email)) {
            $channels[] = 'mail';
        }
        if (method_exists($notifiable, 'deviceTokens') && $notifiable->deviceTokens()->exists()) {
            $channels[] = PushChannel::class;
        }

        return $channels;
    }

    public function toArray(object $notifiable): array
    {
        return array_filter([
            'type' => $this->type(),
            'title' => $this->title($notifiable),
            'body' => $this->body($notifiable),
            'link' => $this->link(),
        ], fn ($v) => $v !== null);
    }

    public function toMail(object $notifiable): MailMessage
    {
        $mail = (new MailMessage)
            ->subject($this->title($notifiable))
            ->greeting('Bonjour '.strtok((string) $notifiable->name, ' ').',')
            ->line($this->body($notifiable))
            ->salutation('À bientôt sur GlowUp');

        if ($this->link()) {
            $mail->action('Ouvrir GlowUp', rtrim((string) config('glowup.web_url'), '/').$this->webPath());
        }

        return $mail;
    }

    /** Données du push (titre, texte, données pour ouvrir le bon écran). */
    public function toPush(object $notifiable): array
    {
        return [
            'title' => $this->title($notifiable),
            'body' => $this->pushBody($notifiable),
            'data' => array_filter(['type' => $this->type(), 'link' => $this->link()]),
        ];
    }

    /** Chemin équivalent sur le site web. */
    protected function webPath(): string
    {
        return '/mon-compte';
    }

    // ---------- Mise en forme ----------

    protected static function money(int $amount): string
    {
        return number_format($amount, 0, ',', ' ').' FCFA';
    }

    /** « mardi 8 décembre à 10:00 » (heure de Lomé). */
    protected static function when(CarbonInterface $at): string
    {
        return $at->copy()->setTimezone(config('glowup.timezone'))->locale('fr')->isoFormat('dddd D MMMM [à] HH:mm');
    }

    protected static function time(CarbonInterface $at): string
    {
        return $at->copy()->setTimezone(config('glowup.timezone'))->format('H:i');
    }
}
