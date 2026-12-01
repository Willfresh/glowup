<?php

namespace App\Notifications;

use App\Models\Message;
use App\Services\ReviewService;

/** Nouveau message (cliente → salon ou salon → cliente). */
class NewMessage extends GlowNotification
{
    public function category(): ?string
    {
        return 'messages';
    }

    public function __construct(public Message $message)
    {
        $this->sendAfterCommit();
    }

    public function type(): string
    {
        return 'message.new';
    }

    private function fromSalon(): bool
    {
        return $this->message->side === 'salon';
    }

    public function title(object $notifiable): string
    {
        $c = $this->message->conversation;

        return 'Nouveau message de '.($this->fromSalon() ? $c->salon->name : ReviewService::displayName($c->client->name));
    }

    /** Dans l'appli : un aperçu du message. */
    public function body(object $notifiable): string
    {
        return '« '.mb_strimwidth($this->message->body, 0, 140, '…').' »';
    }

    /** Écran verrouillé : jamais le texte du message (C5, N3). */
    public function pushBody(object $notifiable): string
    {
        return 'Ouvrez GlowUp pour le lire et répondre.';
    }

    /** Pas d'e-mail pour chaque message : l'appli et le push suffisent. */
    public function via(object $notifiable): array
    {
        return array_values(array_diff(parent::via($notifiable), ['mail']));
    }

    public function link(): ?string
    {
        $id = $this->message->conversation_id;

        return $this->fromSalon() ? '/messages/'.$id : '/pro/messages/'.$id;
    }

    protected function webPath(): string
    {
        return '/messages/'.$this->message->conversation_id;
    }
}
