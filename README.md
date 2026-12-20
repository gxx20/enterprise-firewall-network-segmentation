# Enterprise Firewall and Network Segmentation

Déploiement d'une infrastructure réseau segmentée sous VMware Workstation Pro avec un pare-feu pfSense, un réseau interne et un serveur web isolé dans une DMZ.

Ce projet personnel a été réalisé dans le cadre de mon Master 2 Ingénierie des Réseaux et des Systèmes (IRS) à l'Université Paris-Saclay.

## Présentation

Comment permettre aux utilisateurs d'une entreprise de consulter un serveur web tout en protégeant le réseau interne en cas de compromission de ce serveur ?

Pour répondre à cette problématique, j'ai conçu une infrastructure virtualisée composée de trois zones réseau distinctes. Le pare-feu pfSense centralise le routage, le filtrage des communications et la traduction d'adresses.

J'ai ensuite vérifié les règles de sécurité à partir de tests de connectivité, de captures de paquets et d'une analyse des journaux du pare-feu.

## Technologies utilisées

| Technologie | Utilisation |
|---|---|
| pfSense CE 2.9.2 | Pare-feu, routage, NAT, DHCP et DNS |
| VMware Workstation Pro | Virtualisation et isolation réseau |
| Ubuntu Server 24.04 LTS | Hébergement du serveur web |
| Ubuntu Desktop 24.04 LTS | Poste utilisateur |
| Nginx 1.24.0 | Service HTTP |
| tcpdump | Capture et analyse des paquets |
| Bash | Automatisation des tests de connectivité |
| PowerShell | Vérification des accès depuis le WAN simulé |

## Architecture réseau

```mermaid
flowchart TD
    INTERNET((Internet))
    WAN["WAN - VMware NAT<br/>192.168.85.0/24"]
    HOST["Windows Host<br/>192.168.85.1"]
    FW["FW01 - pfSense<br/>Firewall - Routing - NAT<br/>DHCP - DNS"]
    LAN["LAN - VMnet3<br/>192.168.10.0/24"]
    DMZ["DMZ - VMnet4<br/>192.168.20.0/24"]
    CLIENT["CLIENT01-LAN<br/>Ubuntu Desktop<br/>192.168.10.100"]
    WEB["WEB01<br/>Ubuntu Server - Nginx<br/>192.168.20.10"]

    INTERNET --- WAN
    HOST --- WAN
    WAN --- FW
    FW --- LAN
    FW --- DMZ
    LAN --- CLIENT
    DMZ --- WEB

    classDef firewall fill:#9f3030,color:#fff,stroke:#722222
    classDef internal fill:#175b94,color:#fff,stroke:#123f65
    classDef dmz fill:#ad5800,color:#fff,stroke:#854400
    classDef external fill:#374151,color:#fff,stroke:#1f2937

    class FW firewall
    class LAN,CLIENT internal
    class DMZ,WEB dmz
    class WAN,HOST,INTERNET external
```

Les réseaux LAN et DMZ sont isolés au niveau de VMware. Toute communication entre ces deux segments passe par pfSense.

Le réseau WAN utilise le service NAT de VMware. La machine Windows hébergeant le laboratoire sert de poste externe pour les tests entrants.

### Plan d'adressage

| Équipement | Interface | Adresse IPv4 | Zone |
|---|---|---|---|
| FW01 | em0 | 192.168.85.132/24 | WAN |
| FW01 | em1 | 192.168.10.1/24 | LAN |
| FW01 | em2 | 192.168.20.1/24 | DMZ |
| CLIENT01-LAN | ens33 | 192.168.10.100/24 | LAN |
| WEB01 | ens33 | 192.168.20.10/24 | DMZ |

[Consulter le plan d'adressage complet](configs/network-plan.md)

## Politique de sécurité

La configuration repose sur le principe du moindre privilège. Les règles générales autorisant toutes les communications depuis le LAN ont été désactivées après la mise en place des autorisations nécessaires.

### Principales règles de filtrage

| Source | Destination | Service | Décision |
|---|---|---|---|
| LAN | WEB01 | HTTP | Autorisé |
| LAN | WEB01 | SSH | Bloqué |
| LAN | DMZ | Autres communications | Bloqué |
| LAN | pfSense | DNS | Autorisé |
| LAN | Internet | HTTP et HTTPS | Autorisé |
| WEB01 | LAN | Toutes les communications initiées | Bloqué |
| WEB01 | pfSense | DNS | Autorisé |
| WEB01 | Internet | HTTP et HTTPS | Autorisé |
| WAN | Interface WAN de pfSense | HTTP, HTTPS et SSH | Bloqué |

Les autorisations web sortantes utilisent un alias regroupant les ports TCP 80 et 443. Un second alias rassemble les plages d'adresses privées définies par la RFC 1918.

Le suivi d'état permet aux serveurs de répondre aux connexions autorisées sans ouvrir de nouvelles communications dans le sens inverse.

### Configuration du pare-feu

![Règles de filtrage de la DMZ](images/screenshots/08-dmz-firewall-rules.png)

[Consulter la politique de sécurité et la matrice des flux](docs/firewall-rules.md)

## Validation expérimentale

Quinze contrôles ont été documentés au cours du déploiement. Ils couvrent le fonctionnement des services, la segmentation réseau, la résolution DNS et les restrictions d'accès.

### Résultats principaux

| Test | Résultat observé |
|---|---|
| Accès HTTP du LAN vers WEB01 | HTTP 200 OK |
| Accès SSH du LAN vers WEB01 | Connexion bloquée |
| Requête ICMP de la DMZ vers le LAN | Blocage confirmé dans les journaux |
| Accès HTTPS sortant depuis WEB01 | HTTP 200 OK |
| Résolution DNS depuis le LAN | Fonctionnelle |
| Connexions entrantes WAN sur les ports 22, 80 et 443 | Blocage confirmé dans les journaux |
| Traduction d'adresses | Correspondance observée dans la table d'états |
| Établissement d'une connexion TCP | SYN, SYN-ACK et ACK observés |

### Vérification de la segmentation

Le service SSH était actif sur WEB01 pendant les tests. La comparaison entre les ports en écoute sur le serveur et les événements enregistrés par pfSense a permis de confirmer que le blocage provenait du pare-feu.

![Tests de segmentation LAN et DMZ](images/screenshots/11-lan-dmz-segmentation-tests.png)

### Analyse des journaux

Les journaux permettent d'identifier les communications refusées, les interfaces concernées et les règles responsables du blocage.

![Journaux du pare-feu](images/screenshots/12-firewall-blocked-traffic.png)

[Consulter les résultats détaillés des tests](docs/validation.md)

## Reproduction du laboratoire

### Prérequis

- VMware Workstation Pro.
- Une image d'installation de pfSense CE.
- Ubuntu Server et Ubuntu Desktop 24.04 LTS.
- Une machine hôte disposant de ressources suffisantes pour exécuter les trois machines virtuelles.

Les machines virtuelles utilisent au total 7 Go de mémoire vive et 70 Go de capacité disque virtuelle configurée.

### Étapes de déploiement

1. Créer les réseaux virtuels WAN, LAN et DMZ.
2. Installer pfSense avec trois interfaces réseau.
3. Configurer les interfaces, le routage, le DHCP et le DNS.
4. Déployer le poste utilisateur et le serveur Ubuntu.
5. Installer Nginx sur WEB01.
6. Créer les alias et les règles de filtrage.
7. Vérifier les communications autorisées et interdites.
8. Analyser les journaux, les états NAT et les captures TCP.

Les paramètres réseau et les règles nécessaires à la reproduction du laboratoire sont détaillés dans la documentation technique.

## Automatisation des tests

Le script Bash suivant permet de répéter six contrôles de connectivité depuis le poste CLIENT01-LAN.

```bash
bash scripts/test-connectivity.sh
```

Il utilise `curl`, `netcat`, `ping`, `getent` et `timeout`.

Les résultats sont répartis en trois catégories.

| Résultat | Signification |
|---|---|
| PASS | Comportement attendu observé |
| FAIL | Comportement inattendu ou erreur d'exécution |
| REVIEW | Vérification complémentaire dans les journaux nécessaire |

Les résultats expérimentaux présentés dans ce dépôt proviennent des tests manuels. Le script est fourni pour faciliter leur reproduction et reste à valider dans le laboratoire.

## Documentation technique

| Document | Contenu |
|---|---|
| [Architecture réseau](docs/architecture.md) | Infrastructure virtuelle et choix d'architecture |
| [Plan d'adressage](configs/network-plan.md) | Sous-réseaux, interfaces et paramètres DHCP |
| [Politique de sécurité](docs/firewall-rules.md) | Règles pfSense, matrice des flux et NAT |
| [Validation expérimentale](docs/validation.md) | Commandes, résultats et analyse des tests |
| [Script de connectivité](scripts/test-connectivity.sh) | Automatisation des contrôles réseau |
| [Captures techniques](images/screenshots/) | Preuves des configurations et des résultats |

## Sécurité du dépôt

La configuration pfSense a été sauvegardée sous forme chiffrée et conservée séparément.

Les sauvegardes du pare-feu, les disques virtuels, les clés privées et les fichiers d'installation sont exclus du dépôt.

## Limites du projet

Le laboratoire utilise une seule instance de pfSense et un WAN simulé. Les tests entrants ont été effectués depuis le réseau VMware.

La haute disponibilité, la publication de services sur Internet et la supervision centralisée ne font pas partie du périmètre actuel.

## Auteur

**Xuxin GUO**

Master 2 Ingénierie des Réseaux et des Systèmes
Université Paris-Saclay

[GitHub](https://github.com/gxx20) | [LinkedIn](https://www.linkedin.com/in/xuxin-guo-9834211a4/)
