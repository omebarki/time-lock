# TimeLock

[English](README.md) · **Français**

Contrôle parental du temps d'écran pour le Mac d'un enfant : **quota journalier** +
**couvre-feu**, appliqués par un verrouillage plein écran que seul le **code parent**
peut lever. Construit parce que Temps d'écran d'Apple ne verrouillait pas de façon
fiable (voir `docs/adr/0001`). Vocabulaire du projet : `GLOSSARY.md`.

## Architecture

- **Gardien** (`timelockd`) — LaunchDaemon **root**, intuable depuis un compte standard.
  Compte le temps actif (session de l'enfant au premier plan + activité clavier/souris
  < 4 min, via IOKit), applique quota/couvre-feu, vérifie le code parent (SHA-256 salé,
  5 essais puis 5 min de blocage), détecte les redémarrages non vus (mode sans échec).
- **Bouclier** (`timelock-agent`) — LaunchAgent dans la session de l'enfant. Pure
  interface : préavis (10/5 min restantes) et écran-bouclier plein écran (niveau
  shielding, mode kiosque) avec saisie du code parent. **Fail-closed** : si l'enfant
  le tue, le Gardien ferme sa session de force après ~75 s.
- **Tableau de bord** (`timelock-menu`) — LaunchAgent dans toute session graphique du
  Mac : icône de barre de menus (sablier + temps restant) et fenêtre de réglage. Pure
  interface elle aussi ; séparée du Bouclier pour que celui-ci reste minimal.
- **Assistant d'installation** (`timelock-setup`) — la fenêtre que le paquet ouvre à la
  première installation : liste déroulante des comptes du Mac pour choisir l'enfant
  surveillé, et code parent. Sans privilège : `timelockctl`, en root, écrit la configuration.
- **timelockctl** — outil en ligne de commande du parent.

## Prérequis (non négociables)

1. L'enfant a son **propre compte macOS standard** (non-administrateur).
2. Le parent est le **seul administrateur** du Mac, avec un mot de passe solide.

Optionnel : activer FileVault durcit encore le mode Recovery, mais le Recovery exige
déjà le mot de passe d'un compte admin — pour un enfant, c'est suffisant sans.

## Installation

```bash
sudo scripts/install.sh
sudo timelockctl init --weekdays 2h --weekend 3h
```

`init` affiche un menu des comptes du Mac (avec mention admin/vous) pour choisir
l'enfant surveillé ; `--child <compte>` permet de le passer directement, et
`--assistant` ouvre à la place la fenêtre de l'Assistant d'installation.

Le Bouclier démarre à la prochaine connexion de l'enfant ; le Tableau de bord apparaît
dans la barre de menus à la prochaine ouverture de session (la vôtre comme la sienne).

### Sur un autre Mac

```bash
scripts/package.sh            # → dist/TimeLock-<version>.pkg
```

Le paquet est autonome : binaires universels (Apple Silicon + Intel, macOS 13 minimum),
rien à compiler sur le Mac cible. Copiez-le là-bas puis, depuis le compte
administrateur du parent, **double-cliquez dessus**. En fin d'installation, l'Assistant
d'installation s'ouvre par-dessus l'installeur :

- une **liste déroulante** des comptes du Mac (avec mention admin/vous) pour choisir
  l'enfant surveillé — le premier compte standard autre que le vôtre est proposé, et un
  compte administrateur déclenche un avertissement ;
- le **code parent**, saisi deux fois.

Les quotas partent de 2:00 en semaine et 3:00 le week-end, à régler ensuite depuis le
Tableau de bord. « Plus tard » termine l'installation sans configurer : l'assistant se
rouvre avec `sudo timelockctl init --assistant`.

Tout au Terminal, sans fenêtre :

```bash
sudo installer -pkg TimeLock-<version>.pkg -target /
sudo timelockctl init --weekdays 2h --weekend 3h
```

Le paquet n'est pas signé par un certificat Developer ID : au double-clic, Gatekeeper
le bloque s'il est arrivé par AirDrop, courriel ou téléchargement (il faut alors passer
par Réglages Système → Confidentialité et sécurité → « Ouvrir quand même »). La
commande `installer` ci-dessus n'a pas cette contrainte. Réinstaller un paquet plus
récent met à jour sans toucher aux réglages ni au code parent — et sans rouvrir
l'assistant.

## Tableau de bord (barre de menus)

<img src="docs/images/dashboard.png" width="405" alt="Le Tableau de bord : l'icône de la barre de menus avec le temps restant, et la fenêtre avec l'état du jour, la rallonge et les quotas journaliers">

L'icône affiche le temps restant du jour (`∞` pendant un déblocage du jour, ⚠ si le
Gardien ne répond pas). Un clic ouvre la fenêtre, lisible par tous — enfant compris :

- **état du jour** : le temps restant en grand, l'état (libre, verrouillé et pourquoi,
  débloqué) et une jauge du temps actif — pleine pour l'utilisé, hachurée pour les
  rallonges ;
- **rallonge** pour le jour en cours : `+ 0:15`, `+ 0:30`, `+ 1:00` en un clic ou une
  autre durée en `h:mm`, et annulation des rallonges du jour ;
- **quotas journaliers** des 7 jours de la semaine, en `h:mm` (de `0:00` à `24:00`),
  à la saisie ou par pas de 15 minutes avec les flèches.

Toute modification demande le **code parent**, à chaque validation ; il n'est jamais
retenu. Un quota modifié s'applique immédiatement, y compris pour le jour en cours
(voir `docs/adr/0002`). Régler les quotas ou annuler les rallonges ne lève aucun
verrouillage en cours.

## Langues

Le Bouclier, le Tableau de bord et l'Assistant d'installation parlent **français, anglais
et espagnol**. Chacun suit la langue de la session qui l'affiche (Réglages Système >
Général > Langue et région) : l'enfant surveillé et le parent peuvent donc ne pas lire
TimeLock dans la même langue. Une session réglée sur une autre langue passe à la suivante
de sa liste que TimeLock connaît, sinon à l'anglais.

`timelockctl` aussi : son aide, ses questions et ses messages suivent la langue du compte
qui tape la commande — y compris sous `sudo`, où c'est la langue de ce compte qui compte,
pas celle de root. Ce qui se tape, en revanche, ne se traduit pas : commandes, options et
mots-clés (`set-quota`, `--weekdays`, `all`…) sont en anglais dans les trois langues.

Le paquet d'installation aussi : ses écrans d'accueil et de fin existent dans les trois
langues (`scripts/pkg/resources/<langue>.lproj`), et l'installeur de macOS choisit selon la
langue de la session du parent, avec l'anglais pour repli.

Pour essayer une langue sans toucher aux réglages :

```bash
swift run timelock-menu -AppleLanguages '(es)'
swift run timelockctl -AppleLanguages '(es)' help
```

Les textes vivent dans `Sources/TimeLockCore/Localization/` : pour chaque langue, un
fichier pour les interfaces graphiques (protocole `TLStrings`) et un pour la ligne de
commande (protocole `TLCommandLineStrings`) — un texte manquant ne compile pas. Ajouter
une langue, c'est ces deux fichiers, un cas dans `TLLanguage` et un dossier `.lproj` pour
le paquet. Le vocabulaire traduit est fixé dans `GLOSSARY.md`.

## Ligne de commande (depuis votre session)

```bash
timelockctl status                       # où en est-on aujourd'hui
sudo timelockctl set-quota weekdays 1h30 # quotas : mon…sun | weekdays | weekend | all
sudo timelockctl set-curfew 07:30 20:30  # autorisé entre ces heures, verrouillé sinon
timelockctl extend 30                    # rallonge (code parent demandé)
timelockctl cancel-extend                # annuler les rallonges du jour (code parent)
timelockctl unlock-today                 # tout débloquer jusqu'à minuit (code parent)
timelockctl lock-now                     # verrouiller immédiatement
sudo timelockctl set-code                # changer le code parent
```

Sur l'écran-bouclier (chez l'enfant), vous pouvez aussi taper le code parent
directement : rallonge de 15/30/60 min ou d'une autre durée (`h:mm`), déblocage du
jour, ou simple déverrouillage.

## Tests

```bash
swift test
```

## Limites connues et assumées

- **Mode sans échec** : macOS n'y charge pas les daemons tiers (limite commune à tout
  le marché, Qustodio inclus). Parade : au redémarrage suivant, le Gardien compte les
  boots via `last reboot` ; s'il en a raté un → « contournement suspecté », session
  verrouillée jusqu'au code parent.
- Le temps passé à la fenêtre de connexion ou en veille ne compte pas ; l'inactivité
  de plus de 4 minutes ne compte pas non plus.
- Si l'enfant devient admin (ou connaît votre mot de passe), tout est contournable —
  c'est vrai de n'importe quelle solution.

## Désinstallation

```bash
sudo scripts/uninstall.sh
```

Sur un Mac installé par le paquet : `sudo /usr/local/libexec/timelock/uninstall.sh`.
