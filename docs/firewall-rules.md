# Politique de sécurité et règles de filtrage

## Objectifs de sécurité

La politique de filtrage repose sur la séparation des zones de confiance et sur le principe du moindre privilège.

Les règles appliquées doivent permettre de :

- Protéger le réseau interne contre les connexions provenant de la DMZ.
- Limiter les communications entre le LAN et le serveur web.
- Contrôler les accès sortants vers Internet.
- Empêcher les connexions entrantes non autorisées depuis le WAN.
- Conserver une trace des tentatives de connexion bloquées.

Les règles sont définies sur les interfaces par lesquelles les paquets entrent dans le pare-feu.

## 1. Alias de filtrage

Deux alias ont été créés afin de centraliser les adresses réseau et les ports utilisés dans les règles.

### PRIVATE_NETWORKS

Cet alias regroupe les trois plages d'adresses IPv4 privées définies par la RFC 1918.

| Réseau | Masque |
|---|---|
| 10.0.0.0/8 | 255.0.0.0 |
| 172.16.0.0/12 | 255.240.0.0 |
| 192.168.0.0/16 | 255.255.0.0 |

Il permet notamment de restreindre les communications initiées depuis la DMZ vers les réseaux privés.

### WEB_PORTS

| Service | Port | Protocole utilisé |
|---|---:|---|
| HTTP | 80 | TCP |
| HTTPS | 443 | TCP |

Cet alias est utilisé pour les accès web sortants du LAN et du serveur WEB01.

## 2. Règles de l'interface LAN

Les règles suivantes sont présentées dans leur ordre d'évaluation.

| Ordre | Action | Source | Destination | Protocole | Port |
|---|---|---|---|---|---|
| 1 | Pass | Any | LAN address | TCP | 80, 443 |
| 2 | Pass | LAN subnets | !PRIVATE_NETWORKS | TCP IPv4 | WEB_PORTS |
| 3 | Pass | LAN subnets | LAN address | TCP/UDP IPv4 | 53 |
| 4 | Pass | LAN subnets | 192.168.20.10 | TCP IPv4 | 80 |
| 5 | Block + Log | LAN subnets | DMZ subnets | IPv4/IPv6 | Any |

### Accès à l'administration

La règle automatique Anti-Lockout est conservée afin de maintenir l'accès à l'interface d'administration de pfSense depuis le LAN.

Dans ce laboratoire, cet accès reste disponible aux postes du LAN. Une restriction à un poste d'administration dédié constituerait une amélioration supplémentaire.

### Accès aux services web externes

Les clients du LAN peuvent établir des connexions TCP sur les ports 80 et 443 vers les destinations IPv4 situées en dehors des plages privées de l'alias PRIVATE_NETWORKS.

Le symbole `!` indique une inversion de correspondance.

### Résolution DNS

Les requêtes DNS classiques sont autorisées vers l'adresse LAN de pfSense sur le port 53, en TCP et UDP.

### Accès au serveur de la DMZ

Le serveur WEB01 est accessible depuis le LAN uniquement en HTTP sur le port TCP 80.

La règle suivante bloque et journalise les autres communications du LAN vers la DMZ, notamment les connexions SSH et les requêtes ICMP.

### Suppression des autorisations générales

Les deux règles permissives installées par défaut ont été désactivées.

| Règle | État |
|---|---|
| Default allow LAN to any rule | Désactivée |
| Default allow LAN IPv6 to any rule | Désactivée |

Les nouvelles connexions qui ne correspondent à aucune autorisation sont soumises au refus par défaut de pfSense, sous réserve des règles automatiques du système.

## 3. Règles de l'interface DMZ

| Ordre | Action | Source | Destination | Protocole | Port |
|---|---|---|---|---|---|
| 1 | Block + Log | DMZ subnets | LAN subnets | IPv4 | Any |
| 2 | Pass | 192.168.20.10 | DMZ address | TCP/UDP IPv4 | 53 |
| 3 | Block + Log | DMZ subnets | PRIVATE_NETWORKS | IPv4 | Any |
| 4 | Pass | 192.168.20.10 | Any | TCP IPv4 | WEB_PORTS |
| 5 | Block + Log | Any | Any | IPv4/IPv6 | Any |

### Protection du LAN

La première règle empêche les machines de la DMZ d'initier des connexions IPv4 vers le réseau interne.

Ce blocage réduit les possibilités de déplacement latéral en cas de compromission du serveur web.

### Exception DNS

WEB01 utilise le résolveur DNS de pfSense à l'adresse 192.168.20.1.

Cette autorisation précède le blocage des réseaux privés, car l'adresse de l'interface DMZ appartient elle-même à une plage RFC 1918.

### Restriction des communications sortantes

Les communications vers les réseaux privés sont bloquées avant l'autorisation des accès HTTP et HTTPS.

WEB01 peut ainsi télécharger des paquets et accéder aux dépôts logiciels externes, tout en restant soumis aux restrictions inter-réseaux.

### Refus explicite

La dernière règle bloque et journalise les communications restantes en IPv4 et IPv6.

Les journaux permettent notamment d'identifier les tentatives de connexion vers des services non autorisés.

## 4. Règles de l'interface WAN

Aucune règle personnalisée n'autorise les nouvelles connexions entrantes depuis le WAN.

Aucune redirection de port vers WEB01 n'a été configurée.

La politique Default Deny de pfSense assure le filtrage des connexions entrantes non sollicitées.

Les tests ont été réalisés depuis la machine Windows connectée au réseau VMnet8, à destination de l'adresse WAN du pare-feu.

## 5. Matrice des flux réseau

La matrice présente les décisions attendues pour les nouvelles connexions dans la configuration finale du laboratoire.

| Source | Destination | Service | Port | Décision |
|---|---|---|---|---|
| LAN | FW01 LAN | Administration web | TCP 80/443 | Autorisé |
| LAN | FW01 LAN | DNS | TCP/UDP 53 | Autorisé |
| LAN | WEB01 | HTTP | TCP 80 | Autorisé |
| LAN | WEB01 | HTTPS | TCP 443 | Bloqué |
| LAN | WEB01 | SSH | TCP 22 | Bloqué |
| LAN | WEB01 | ICMP | - | Bloqué |
| LAN | Internet | HTTP | TCP 80 | Autorisé |
| LAN | Internet | HTTPS | TCP 443 | Autorisé |
| LAN | Internet | DNS direct | TCP/UDP 53 | Bloqué |
| LAN | Internet | ICMP | - | Bloqué |
| WEB01 | FW01 DMZ | DNS | TCP/UDP 53 | Autorisé |
| WEB01 | LAN | Tous | Tous | Bloqué |
| WEB01 | Réseaux privés hors exception DNS | Tous | Tous | Bloqué |
| WEB01 | Internet | HTTP | TCP 80 | Autorisé |
| WEB01 | Internet | HTTPS | TCP 443 | Autorisé |
| WEB01 | Internet | ICMP | - | Bloqué |
| WEB01 | Internet | NTP | UDP 123 | Bloqué |
| WAN | FW01 WAN | HTTP | TCP 80 | Bloqué |
| WAN | FW01 WAN | HTTPS | TCP 443 | Bloqué |
| WAN | FW01 WAN | SSH | TCP 22 | Bloqué |
| WAN | FW01 WAN | ICMP | - | Bloqué |

La matrice décrit la politique de filtrage. Les résultats des tests effectivement réalisés sont présentés séparément dans la documentation de validation.

Les autorisations web vers Internet concernent IPv4. L'exclusion des plages RFC 1918 ne couvre pas toutes les plages d'adresses spéciales.

## 6. Traduction d'adresses et suivi des connexions

Le mécanisme Outbound NAT traduit les adresses sources des machines internes lors de leurs communications vers le WAN.

Une connexion HTTPS observée dans la table d'états de pfSense illustre cette traduction.

| Paramètre | Valeur observée |
|---|---|
| Adresse source initiale | 192.168.20.10 |
| Port source initial | 43208 |
| Adresse source traduite | 192.168.85.132 |
| Port source traduit | 12535 |
| Destination | 185.125.190.29 |
| Port de destination | 443 |
| Protocole | TCP |
| État observé | TIME_WAIT |

La modification du port source illustre le fonctionnement du PAT (Port Address Translation).

La table d'états permet au pare-feu d'associer les réponses reçues sur son interface WAN à la connexion initiée par WEB01.

Le réseau NAT de VMware effectue ensuite une seconde traduction pour fournir l'accès à Internet.

## 7. Journalisation et traçabilité

La journalisation a été activée sur les règles de blocage personnalisées afin d'identifier les flux refusés.

Les événements sont consultables depuis le menu `Status > System Logs > Firewall` de pfSense.

Les informations utilisées pour l'analyse comprennent :

- La date et l'heure de l'événement.
- L'interface réseau concernée.
- La règle ayant provoqué le blocage.
- Les adresses IP source et destination.
- Les ports source et destination.
- Le protocole utilisé.

Le rapprochement de ces événements avec les tests de connectivité permet de distinguer un refus du pare-feu d'une indisponibilité du service cible.

## 8. Limites et améliorations possibles

La politique de filtrage répond aux objectifs du laboratoire. Plusieurs améliorations seraient envisageables dans un environnement de production.

- Réserver l'administration du pare-feu à un réseau de gestion dédié.
- Configurer HTTPS sur le serveur web avec un certificat adapté.
- Autoriser la synchronisation NTP vers une source de temps de confiance.
- Centraliser les journaux sur un serveur distant.
- Contrôler les destinations web au niveau applicatif lorsque cela est nécessaire.

## Documentation associée

- [Architecture réseau](architecture.md)
- [Plan d'adressage IP](../configs/network-plan.md)

## 9. Configuration observée dans pfSense

### Règles de la DMZ

La configuration ci-dessous montre l'ordre des règles de filtrage, notamment l'exception DNS et le blocage des réseaux privés avant l'autorisation des accès web sortants.

![Règles de filtrage DMZ](../images/screenshots/08-dmz-firewall-rules.png)

### Durcissement du LAN

Les règles générales IPv4 et IPv6 sont désactivées. Les autorisations restantes correspondent aux services nécessaires au poste utilisateur.

![Politique de filtrage LAN](../images/screenshots/18-lan-least-privilege.png)

### Journalisation des communications bloquées

Les journaux permettent d'identifier les communications refusées entre les différentes zones réseau.

![Journaux des flux bloqués](../images/screenshots/12-firewall-blocked-traffic.png)

### Table d'états et traduction d'adresses

Les entrées associées aux interfaces DMZ et WAN permettent de suivre la traduction des connexions sortantes de WEB01.

![Table des états NAT](../images/screenshots/13-nat-state-table.png)
