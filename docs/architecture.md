# Architecture réseau

## Objectif du laboratoire

Ce projet reproduit une infrastructure d'entreprise simplifiée dans laquelle un pare-feu pfSense assure le routage et le filtrage des communications entre trois zones réseau.

L'objectif est de permettre aux utilisateurs du réseau interne de consulter un serveur web hébergé dans une DMZ, tout en limitant les conséquences d'une éventuelle compromission de ce serveur.

L'ensemble de l'infrastructure repose sur trois machines virtuelles hébergées sous VMware Workstation Pro.

## Schéma d'architecture

```mermaid
flowchart TD
    Internet((Internet))
    NAT["VMware NAT<br/>VMnet8 - 192.168.85.0/24"]
    HOST["Windows Host<br/>192.168.85.1"]
    FW["FW01 - pfSense CE<br/>WAN 192.168.85.132<br/>LAN 192.168.10.1<br/>DMZ 192.168.20.1"]
    LAN["LAN - VMnet3<br/>192.168.10.0/24"]
    DMZ["DMZ - VMnet4<br/>192.168.20.0/24"]
    CLIENT["CLIENT01-LAN<br/>Ubuntu Desktop<br/>192.168.10.100"]
    WEB["WEB01<br/>Ubuntu Server - Nginx<br/>192.168.20.10"]

    Internet --- NAT
    HOST --- NAT
    NAT --- FW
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
    class NAT,HOST,Internet external
```

## Ressources matérielles

| Machine | Système | vCPU | RAM | Disque | Fonction |
|---|---|---:|---:|---:|---|
| FW01 | pfSense CE 2.9.2 | 2 | 2 Go | 20 Go | Pare-feu et routeur |
| CLIENT01-LAN | Ubuntu Desktop 24.04 LTS | 2 | 3 Go | 30 Go | Poste utilisateur |
| WEB01 | Ubuntu Server 24.04 LTS | 1 | 2 Go | 20 Go | Serveur web Nginx |

## Organisation des zones réseau

### WAN — Réseau externe

L'interface WAN de pfSense est connectée au réseau NAT de VMware (VMnet8). Elle fournit un accès à Internet aux machines internes selon les règles de filtrage configurées.

La machine Windows hébergeant VMware sert également de poste de test externe. Elle permet de vérifier le comportement du pare-feu face aux connexions entrantes.

Le WAN utilise une adresse privée dans cet environnement virtualisé. Les tests entrants sont donc réalisés depuis le réseau VMware et ne constituent pas une exposition directe sur Internet.

### LAN — Réseau interne

Le réseau VMnet3 accueille le poste utilisateur CLIENT01-LAN.

pfSense assure l'attribution des adresses IP par DHCP et la résolution DNS. Le poste utilisateur accède aux services web externes et au serveur HTTP de la DMZ.

Les autres communications vers la DMZ sont bloquées et journalisées.

### DMZ — Zone démilitarisée

Le réseau VMnet4 héberge WEB01, un serveur Ubuntu exécutant Nginx.

Le serveur dispose d'une adresse IP statique et utilise pfSense comme passerelle et résolveur DNS.

Les règles de filtrage empêchent WEB01 d'initier des connexions vers le réseau interne. Les accès sortants sont limités aux services nécessaires à la résolution DNS et aux communications web.

## Choix d'architecture

### Segmentation réseau

Le LAN et la DMZ utilisent deux réseaux virtuels distincts. Les communications entre ces réseaux passent par pfSense, qui applique les règles de filtrage associées à chaque interface.

Cette séparation limite les possibilités de déplacement latéral depuis le serveur web vers les postes internes.

### Filtrage avec suivi d'état

pfSense conserve les informations relatives aux connexions autorisées dans une table d'états.

Lorsqu'un client du LAN établit une connexion HTTP vers WEB01, les réponses du serveur sont autorisées dans le cadre de cette connexion. WEB01 ne peut cependant pas initier librement une nouvelle connexion vers le LAN.

### Traduction d'adresses

Le mécanisme Outbound NAT permet aux machines internes d'accéder à Internet en utilisant l'adresse WAN de pfSense.

La table d'états permet d'observer les adresses et les ports avant et après traduction.

Aucune redirection de port entrante n'a été configurée.

### Principe du moindre privilège

Les règles générales autorisant tout le trafic sortant du LAN ont été désactivées après la mise en place et la validation des autorisations nécessaires.

Les communications sont définies selon leur origine, leur destination, leur protocole et leur port.

## Périmètre du laboratoire

Cette infrastructure permet d'étudier la segmentation réseau, le filtrage avec suivi d'état, la traduction d'adresses et l'analyse des journaux de sécurité.

Le laboratoire repose sur une seule instance de pfSense et un environnement virtualisé local. La haute disponibilité et la publication de services sur Internet restent en dehors du périmètre du projet.

## Documentation associée

- [Plan d'adressage IP](../configs/network-plan.md)

## Configuration des réseaux virtuels

La capture suivante présente les réseaux configurés dans VMware Virtual Network Editor.

VMnet8 fournit l'accès au WAN simulé. VMnet3 et VMnet4 assurent respectivement la séparation du LAN et de la DMZ.

![Configuration des réseaux VMware](../images/screenshots/01-vmware-network-topology.png)
