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
La durée maximale de temps actif autorisée pour l'enfant surveillé sur une journée civile, configurable jour par jour.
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

**Écran-bouclier** :
La fenêtre plein écran au niveau système le plus élevé qui matérialise le verrouillage et porte la saisie du code parent.
_Avoid_ : overlay, lockscreen

**Code parent** :
Le code secret dédié à TimeLock, distinct du mot de passe macOS du parent, seul moyen de lever un verrouillage.
_Avoid_ : mot de passe, PIN, code d'accès

**Rallonge** :
Un supplément de temps (15, 30 ou 60 min) accordé par le parent via son code, ajouté au quota du jour.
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

**Contournement suspecté** :
L'état déclenché quand le Gardien détecte des redémarrages qu'il n'a pas vus (mode sans échec typiquement) ; le verrouillage persiste jusqu'au code parent.
_Avoid_ : triche, bypass
