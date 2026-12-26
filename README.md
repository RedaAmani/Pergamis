# Pergamis

Pergamis is an application for browsing and managing a book library hosted on [Calibre-Web](https://github.com/janeczku/calibre-web), [Calibre-Web Automated](https://github.com/crocodilestick/Calibre-Web-Automated), [Calibre-Web-NextGen](https://github.com/new-usemame/Calibre-Web-NextGen), [Grimmory](https://github.com/grimmory-tools/grimmory), or any other OPDS-compatible server.

Built with [Flutter](https://flutter.dev), Pergamis is available on **Windows, Linux, and Android**. The application lets you browse and manage your library, download books, and read EPUB and PDF files.

## Installation

Download the latest version of Pergamis from the [Releases](https://github.com/RedaAmani/Pergamis/releases) page.

### Windows

Two formats are available for 64-bit Windows:

- **Installer (`Pergamis-Setup.exe`)**: standard installation with Start Menu shortcuts, an optional desktop shortcut, and an uninstaller available through Windows. You can install the application for the current user or for all users.
- **Portable version**: an archive to extract to a folder of your choice. Run `Pergamis.exe` to launch the application without installing it.

### Linux

Two formats are available for Linux x86_64:

- **Debian package (`.deb`)**: system-integrated installation, with an application menu entry and uninstallation through the package manager.
- **Portable version (`.tar.gz`)**: extract the archive, then run the `pergamis` executable from the extracted folder.

## Features

- Connect to Calibre-Web, Calibre-Web Automated, Calibre-Web-NextGen, Grimmory, and OPDS catalogs.
- Browse your library and search for books.
- Browse by category and view book metadata.
- Manage reading statuses, favorites, and shelves.
- Create and browse Magic Shelves on compatible servers.
- Read EPUB and PDF books using the built-in reader.
- Customize the display, theme, and text size.
- Download books and upload files to your library.
- Integrate with services such as BookDrop, Send-to-E-Reader, and Shelfmark, depending on your server configuration.

Some features depend on the server in use, account permissions, and configured services.

## Reading Progress Synchronization

Pergamis supports several synchronization methods, depending on the server and reader being used.

| Method | Compatibility | How it works |
|---|---|---|
| KOReader Sync | Calibre-Web Automated and Calibre-Web-NextGen | Synchronizes EPUB reading progress with devices running KOReader. |
| WebDAV | Servers providing a WebDAV service | Synchronizes reading progress for EPUB, PDF, and CBZ files. |
| Reading status | Calibre-Web and its derivatives | Updates a book's reading status when it is finished in the built-in reader. |

Standard Calibre-Web does not provide a dedicated API for synchronizing reading positions. Synchronization options therefore vary depending on the server.

### OPDS Catalogs

OPDS catalogs allow you to browse and download books. Since the OPDS protocol is read-only, editing metadata and managing shelves require a direct connection to the server using an account with the appropriate permissions.

## Bug Reports and Contributions

Bug reports, suggestions, and feature requests are welcome.

- [Report an issue](https://github.com/RedaAmani/Pergamis/issues/new)
- [View open issues](https://github.com/RedaAmani/Pergamis/issues)
- [Contribution guide](CONTRIBUTING.md)

## Privacy

Pergamis does not collect personal data or information about how the application is used. It contains no analytics, tracking, or advertising services.

Settings, credentials, downloaded books, and reading data are stored locally on your device.

See the [Privacy Policy](PRIVACY.md) for more details.

## License

Pergamis is distributed under the [GNU General Public License v3.0](LICENSE), accompanied by an [additional permission](LICENSE-EXCEPTION.md).

Third-party libraries retain their own licenses. The corresponding information is available in their license files and in the application's license information page.

## Credits

Pergamis is a fork of the [Calibre Web Companion](https://github.com/doen1el/calibre-web-companion) project. The original project's work forms the foundation of this application.

Other projects and tools used:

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
