# TimeLock

Contrôle parental du temps d'écran sur le MacBook d'un enfant : un quota d'utilisation
par jour et un couvre-feu, appliqués par un verrouillage que seul le parent peut lever
avec son code.

## Language

**Enfant surveillé** :
Le compte macOS standard (non-administrateur) dont le temps d'utilisation est compté et limité.
_Avoid_ : utilisateur, kid, session enfant

**Parent** :
La personne qui détient le code parent et le seul compte administrateur du Mac.
_Avoid_ : admin, superviseur

**Quota journalier** :
La durée maximale de temps actif autorisée pour l'enfant surveillé sur une journée civile, fixée par jour de la semaine (lundi à dimanche) et récurrente d'une semaine à l'autre.
_Avoid_ : limite de temps, screen time, budget

**Temps actif** :
Le temps pendant lequel l'enfant surveillé est au clavier : sa session est au premier plan et une entrée clavier/souris a eu lieu dans les 4 dernières minutes.
_Avoid_ : temps d'écran, usage

**Couvre-feu** :
La plage horaire quotidienne en dehors de laquelle l'ordinateur est verrouillé pour l'enfant surveillé, quel que soit le quota restant.
_Avoid_ : downtime, temps d'arrêt, horaires

**Verrouillage** :
L'état où l'enfant surveillé ne peut plus utiliser l'ordinateur : écran-bouclier affiché, et déconnexion forcée de la session si le bouclier ne répond plus.
_Avoid_ : blocage, lock

**Verrouillage immédiat** :
Le verrouillage déclenché à la demande par le parent, indépendant du quota et du couvre-feu, qui tient jusqu'à une levée par code parent ou jusqu'à minuit.
_Avoid_ : lock-now, verrou forcé

**Écran-bouclier** :
La fenêtre plein écran au niveau système le plus élevé qui matérialise le verrouillage et porte la saisie du code parent.
_Avoid_ : overlay, lockscreen

**Code parent** :
Le code secret dédié à TimeLock, distinct du mot de passe macOS du parent, qui seul autorise à lever un verrouillage, accorder une rallonge ou modifier les quotas journaliers.
_Avoid_ : mot de passe, PIN, code d'accès

**Rallonge** :
Un supplément de temps de durée libre accordé par le parent via son code, ajouté au quota journalier du jour en cours ; les rallonges se cumulent, peuvent être annulées en bloc par le parent, et disparaissent à minuit.
_Avoid_ : extension, bonus

**Déblocage du jour** :
La levée par le parent de toutes les limites (quota et couvre-feu) jusqu'à minuit.
_Avoid_ : unlock, désactivation

**Préavis** :
L'avertissement affiché à l'enfant surveillé quand il reste 10 puis 5 minutes de quota.
_Avoid_ : warning, notification

**Gardien** :
Le démon système (root) qui compte le temps actif, décide du verrouillage et vérifie le code parent. Intuable depuis un compte standard.
_Avoid_ : daemon, service, backend

**Bouclier** :
L'agent qui tourne dans la session de l'enfant surveillé et affiche préavis et écran-bouclier. Purement de l'interface : il ne décide rien.
_Avoid_ : agent, app enfant

**Tableau de bord** :
L'icône de la barre de menus et sa fenêtre, présentes dans toute session du Mac : elles montrent à tous l'état du jour et les quotas journaliers, et portent, sous code parent, le réglage des quotas et l'octroi des rallonges.
_Avoid_ : interface graphique, GUI, app, panneau

**Assistant d'installation** :
La fenêtre que le paquet d'installation ouvre à la première installation, où le parent choisit l'enfant surveillé dans la liste des comptes du Mac et fixe le code parent. Purement de l'interface : il ne configure rien lui-même, c'est `timelockctl` qui écrit la configuration.
_Avoid_ : wizard, setup, installeur

**Contournement suspecté** :
L'état déclenché quand le Gardien détecte des redémarrages qu'il n'a pas vus (mode sans échec typiquement) ; le verrouillage persiste jusqu'au code parent.
_Avoid_ : triche, bypass

## Traductions

Les interfaces graphiques, le paquet d'installation et `timelockctl` existent en français,
anglais et espagnol. Un terme du glossaire se traduit toujours de la même façon :

| Français | English | Español |
| --- | --- | --- |
| Enfant surveillé | Supervised child | Menor supervisado |
| Parent | Parent | Padre o tutor |
| Quota journalier | Daily quota | Cuota diaria |
| Temps actif | Active time | Tiempo activo |
| Couvre-feu | Curfew | Toque de queda |
| Verrouillage | Lock | Bloqueo |
| Verrouillage immédiat | Immediate lock | Bloqueo inmediato |
| Code parent | Parent code | Código parental |
| Rallonge | Extra time | Tiempo extra |
| Déblocage du jour | Unlocked for the day | Desbloqueado por hoy |
| Gardien | Guardian | Guardián |
| Bouclier | Shield | Escudo |
| Tableau de bord | Dashboard | Panel |
| Contournement suspecté | Suspected bypass | Sospecha de evasión |

En espagnol, l'interface tutoie (comme macOS) et dit « el Mac » plutôt que « ordenador » ou
« computadora », pour valoir en Espagne comme en Amérique latine.
