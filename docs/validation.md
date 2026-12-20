# Validation de la politique de sécurité

## 1. Méthodologie

Les tests ont été réalisés depuis trois points du réseau afin de vérifier les communications autorisées et interdites entre les différentes zones.

| Machine | Adresse IPv4 | Zone |
|---|---|---|
| CLIENT01-LAN | 192.168.10.100 | LAN |
| WEB01 | 192.168.20.10 | DMZ |
| Windows Host | 192.168.85.1 | WAN simulé |

Les résultats ont été comparés aux journaux du pare-feu, à la table d'états et aux captures de paquets.

Pour les tests de blocage, une absence de réponse ne suffit pas toujours à identifier la cause d'un échec. Les journaux de pfSense ont donc été consultés lorsque cela était possible.

## 2. Outils utilisés

| Outil | Utilisation |
|---|---|
| ip | Vérification des interfaces et des adresses IP |
| resolvectl | Vérification de la résolution DNS |
| curl | Tests HTTP et HTTPS |
| netcat | Tests de connexion TCP |
| ping | Tests ICMP |
| ss | Vérification des ports en écoute |
| tcpdump | Capture et analyse des paquets |
| Test-NetConnection | Tests depuis le réseau WAN simulé |
| pfSense Firewall Logs | Identification des flux bloqués |
| pfSense State Table | Vérification du suivi d'état et du NAT |

## 3. Validation du serveur web

Avant de tester les règles de filtrage, le fonctionnement des services a été vérifié directement sur WEB01.

```bash
hostname
ip -br a
nginx -v
systemctl is-active nginx
systemctl is-enabled nginx
sudo ss -lntp | grep -E ':80 |:22 '
curl -I http://localhost
```

| Vérification | Résultat observé |
|---|---|
| Nom de la machine | web01 |
| Adresse IPv4 | 192.168.20.10/24 |
| Version de Nginx | 1.24.0 |
| État de Nginx | active |
| Démarrage automatique | enabled |
| Port TCP 80 | LISTEN |
| Port TCP 22 | LISTEN |
| Réponse HTTP locale | HTTP/1.1 200 OK |

Le port SSH était en écoute pendant les tests. Cette vérification permet de distinguer le blocage réseau d'une absence de service sur le serveur.

## 4. Résultats des tests

Les résultats regroupent les observations réalisées au cours du déploiement et après le durcissement des règles du LAN.

| Test | Source | Destination | Résultat attendu | Résultat observé | Statut |
|---|---|---|---|---|---|
| T01 | WEB01 | localhost:80 | Autorisé | HTTP 200 | Conforme |
| T02 | WEB01 | ubuntu.com:80 | Autorisé | HTTP 301 | Conforme |
| T03 | WEB01 | ubuntu.com:443 | Autorisé | HTTP 200 | Conforme |
| T04 | WEB01 | CLIENT01 ICMP | Bloqué | 100 % de pertes et journal pfSense | Conforme |
| T05 | WEB01 | 1.1.1.1 ICMP | Bloqué | 100 % de pertes et journal pfSense | Conforme |
| T06 | CLIENT01 | WEB01:80 | Autorisé | HTTP 200 | Conforme |
| T07 | CLIENT01 | WEB01:22 | Bloqué | Timeout et journal pfSense | Conforme |
| T08 | CLIENT01 | WEB01 ICMP | Bloqué | 100 % de pertes et journal pfSense | Conforme |
| T09 | CLIENT01 | ubuntu.com:443 | Autorisé | HTTP 200 | Conforme |
| T10 | CLIENT01 | Résolution de ubuntu.com | Autorisée | Adresses IP obtenues | Conforme |
| T11 | CLIENT01 | 1.1.1.1 ICMP | Bloqué | 100 % de pertes | Conforme au comportement attendu |
| T12 | Windows Host | FW01 WAN:80 | Bloqué | Échec TCP et journal pfSense | Conforme |
| T13 | Windows Host | FW01 WAN:443 | Bloqué | Échec TCP et journal pfSense | Conforme |
| T14 | Windows Host | FW01 WAN:22 | Bloqué | Échec TCP et journal pfSense | Conforme |
| T15 | CLIENT01 | Administration pfSense | Autorisé | Interface accessible | Conforme |

## 5. Tests depuis le LAN

### Accès au serveur web

```bash
curl -I --max-time 5 http://192.168.20.10
```

Résultat obtenu :

```text
HTTP/1.1 200 OK
Server: nginx/1.24.0 (Ubuntu)
Content-Type: text/html
Content-Length: 98
```

Le navigateur Firefox a également permis d'afficher la page personnalisée hébergée sur WEB01.

### Restriction des accès SSH

```bash
nc -vz -w 5 192.168.20.10 22
```

La tentative de connexion a expiré. Les journaux de pfSense associent cette tentative à la règle `Block other LAN to DMZ traffic`.

Le port TCP 22 étant en écoute sur WEB01, le rapprochement de ces observations confirme le blocage par le pare-feu.

### Restriction du trafic ICMP

```bash
ping -c 3 -W 2 192.168.20.10
```

Les trois requêtes sont restées sans réponse. Les événements correspondants apparaissent dans les journaux de l'interface LAN.

### Accès à Internet

```bash
resolvectl query ubuntu.com
curl -4 -sI --max-time 10 https://ubuntu.com | head -n 3
```

La résolution DNS fonctionne et le serveur distant retourne une réponse HTTP 200.

## 6. Tests depuis la DMZ

### Communications vers le LAN

```bash
ping -c 3 -W 2 192.168.10.100
```

Aucune réponse ICMP n'a été reçue. Le pare-feu a enregistré les paquets sous la règle `Block DMZ to LAN`.

### Accès web sortant

```bash
curl -4 -I --max-time 10 http://ubuntu.com
curl -4 -sI --max-time 10 https://ubuntu.com | head -n 3
```

La première requête a retourné une redirection HTTP 301 vers HTTPS. La seconde a obtenu une réponse HTTP 200.

Le téléchargement et l'installation de Nginx depuis les dépôts Ubuntu ont également permis de vérifier l'accès aux ressources nécessaires au serveur.

### Restriction des autres protocoles

```bash
ping -c 3 -W 2 1.1.1.1
```

Les requêtes ICMP ont été bloquées par la règle `Block and log all remaining DMZ traffic`.

Les journaux montrent également des tentatives de synchronisation NTP sur le port UDP 123 refusées par cette règle.

## 7. Tests depuis le WAN simulé

Les commandes suivantes ont été exécutées dans PowerShell depuis la machine Windows.

```powershell
Test-NetConnection 192.168.85.132 -Port 443
Test-NetConnection 192.168.85.132 -Port 80
Test-NetConnection 192.168.85.132 -Port 22
```

Pour les trois ports, le résultat obtenu est :

```text
TcpTestSucceeded : False
```

Les journaux de l'interface WAN confirment que les tentatives ont été refusées par la règle `Default deny rule IPv4`.

Ces tests portent sur l'adresse WAN du pare-feu depuis VMnet8. Ils ne constituent pas un test depuis Internet public.

## 8. Analyse des paquets avec tcpdump

Une capture a été réalisée sur l'interface réseau de WEB01 pendant une connexion HTTP depuis CLIENT01.

```bash
sudo tcpdump -ni ens33 -c 10 tcp port 80
```

La capture montre notamment les trois étapes d'établissement d'une connexion TCP.

| Étape | Source | Destination | Drapeau TCP |
|---|---|---|---|
| 1 | 192.168.10.100:57478 | 192.168.20.10:80 | SYN |
| 2 | 192.168.20.10:80 | 192.168.10.100:57478 | SYN-ACK |
| 3 | 192.168.10.100:57478 | 192.168.20.10:80 | ACK |

Dix paquets ont été capturés, sans perte signalée par le noyau.

Cette observation confirme l'établissement de la connexion TCP entre les deux réseaux. La réponse HTTP a été vérifiée séparément avec curl.

## 9. Vérification du NAT

La table d'états de pfSense a été filtrée sur l'adresse de WEB01.

Une connexion HTTPS a permis d'observer les deux représentations suivantes.

| Interface | Source | Destination |
|---|---|---|
| DMZ | 192.168.20.10:43208 | 185.125.190.29:443 |
| WAN | 192.168.85.132:12535 | 185.125.190.29:443 |

La correspondance entre ces deux entrées confirme la traduction de l'adresse et du port source par pfSense.

## 10. Vérification après durcissement du LAN

Après la désactivation des règles générales autorisant tout le trafic LAN, les contrôles suivants ont été répétés.

- Résolution DNS de ubuntu.com.
- Consultation du serveur WEB01 en HTTP.
- Accès à ubuntu.com en HTTPS.
- Tentative de connexion SSH vers WEB01.
- Requêtes ICMP vers 1.1.1.1.
- Accès à l'administration de pfSense.

Les services nécessaires restent accessibles et les tentatives SSH et ICMP n'ont reçu aucune réponse.

## 11. Sauvegarde de la configuration

Une sauvegarde complète de la configuration pfSense a été réalisée avec l'option de chiffrement activée.

Le fichier a été transféré sur la machine hôte et conservé en dehors du dépôt Git.

La procédure de restauration n'a pas été testée dans le cadre de ce laboratoire.

## 12. Bilan

Les tests réalisés montrent que le poste utilisateur peut consulter le serveur web sans accéder à son service SSH.

Les journaux confirment également le blocage des requêtes ICMP initiées depuis la DMZ vers le LAN et des connexions entrantes testées sur le WAN.

La consultation de la table d'états et la capture TCP complètent les tests applicatifs en apportant des observations sur le fonctionnement du réseau.

## Documentation associée

- [Architecture réseau](architecture.md)
- [Politique de sécurité](firewall-rules.md)
- [Plan d'adressage IP](../configs/network-plan.md)

## 13. Captures des tests de validation

### Vérification des services de WEB01

La capture confirme le fonctionnement de Nginx et la présence des services HTTP et SSH sur le serveur.

![Validation des services Nginx et SSH](../images/screenshots/09-nginx-service-validation.png)

### Tests de segmentation LAN et DMZ

Les résultats montrent que le service HTTP reste accessible tandis que les tentatives SSH et ICMP échouent.

![Tests de segmentation réseau](../images/screenshots/11-lan-dmz-segmentation-tests.png)

### Consultation du serveur web

La page personnalisée du serveur WEB01 est accessible depuis le navigateur du poste CLIENT01-LAN.

![Accès HTTP au serveur de la DMZ](../images/screenshots/14-dmz-web-access.png)

### Analyse du trafic TCP

La capture réalisée avec tcpdump montre les échanges TCP entre le poste utilisateur et le serveur web sur le port 80.

![Capture TCP avec tcpdump](../images/screenshots/15-http-packet-capture.png)

### Vérification des restrictions WAN

Les tests PowerShell montrent l'échec des connexions entrantes sur les ports TCP 22, 80 et 443 de l'interface WAN.

![Tests de connexion depuis le WAN](../images/screenshots/16-wan-access-restrictions.png)

### Confirmation dans les journaux WAN

Les événements enregistrés par pfSense permettent de confirmer le refus des connexions entrantes HTTP et HTTPS.

![Journalisation des refus WAN](../images/screenshots/17-wan-firewall-logs.png)

### Validation finale de la politique de sécurité

Les derniers tests ont été effectués après la désactivation des règles permissives du LAN.

![Validation finale des contrôles réseau](../images/screenshots/19-final-security-validation.png)
