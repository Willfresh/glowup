<?php

return [
    // Fuseau des salons (affichage, horaires d'ouverture). La base est en UTC.
    'timezone' => env('GLOWUP_TIMEZONE', 'Africa/Lome'),

    // Pas entre deux créneaux proposés (minutes).
    'slot_step' => 30,

    // Délai minimum entre maintenant et un créneau réservable (minutes).
    'min_lead' => 60,

    // Nombre de jours ouverts à la réservation à l'avance.
    'max_days_ahead' => 30,

    // Durée de blocage d'un créneau non payé (minutes) — risque R2.
    'payment_hold' => 15,

    // Réservations impayées simultanées max. par client (anti-blocage de créneaux).
    'max_pending_per_user' => 3,

    // Annulation gratuite jusqu'à N heures avant le rendez-vous (décision Q4 par défaut).
    'free_cancellation_hours' => 24,

    'currency' => 'XOF',

    /*
    | Paiement. `fake` en développement et en test : même cycle de vie que les
    | vraies passerelles (paiement en attente → webhook signé → confirmation).
    | En production : `live` → T-Money/Flooz via PayGate, carte via Flutterwave.
    */
    'payment_driver' => env('PAYMENT_DRIVER', 'fake'),
    'fake_gateway_secret' => env('FAKE_GATEWAY_SECRET', 'glowup-dev-secret'),

    'paygate' => [
        'auth_token' => env('PAYGATE_AUTH_TOKEN'),
        'base_url' => env('PAYGATE_BASE_URL', 'https://paygateglobal.com/api/v1'),
    ],

    'flutterwave' => [
        'secret_key' => env('FLUTTERWAVE_SECRET_KEY'),
        'webhook_hash' => env('FLUTTERWAVE_WEBHOOK_HASH'),
    ],

    /*
    | Notifications push. `log` tant que le projet Firebase n'existe pas (les
    | messages sont écrits dans le journal) ; `fcm` ensuite, avec le fichier de
    | clé du compte de service (JSON) et l'identifiant du projet.
    */
    'push_driver' => env('PUSH_DRIVER', 'log'),
    'fcm' => [
        'project_id' => env('FCM_PROJECT_ID'),
        'credentials' => env('FCM_CREDENTIALS'), // chemin du JSON du compte de service
    ],

    // Lien des boutons dans les e-mails (site public).
    /*
    | SMS (confirmation, rappel de la veille, annulation par le salon).
    | `log` : écrits dans le journal (aucun fournisseur choisi pour l'instant) ;
    | `none` : désactivés. Un fournisseur réel s'ajoute derrière App\Sms\SmsSender.
    */
    'sms_driver' => env('SMS_DRIVER', 'log'),

    'web_url' => env('GLOWUP_WEB_URL', 'http://localhost:3010'),

    /*
    | Contacts de l'équipe GlowUp montrés dans « Aide et contact » (§20).
    | Vides tant que l'équipe ne les a pas fournis : l'appli masque alors les boutons.
    */
    'support_whatsapp' => env('SUPPORT_WHATSAPP'),
    'support_email' => env('SUPPORT_EMAIL'),
];
