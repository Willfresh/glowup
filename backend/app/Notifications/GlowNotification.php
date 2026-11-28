<?php

namespace App\Notifications;

use App\Notifications\Channels\PushChannel;
use Carbon\CarbonInterface;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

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

    abstract public function body(object $notifiable): string;

    /** Route de l'app à ouvrir (ex. « /booking/GUAB12CD »). */
    abstract public function link(): ?string;

    /** Texte du push : court et sans donnée personnelle sensible (risque N3). */
    public function pushBody(object $notifiable): string
    {
        return $this->body($notifiable);
    }

    public function via(object $notifiable): array
    {
        $channels = ['database'];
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
