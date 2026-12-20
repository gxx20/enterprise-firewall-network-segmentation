# Plan d'adressage IP

## Réseaux virtuels

L'infrastructure utilise trois sous-réseaux IPv4 distincts. Chaque zone dispose de son propre réseau virtuel VMware et d'une interface dédiée sur pfSense.

| Zone | Réseau VMware | Sous-réseau IPv4 | Attribution |
|---|---|---|---|
| WAN | VMnet8 | 192.168.85.0/24 | DHCP VMware |
| LAN | VMnet3 | 192.168.10.0/24 | DHCP pfSense |
| DMZ | VMnet4 | 192.168.20.0/24 | Statique |

## Interfaces du pare-feu

| Interface | Périphérique | Adresse IPv4 | Configuration |
|---|---|---|---|
| WAN | em0 | 192.168.85.132/24 | DHCP |
| LAN | em1 | 192.168.10.1/24 | Statique |
| DMZ | em2 | 192.168.20.1/24 | Statique |

## Configuration des machines

| Machine | Adresse IPv4 | Passerelle | Serveur DNS |
|---|---|---|---|
| CLIENT01-LAN | 192.168.10.100/24 | 192.168.10.1 | 192.168.10.1 |
| WEB01 | 192.168.20.10/24 | 192.168.20.1 | 192.168.20.1 |

## Configuration DHCP du LAN

| Paramètre | Valeur |
|---|---|
| Serveur DHCP | pfSense |
| Adresse réseau | 192.168.10.0 |
| Masque | 255.255.255.0 |
| Première adresse distribuée | 192.168.10.100 |
| Dernière adresse distribuée | 192.168.10.199 |
| Nombre d'adresses disponibles | 100 |
| Passerelle par défaut | 192.168.10.1 |
| Résolveur DNS | 192.168.10.1 |
| Adresse de diffusion | 192.168.10.255 |

Le service DHCP de VMware est désactivé sur VMnet3 afin que pfSense assure seul la distribution des paramètres réseau aux clients du LAN.

## Configuration de la DMZ

| Paramètre | Valeur |
|---|---|
| Adresse réseau | 192.168.20.0/24 |
| Passerelle | 192.168.20.1 |
| Serveur web | 192.168.20.10 |
| Résolveur DNS | 192.168.20.1 |
| Service DHCP | Désactivé |
| Adresse de diffusion | 192.168.20.255 |

WEB01 conserve une adresse statique, car plusieurs règles de filtrage utilisent directement cette adresse pour identifier le serveur.

## Configuration du WAN

| Paramètre | Valeur |
|---|---|
| Réseau | 192.168.85.0/24 |
| Passerelle NAT VMware | 192.168.85.2 |
| Adaptateur Windows VMnet8 | 192.168.85.1 |
| Interface WAN de pfSense | 192.168.85.132 |
| Attribution | DHCP |

## Services réseau

| Service | Protocole | Port | Équipement |
|---|---|---|---|
| Administration pfSense | TCP | 443 | FW01 |
| DNS | TCP/UDP | 53 | FW01 |
| DHCP | UDP | 67/68 | FW01 et clients LAN |
| HTTP | TCP | 80 | WEB01 |
| SSH | TCP | 22 | WEB01 |

Le service SSH est actif sur WEB01. Son accès depuis le LAN est bloqué par le pare-feu, ce qui permet de vérifier le fonctionnement du filtrage sur un service réellement disponible.

## Reproduction du laboratoire

Les adresses WAN de pfSense et de CLIENT01-LAN correspondent aux baux DHCP observés pendant les tests. Elles peuvent varier selon la configuration VMware et les baux attribués.

Les interfaces LAN et DMZ du pare-feu ainsi que le serveur WEB01 utilisent des adresses statiques.

Les réseaux VMnet3 et VMnet4 sont configurés sans adaptateur réseau de l'hôte Windows et sans serveur DHCP VMware.

## Documentation associée

- [Architecture réseau](../docs/architecture.md)
