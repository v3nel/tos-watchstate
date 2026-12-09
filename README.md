# WatchState for TOS 7

Packaging repository **tos-watchstate**: https://github.com/v3nel/tos-watchstate

This tree builds the TerraMaster TOS 7 App Center packages for [WatchState](https://github.com/arabcoders/watchstate). The upstream application stays under its own MIT licence. The packaging in this repository is MIT, copyright Venel (`LICENSE`). `publisher` and `auth` are Venel in every language. `help` and `official` point at this packaging repository. The container image remains the upstream Docker Hub image `arabcoders/watchstate`.

Compose does not set `TZ`. Chapter 9 of the TOS guide leaves the timezone to the NAS, so there is no default value.

The French documentation is below.

---

# WatchState pour TOS 7

Paquet d'application Docker pour l'App Center TOS 7, dépôt **tos-watchstate** : https://github.com/v3nel/tos-watchstate. WatchState (amont [arabcoders/watchstate](https://github.com/arabcoders/watchstate), licence MIT) synchronise l'état de lecture entre Plex, Jellyfin et Emby. Le packaging de ce dépôt est sous licence MIT au nom de Venel (`LICENSE`). Ce brouillon n'a pas été publié : la publication du dépôt public se fait de notre côté.

Le guide suivi est [tos-app-pkg-tools](https://github.com/terramaster-tos/tos-app-pkg-tools), chapitres 1 à 20, en particulier les chapitres 9, 13, 15 et 16. Les archives ont été validées avec **TOSAppSelfTestingTool v1.0.3-beta**.

## Version et image

| Élément | Valeur |
|---|---|
| Tag Docker Hub | `v1.11.1` (le tag `latest` n'est pas utilisé) |
| Version du paquet (`config.ini`) | `1.11.1` |
| Registre | `docker.io/arabcoders/watchstate` |
| Index multi-arch | `sha256:72c6d13772418b029ea03c764227156fa736e4e834d751fc2dc2dff6ed99c7b5` |
| Manifeste OCI linux/amd64 | `sha256:6f08e544fcc818a882fa91597d0eac0e36d79b0e76175c9afcfdfa28018ce724` |
| Manifeste OCI linux/arm64 | `sha256:a9b6b5e1f9347a80e9350324eb26eef5d61c8faac9f531fba98278632e995e36` |
| Port hôte | **18080** (conteneur 8080) |
| Utilisateur conteneur | `1000:1000` (`USER user` dans le Dockerfile amont) |
| Volume | `/Volume1/DockerAppData/watchstate/config` → `/config` |

Les digests de manifeste sont ceux de l'index OCI du tag `v1.11.1`, relevés le 2026-12-09 sur `registry-1.docker.io`. Le détail est dans `image-lock.json`. Chaque `docker-compose.yml` épingle `docker.io/arabcoders/watchstate:v1.11.1@sha256:…` avec le manifeste de son architecture.

## Port et permissions

| Permission | Justification |
|---|---|
| Réseau : port hôte 18080, protocole HTTP | Interface web et API. Plage recommandée 8000-19999. Hors ports réservés TOS (22, 80, 443, 445, 3306, 5050, 5432, 6379, 8181, 8443). |
| Fichiers : `/Volume1/DockerAppData/watchstate/config` | Données persistantes (base SQLite, journaux, cache Redis, configuration). Inscriptible par l'uid 1000. |
| Utilisateur TOS : `watchstate` | Compte plateforme déclaré dans `config.ini`. Distinct de l'uid du conteneur. |
| Utilisateur conteneur : `1000:1000` | Uid numérique du `USER` de l'image. |
| Dossier partagé : aucun | Les applications Docker ne participent pas aux dossiers partagés TNAS. |
| Mémoire / CPU | Limite 2 Go et 2 CPU. L'image embarque PHP, Redis et FFmpeg. |

Redis écoute uniquement `127.0.0.1:6379` **dans** le conteneur. Le port 6379 n'est pas publié sur l'hôte.

## Structure

```
LICENSE
image-lock.json
Makefile
scripts/build.sh
scripts/prepare-data.sh
scripts/selftest.sh
scripts/test-local.sh
package/templates/docker-compose.yml.tpl
package/common/config.ini
package/common/watchstate.lang
package/common/watchstate.svg
package/x86_64/          # quatre fichiers du paquet x86_64
package/aarch64/         # quatre fichiers du paquet aarch64
dist/watchstate_x86_64.tar.gz
dist/watchstate_aarch64.tar.gz
dist/SHA256SUMS
```

Chaque archive `.tar.gz` contient exactement, à la racine, `config.ini`, `watchstate.lang`, `watchstate.svg` et `docker-compose.yml` (chapitre 9.2). Format d'archive GNU, fichiers en `0640`, propriétaire root, fins de ligne LF, UTF-8 sans BOM.

`make build` régénère les deux arbres d'architecture et les archives à partir de `package/common`, du modèle Compose et de `image-lock.json`.

## Choix techniques

- Deux paquets, un par plateforme (`platform` = `x86_64` ou `aarch64`). `compose_project` et `container_name` valent `watchstate`.
- `application_type` = `docker`, `exec` = true, `open_path` = true, `path` = `http://${ip}:18080`.
- `depend` contient `DockerEngine`. `relation` contient aussi `docker` et `DockerEngine` : l'outil v1.0.3-beta l'exige (contrôle C25), alors que le chapitre 9.2.1 place la dépendance dans `depend`. Les deux champs sont donc renseignés.
- `user` du `config.ini` est le nom de compte TOS `watchstate`. `user` du compose est l'uid numérique `"1000:1000"`.
- `low_version` vaut `7.0` (forme numérique du chapitre 8.4.2).
- Catégories : `Backup_Sync`, puis `Utilities`.
- `security_opt: no-new-privileges:true`. Aucun `privileged`, aucun `network_mode: host`, aucun montage de `docker.sock`, aucun `cap_add`.
- Persistance par bind mount absolu, comme le modèle Docker du guide : `/Volume1/DockerAppData/watchstate/config:/config`. Aucun commentaire à l'intérieur des séquences `volumes` et `ports`.
- Santé : `curl` vers `http://127.0.0.1:8080/v1/api/system/healthcheck`, le contrôle déjà défini dans l'image.
- Fuseau : aucune variable `TZ`. Le chapitre 9 laisse le NAS fournir le fuseau ; le compose n'impose pas de valeur.
- Journaux Docker : `json-file`, 10 Mo, 3 fichiers. Les secrets ne sont pas écrits dans le compose.
- L'icône SVG est originale (fond transparent, `viewBox="0 0 512 512"`, 774 octets). Elle ne reprend pas les marques Plex, Jellyfin, Emby ou TerraMaster.
- `watchstate.lang` couvre les 26 langues du chapitre 8.5.1. `name`, `auth` et `descript` sont renseignés partout.
- TOS 7 ne met pas à jour une application Docker sur place (chapitre 9.6.2). Une réinstallation conserve `/Volume1/DockerAppData/watchstate/` tant que l'utilisateur ne coche pas la suppression des données (`clean=false` par défaut, chapitre 9.6.4). Aucun script du dépôt ne supprime ces données.

## Données et secrets

`scripts/prepare-data.sh` crée l'arborescence sous `/Volume1/DockerAppData/watchstate/config`, donne le répertoire à l'uid **1000**, puis, seulement s'ils sont absents, écrit dans `config/config/.env` (mode `0600`) :

- `WS_API_KEY` (32 caractères hexadécimaux)
- `WS_SYSTEM_SECRET` (64 caractères hexadécimaux, minimum exigé par WatchState : 32)

Le script ne réécrit pas une clé déjà présente et n'affiche pas les valeurs. Le mot de passe administrateur n'est pas généré ici : au premier accès, WatchState demande de créer le compte dans l'interface (comportement amont). Si le script n'est pas lancé, l'application génère elle-même la clé API et le secret de signature au premier démarrage, à condition que `/config` soit inscriptible par l'uid 1000. Sinon le conteneur s'arrête.

Sur TOS, la plateforme réattribue les répertoires montés à l'utilisateur du conteneur pendant l'installation (chapitre 9.6.1). Le script reste utile avant le premier démarrage, et pour un essai local.

## Fichiers créés au runtime

Chemins sous `/Volume1/DockerAppData/watchstate/config` (monté sur `/config`).

| Chemin | Rôle | Créé | Conservation |
|---|---|---|---|
| `config/.env` | Clé API et secret de signature | Installation ou premier démarrage | Conservé à l'arrêt et à la désinstallation sans suppression des données. Mode 0600. |
| `config/servers.yaml` | Serveurs Plex, Jellyfin, Emby | À l'usage | Conservé |
| `db/watchstate_v02.db` | Base SQLite | Premier démarrage | Conservé |
| `logs/` | Journaux applicatifs | Premier démarrage | Conservé, rotation gérée par l'application |
| `cache/` | Cache Redis (RDB/AOF) | Premier démarrage | Régénérable |
| `backup/` | Sauvegardes d'état | Tâches internes | Conservé, rétention gérée par WatchState |
| `webhooks/`, `queue/`, `profiler/`, `debug/`, `media-health/`, `caddy/` | Files, profils, état du serveur HTTP | À l'usage | `caddy/` et les files sont régénérables ; le reste suit l'application |

## Construction et contrôle

```bash
make build      # archives dist/*.tar.gz
make prepare    # répertoire de données et secrets
make selftest   # TOSAppSelfTestingTool v1.0.3-beta sur les deux archives
make test       # démarrage local de l'image x86_64
make test-arm   # image aarch64 (QEMU)
```

## Résultats des tests

Outil officiel, les deux archives, le 2026-12-09 : **check passed**, 0 avertissement. Rapport de l'outil : intégrité C01, F21, F03, F20 ; conformité C02, C10 à C18, C23, C25 à C28, L01, L03, D10 à D17. Version de l'outil : `1.0.3`.

Essai local du compose **x86_64** (Docker 29.1.3, image déjà tirée par son digest) :

- `docker compose config -q` réussi (`version: "3.8"` produit un avertissement Compose v2 ; la clé reste, le chapitre 9 la demande).
- Conteneur sain. `id` = `uid=1000(user) gid=1000(user)`.
- `privileged=false`, réseau bridge `watchstate_default`.
- `GET http://127.0.0.1:18080/v1/api/system/healthcheck` → **200** `{"status":"ok","message":"System is healthy"}`.
- `GET /` → **200**.
- Écriture de `/config` par l'uid 1000, fichier toujours présent après `compose down` (sans `-v`) puis nouveau démarrage, santé et HTTP 200 de nouveau.

Essai **aarch64** via QEMU/binfmt sur le même hôte x86_64 :

- Image tirée par le digest arm64. `docker image inspect` : `Arch=arm64`, `User=user`.
- `docker run --platform linux/arm64 --entrypoint id` : `uid=1000(user)` et `uname -m` = `aarch64`.
- Le compose du paquet, sans modification, ne devient pas sain sous QEMU : Redis 8.0.2 (binaire arm64) exécute son test `ARM64-COW-BUG` et quitte. Le noyau hôte est `6.18.67`, qui contient le correctif noyau historique ; le test est un faux positif de l'émulation utilisateur QEMU.
- Avec un `redis.conf` de test seulement (directive `ignore-warnings ARM64-COW-BUG`, absent du paquet), le même binaire arm64 passe à l'état sain et répond **HTTP 200** sur le contrôle de santé, toujours en `uid=1000`.
- L'installation `-i` de l'outil n'a pas été lancée : elle exige un appareil TOS.

## SHA256 des archives

```
466ada2a91ee9ef2187599d249edee88e66b79a4a06c9692760bd0ff87ca998e  watchstate_x86_64.tar.gz
9c5434489a42f806f4363c8e95df984d77816a3bbe90efc32b658ef9d353167a  watchstate_aarch64.tar.gz
```

La même empreinte est dans `dist/SHA256SUMS`. Le chapitre 16.3.2 rappelle que la plateforme recalcule le SHA-256 à la soumission : ce fichier est une commodité locale.

## Checklist du chapitre 16

### 16.1 Validation automatique et métadonnées

- [x] JSON valide, sans commentaire, sans virgule finale, sans apostrophes simples (`python3 -m json.tool`).
- [x] Champs exigés présents et non vides : `id`, `icon`, `publisher`, `exec`, `version`, `help`, `category`, `platform`, `application_type`, `user`.
- [x] `low_version` renseigné (`7.0`), bien qu'optionnel.
- [x] `type` absent. `open_path` vaut `true`. Les deux ne coexistent pas (rejet `tool-C23` évité).
- [x] `path` = `http://${ip}:18080`. Pas d'adresse IP ni de domaine en dur.
- [x] `platform` de chaque archive égal à l'architecture du paquet (`x86_64` ou `aarch64`).
- [x] `id` = `watchstate`. Ne commence pas par `tos`.
- [x] 26 sections de langue, dans l'ordre du chapitre 8.5.1.
- [x] `name`, `auth` et `descript` non vides dans chaque section. `release_note` et `important` renseignés.
- [x] `watchstate.lang` en UTF-8 sans BOM, fins de ligne LF.
- [x] Icône SVG, `viewBox` présent, fond transparent, 774 octets (seuil 50 Ko).
- [x] `icon` = `/images/icons/watchstate.svg`. Le fichier livré s'appelle `watchstate.svg`, comme le chapitre 9.2.
- [x] Archive limitée aux quatre fichiers requis. Pas de binaire dans le paquet.
- [x] Identité lue depuis `config.ini`, pas depuis le nom de fichier. Noms recommandés : `watchstate_x86_64.tar.gz` et `watchstate_aarch64.tar.gz`.
- [x] `docker compose config -q` réussi sur les deux fichiers.
- [x] Aucun volume nommé. Pas de déclaration `volumes` de premier niveau à oublier.
- [x] `x-app-meta.web.port` = 18080, qui est le port hôte publié. `protocol` = `http`. `x-app-meta` est en fin de fichier.
- [x] `exec` = true.
- [x] `user: "1000:1000"` sur le service.
- [x] `depend` contient `DockerEngine`.
- [x] Version `1.11.1`, numérique, alignée sur le tag d'image.
- [x] SHA-256 local calculé. La plateforme régénère la référence à la soumission.

### 16.2 Revue manuelle

- [x] **Configuration.** JSON, 26 langues, icône SVG, champs exigés, `open_path`, pas de préfixe `tos`. Pas d'unité systemd ni de nginx : application Docker en mode port.
- [x] **Fonction.** Démarrage, santé, HTTP 200, écriture du volume et conservation des données après arrêt vérifiés en x86_64. Les deux architectures sont empaquetées. L'essai `-i` sur TOS reste à faire sur un appareil.
- [x] **Sécurité.** Pas de secret en dur, uid non root, pas de mode privilégié, pas de `network_mode: host`, pas de `docker.sock`, pas de `cap_add`. Image Docker Hub épinglée. Le script de préparation n'affiche pas les secrets. `.env` en 0600.
- [x] **Conformité.** Description alignée sur la synchro d'état de lecture. Licence MIT de l'amont déclarée. Icône originale. Le dépôt amont WatchState est public. **Ce dépôt de paquet est encore privé** : le chapitre 15.2 demande un dépôt public au moment de la soumission.

### 16.4 Motifs de rejet immédiat

- [x] Le processus ne tourne pas en root (`uid=1000`).
- [x] Pas de `--privileged`.
- [x] Pas de `network_mode: host`.
- [x] Pas de code malveillant ajouté. Le paquet ne contient que la métadonnée et le compose.
- [x] L'unicité de l'id `watchstate` sur l'App Center n'est pas vérifiable depuis ici. À confirmer avant création de la fiche.
- [x] Pas de paquet deb de données, donc pas de binaire interdit dans un data package.
- [x] Empreintes SHA-256 calculées sur les archives construites ici.
- [x] Aucune langue avec `name`, `auth` ou `descript` vide.
- [x] `config.ini` sans apostrophes simples ni commentaire.
- [x] `platform` cohérent avec l'archive.

### 16.5 Motifs fréquents qui concernent ce paquet

- [x] JSON et champs : contrôlés.
- [x] Langues : 26 sections complètes.
- [x] Image Docker Hub, tag précis, digest par architecture. Pas de ghcr.io (le README amont cite ghcr ; le paquet utilise Docker Hub).
- [x] Dépôt de paquet : privé pour l'instant, voir la liste des décisions.
- [x] La description parle de synchronisation d'état, pas d'un lecteur multimédia.
- [x] Icône SVG et chemin `icon` cohérents.
- [x] Port 18080 libre des ports réservés, donnée montée.
- [x] Scripts shell en LF.
- [x] Pas de mode privilégié, pas de réseau hôte.
- [x] Architecture du `config.ini` = architecture de l'archive.

### 16.3 Ce qui n'a pas été fait

- [ ] Soumission sur la Developer Platform, revue initiale, ou publication. Volontairement hors périmètre.

## Décisions appliquées

- **Éditeur.** `publisher` et `auth` restent `Venel` dans les 26 langues.
- **Dépôt du paquet.** Nom `tos-watchstate`, URL https://github.com/v3nel/tos-watchstate. `help` et `official` pointent vers ce dépôt. Les liens vers le logiciel amont (code et image Docker Hub `arabcoders/watchstate`) ne changent pas.
- **Fuseau.** Aucune variable `TZ` dans le compose ni dans le modèle. Le NAS décide.

## Points encore ouverts avant soumission

1. **Identifiant.** `watchstate` est la valeur proposée. Il est définitif après création de la fiche, et un doublon sur l'App Center serait rejeté.
2. **Secrets.** Clé API et secret de signature générés à la préparation. Compte web créé dans l'interface au premier accès. Décider s'il faut au contraire précréer un administrateur.
3. **Port 18080.** Confirmer qu'il est libre sur le TNAS cible.
4. **Catégories.** `Backup_Sync` et `Utilities`.
5. **Mémoire.** Plafond 2 Go.
6. **Mobile.** `allow_open_in_mobile` = false.
7. **Publication.** Le chapitre 15.2 exige un dépôt public et des archives en assets de release. La publication se fait de notre côté ; ce brouillon n'a pas été rendu public.
8. **Appareil TOS.** Lancer `TOSAppSelfTestingTool -i` sur un NAS, pour x86_64 et aarch64. Sous QEMU, Redis arm64 s'arrête sur `ARM64-COW-BUG` ; ce garde-fou n'a pas été désactivé dans le paquet.
9. **`relation`.** Le champ contient `docker` pour l'outil d'autotest. La spec place la dépendance dans `depend`.
10. **Image communautaire.** `arabcoders/watchstate` est l'image amont sur Docker Hub. Le chapitre 9.4 classe les images communautaires après les images officielles et les éditeurs vérifiés. Un relecteur peut la discuter.
11. **Compte développeur TerraMaster**, au moment de la soumission.

## Licence

Le packaging de ce dépôt est sous licence MIT, copyright Venel : voir `LICENSE`. WatchState lui-même reste sous la licence MIT de son auteur : <https://github.com/arabcoders/watchstate>. Ce paquet ne redistribue pas le code source. Il référence l'image Docker Hub. L'icône de ce paquet est originale.
