<script setup lang="ts">
useSeoMeta({ title: 'Confidentialité · GlowUp', description: 'Quelles données GlowUp utilise, pourquoi, et comment les supprimer.' })
</script>

<template>
  <LegalPage title="Politique de confidentialité" updated="30 novembre 2026">
    <p class="note">Cette politique décrit les données que l'application et le site utilisent réellement. Elle doit être relue par un juriste avant la mise en ligne publique, notamment au regard de la loi togolaise sur la protection des données à caractère personnel.</p>

    <h2>1. Responsable du traitement</h2>
    <p><span class="todo">[nom de la société, adresse, e-mail de contact, à compléter]</span></p>

    <h2>2. Les données utilisées, et pourquoi</h2>
    <h3>Compte</h3>
    <ul>
      <li><strong>Nom, téléphone, e-mail (facultatif), mot de passe</strong> : vous connecter, vous identifier auprès du salon, vous envoyer confirmations et rappels. Le mot de passe est enregistré sous forme chiffrée, jamais lisible.</li>
    </ul>
    <h3>Rendez-vous et paiements</h3>
    <ul>
      <li><strong>Rendez-vous</strong> (salon, prestation, date, prix, note éventuelle laissée au salon) : organiser la prestation et permettre au salon de tenir ses comptes.</li>
      <li><strong>Paiement</strong> : le numéro mobile money est transmis au prestataire de paiement pour la transaction. GlowUp ne conserve qu'une empreinte de ce numéro, pour éviter qu'un même paiement soit demandé deux fois.</li>
    </ul>
    <h3>Position</h3>
    <ul>
      <li>« Autour de moi » utilise la position de votre téléphone ou de votre navigateur, <strong>seulement si vous l'autorisez</strong>. Elle est arrondie à environ 1 km avant d'être envoyée, sert uniquement à trier les salons par distance, et <strong>n'est jamais enregistrée</strong> sur nos serveurs.</li>
      <li>Un salon peut enregistrer la position exacte de son établissement : elle est publique, comme son adresse.</li>
    </ul>
    <h3>Messagerie et avis</h3>
    <ul>
      <li>Les messages échangés avec un salon sont conservés pour la conversation et la modération des signalements.</li>
      <li>Avant toute réservation, un salon ne voit que votre prénom et l'initiale de votre nom, jamais votre numéro.</li>
      <li>Vos avis sont publiés avec votre prénom et l'initiale de votre nom.</li>
    </ul>
    <h3>Notifications</h3>
    <ul>
      <li>Si vous les autorisez, un identifiant d'appareil sert à vous envoyer des notifications. Le texte des messages n'apparaît jamais sur l'écran verrouillé.</li>
      <li>Des SMS sont envoyés pour la confirmation d'un rendez-vous, le rappel de la veille et une annulation par le salon.</li>
    </ul>
    <h3>Réglages enregistrés sur votre appareil</h3>
    <ul>
      <li>Zone de recherche choisie, économiseur de données, profil de connexion : enregistrés sur votre téléphone ou dans votre navigateur, pour que l'application s'ouvre rapidement.</li>
    </ul>

    <h2>3. Qui y a accès</h2>
    <ul>
      <li><strong>Le salon</strong> chez qui vous réservez : votre nom, votre téléphone et votre note, pour votre rendez-vous.</li>
      <li><strong>Les prestataires techniques</strong> : paiement mobile money, envoi de SMS, notifications, hébergement. Ils ne reçoivent que ce qui est nécessaire à leur service.</li>
      <li><strong>L'équipe GlowUp</strong> : support, remboursements, modération. Ses actions sont journalisées.</li>
    </ul>
    <p>GlowUp ne vend pas vos données.</p>

    <h2>4. Durée de conservation</h2>
    <ul>
      <li>Compte : tant qu'il existe.</li>
      <li>Après suppression du compte : vos données personnelles sont effacées immédiatement ; l'historique des rendez-vous et vos avis restent, sans votre nom ni votre numéro (« Ancienne cliente »), car le salon en a besoin pour ses comptes.</li>
      <li>Données de paiement : <span class="todo">[durée légale de conservation des pièces comptables, à compléter]</span>.</li>
    </ul>

    <h2>5. Vos droits</h2>
    <ul>
      <li><strong>Accès et rectification</strong> : vos informations sont visibles et modifiables dans « Profil » (application) ou « Mon compte » (site).</li>
      <li><strong>Suppression</strong> : à tout moment, depuis l'application ou le site. <NuxtLink to="/supprimer-mon-compte">Voir comment</NuxtLink>.</li>
      <li><strong>Position</strong> : vous pouvez retirer l'autorisation dans les réglages de votre téléphone ou de votre navigateur ; l'application reste utilisable en choisissant une ville.</li>
      <li>Pour toute autre demande : <span class="todo">[e-mail de contact, à compléter]</span>. Vous pouvez aussi saisir l'autorité de protection des données compétente au Togo.</li>
    </ul>

    <h2>6. Sécurité</h2>
    <p>Les échanges sont chiffrés (HTTPS), les mots de passe sont stockés chiffrés, les paiements sont vérifiés par signature, et l'accès aux données est limité à ce dont chacun a besoin.</p>
  </LegalPage>
</template>
