# Gardien root + Bouclier de session, sans API Temps d'écran

Temps d'écran d'Apple s'est révélé non fiable sur le Mac cible (la limite « Toutes les
apps » ne verrouille pas), et les frameworks FamilyControls/DeviceActivity ne sont pas
exploitables par des apps tierces sur macOS (iOS uniquement ; l'autorisation échoue sous
Catalyst). Nous construisons donc notre propre application : un **Gardien** (LaunchDaemon
root) qui compte le temps actif et décide du verrouillage, et un **Bouclier** (LaunchAgent
dans la session de l'enfant) qui n'est que de l'interface.

## Considered Options

- **Temps d'écran Apple / Partage familial** : gratuit mais défaillant sur cette machine, bouton « Une minute de plus » contournable — rejeté après essai réel.
- **App unique dans la session de l'enfant** : tuable par l'enfant (Forcer à quitter, `kill`) même en utilisateur standard — rejetée.
- **Touch ID « doigts du parent uniquement »** : impossible sur macOS — les empreintes sont enrôlées par compte, LocalAuthentication ne renvoie que succès/échec, et l'enfant peut enrôler son propre doigt sans droits admin. Remplacé par le code parent.

## Consequences

- Toute décision (comptage, quota, couvre-feu, vérification du code) vit dans le Gardien ; si le Bouclier meurt ou ment, le Gardien **ferme la session de force** (fail-closed) après un délai de grâce.
- Le comptage du temps actif se fait côté Gardien (HIDIdleTime via IOKit + utilisateur console), jamais sur la foi du Bouclier.
- Faille résiduelle assumée (commune à tout le marché, Qustodio inclus) : le mode sans échec ne charge pas les daemons tiers. Parade : détection au redémarrage suivant (comptage des boots via `last reboot`) → état « contournement suspecté » qui verrouille jusqu'au code parent.
- Prérequis non négociable : l'enfant est un compte **standard**, le parent est le seul admin. Un enfant admin peut tout désinstaller.
