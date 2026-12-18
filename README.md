# Pergamis

Pergamis est une application de bureau permettant de parcourir et de gérer une bibliothèque hébergée sur [Calibre-Web](https://github.com/janeczku/calibre-web), [Calibre-Web Automated](https://github.com/crocodilestick/Calibre-Web-Automated), [Calibre-Web-NextGen](https://github.com/new-usemame/Calibre-Web-NextGen), [Grimmory](https://github.com/grimmory-tools/grimmory) ou un autre serveur compatible OPDS.

L'application est développée avec [Flutter](https://github.com/flutter/flutter).

## Installation

### Linux

Les versions Linux sont produites par le workflow GitHub Actions **Build Linux**.

Deux formats sont disponibles dans les artefacts du workflow :

- **Paquet Debian (`.deb`)** : installation intégrée au système, avec désinstallation via le gestionnaire de paquets.
- **Archive (`.tar.gz`)** : version portable à extraire et à lancer depuis son dossier.

Pour récupérer les fichiers :

1. Ouvrir l'onglet [Actions](https://github.com/RedaAmani/Pergamis/actions).
2. Sélectionner le workflow **Build Linux**.
3. Ouvrir une exécution réussie.
4. Télécharger l'artefact `pergamis-linux-x64`.

Les artefacts du workflow sont conservés pendant 14 jours.

## Fonctionnalités

- Connexion aux serveurs Calibre-Web, Calibre-Web Automated, Grimmory et aux catalogues OPDS.
- Parcours de la bibliothèque, recherche et navigation par catégories.
- Consultation des informations et métadonnées des livres.
- Gestion des statuts de lecture, des favoris et des étagères.
- Création et consultation de Magic Shelves sur les serveurs compatibles.
- Lecture intégrée des fichiers EPUB et PDF.
- Synchronisation de la progression de lecture avec KOReader Sync ou un serveur WebDAV.
- Envoi de livres vers une liseuse avec BookDrop ou par les fonctions disponibles sur le serveur.
- Téléchargement et envoi de livres vers la bibliothèque.
- Personnalisation de l'affichage, du thème et de la taille du texte.

Certaines fonctions dépendent du type de serveur utilisé et des services qu'il propose.

## Synchronisation de la progression de lecture

Calibre-Web standard ne fournit pas d'API pour synchroniser les positions de lecture. Pergamis propose plusieurs méthodes selon le serveur :

| Méthode | Compatibilité | Remarques |
|---|---|---|
| KOReader Sync | Calibre-Web Automated et Calibre-Web-NextGen | Synchronisation EPUB avec les appareils utilisant KOReader. |
| WebDAV | Serveurs disposant d'un stockage WebDAV | Synchronisation des positions EPUB, PDF et CBZ. |
| Statut de lecture | Calibre-Web et ses dérivés | Mise à jour du statut lorsqu'un livre est terminé dans le lecteur intégré. |

Les catalogues OPDS permettent de parcourir, télécharger et lire les livres. Le protocole OPDS étant en lecture seule, la modification des métadonnées et la gestion des étagères nécessitent une connexion au serveur avec le type de compte approprié.

## Signalement et contributions

Les rapports de bugs, suggestions et demandes d'amélioration sont les bienvenus.

- [Signaler un problème](https://github.com/RedaAmani/Pergamis/issues/new)
- [Consulter les problèmes ouverts](https://github.com/RedaAmani/Pergamis/issues)
- [Contribuer au projet](CONTRIBUTING.md)

## Licence

Consulter le fichier [LICENSE](LICENSE) pour les conditions de distribution du projet et [PRIVACY.md](PRIVACY.md) pour la politique de confidentialité.

## Crédits

Pergamis est un fork du projet [Calibre Web Companion](https://github.com/doen1el/calibre-web-companion). Le travail du projet d'origine constitue la base de cette application.

Autres projets et outils utilisés :

- [Calibre Web](https://github.com/janeczku/calibre-web)
- [Calibre-Web Automated](https://github.com/crocodilestick/Calibre-Web-Automated)
- [shelfmark](https://github.com/calibrain/shelfmark)
- [BookDrop](https://github.com/eitan12345om/book-drop)
- [Flutter](https://github.com/flutter/flutter)
- [IconKitchen](https://icon.kitchen)
- [CosmosEpub](https://github.com/Mamasodikov/cosmos_epub)
- [pdfx](https://github.com/ScerIO/packages.flutter/tree/main/packages/pdfx)
