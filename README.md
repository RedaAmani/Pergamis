# Pergamis

Pergamis est une application permettant de parcourir et de gérer une bibliothèque de livres hébergée sur [Calibre-Web](https://github.com/janeczku/calibre-web), [Calibre-Web Automated](https://github.com/crocodilestick/Calibre-Web-Automated), [Calibre-Web-NextGen](https://github.com/new-usemame/Calibre-Web-NextGen), [Grimmory](https://github.com/grimmory-tools/grimmory) ou tout autre serveur compatible OPDS.

Développé avec [Flutter](https://flutter.dev), Pergamis est disponible sur **Windows, Linux et Android**. L'application permet de parcourir et de gérer sa bibliothèque, de télécharger des livres et de lire des fichiers EPUB et PDF.

## Installation

Téléchargez la dernière version de Pergamis depuis la page [Releases](https://github.com/RedaAmani/Pergamis/releases).

### Windows

Deux formats sont prévus pour Windows 64 bits :

- **Installateur (`Pergamis-Setup.exe`)** : installation classique avec raccourcis dans le menu Démarrer, option de création d'un raccourci sur le bureau et désinstallation depuis Windows. L'installation peut être effectuée pour l'utilisateur courant ou pour tous les utilisateurs.
- **Version portable** : archive à extraire dans le dossier de votre choix. L'application se lance avec `Pergamis.exe`, sans installation.

### Linux

Deux formats sont prévus pour Linux x86_64 :

- **Paquet Debian (`.deb`)** : installation intégrée au système, avec entrée dans le menu des applications et désinstallation via le gestionnaire de paquets.
- **Version portable (`.tar.gz`)** : archive à extraire, puis lancement de l'exécutable `pergamis` depuis le dossier extrait.

## Fonctionnalités

- Connexion aux serveurs Calibre-Web, Calibre-Web Automated, Calibre-Web-NextGen, Grimmory et aux catalogues OPDS.
- Parcours de la bibliothèque et recherche de livres.
- Navigation par catégories et consultation des métadonnées.
- Gestion des statuts de lecture, des favoris et des étagères.
- Création et consultation de Magic Shelves sur les serveurs compatibles.
- Lecture intégrée des livres EPUB et PDF.
- Personnalisation de l'affichage, du thème et de la taille du texte.
- Téléchargement de livres et envoi de fichiers vers la bibliothèque.
- Intégration de services tels que BookDrop, Send-to-E-Reader et Shelfmark, selon la configuration du serveur.

Certaines fonctionnalités dépendent du serveur utilisé, des droits du compte et des services configurés.

## Synchronisation de la progression de lecture

Pergamis propose plusieurs méthodes de synchronisation selon le serveur et le type de lecteur utilisé.

| Méthode | Compatibilité | Fonctionnement |
|---|---|---|
| KOReader Sync | Calibre-Web Automated et Calibre-Web-NextGen | Synchronisation de la progression EPUB avec les appareils utilisant KOReader. |
| WebDAV | Serveurs disposant d'un service WebDAV | Synchronisation de la progression EPUB, PDF et CBZ. |
| Statut de lecture | Calibre-Web et ses dérivés | Mise à jour du statut d'un livre lorsqu'il est terminé dans le lecteur intégré. |

Calibre-Web standard ne fournit pas d'API dédiée à la synchronisation des positions de lecture. Les possibilités de synchronisation varient donc selon le serveur.

### Catalogues OPDS

Les catalogues OPDS permettent de parcourir et de télécharger des livres. Le protocole OPDS étant en lecture seule, la modification des métadonnées et la gestion des étagères nécessitent une connexion directe au serveur avec un compte disposant des droits appropriés.

## Signalement et contributions

Les rapports de bugs, suggestions et demandes d'amélioration sont les bienvenus.

- [Signaler un problème](https://github.com/RedaAmani/Pergamis/issues/new)
- [Consulter les problèmes ouverts](https://github.com/RedaAmani/Pergamis/issues)
- [Guide de contribution](CONTRIBUTING.md)

## Confidentialité

Pergamis ne collecte aucune donnée personnelle ni information sur l'utilisation de l'application. Il ne contient aucun service d'analyse, de suivi ou de publicité.

Les paramètres, identifiants, livres téléchargés et données de lecture sont stockés localement sur l'appareil.

Consulter la [politique de confidentialité](PRIVACY.md) pour plus de détails.

## Licence

Pergamis est distribué sous licence [GNU General Public License v3.0](LICENSE), accompagnée d'une [permission additionnelle](LICENSE-EXCEPTION.md).

Les bibliothèques tierces conservent leurs propres licences. Les informations correspondantes sont disponibles dans leurs fichiers de licence et dans la page des licences de l'application.

## Crédits

Pergamis est un fork du projet [Calibre Web Companion](https://github.com/doen1el/calibre-web-companion). Le travail du projet d'origine constitue la base de cette application.

Autres projets et outils utilisés :

- [Calibre-Web](https://github.com/janeczku/calibre-web)
- [Calibre-Web Automated](https://github.com/crocodilestick/Calibre-Web-Automated)
- [Calibre-Web-NextGen](https://github.com/new-usemame/Calibre-Web-NextGen)
- [Grimmory](https://github.com/grimmory-tools/grimmory)
- [Shelfmark](https://github.com/calibrain/shelfmark)
- [BookDrop](https://github.com/eitan12345om/book-drop)
- [Flutter](https://github.com/flutter/flutter)
- [IconKitchen](https://icon.kitchen)
- [CosmosEpub](https://github.com/Mamasodikov/cosmos_epub)
- [pdfx](https://github.com/ScerIO/packages.flutter/tree/main/packages/pdfx)
