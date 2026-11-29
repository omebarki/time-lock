# Le code parent autorise la modification des quotas, via le Gardien

Jusqu'ici, modifier un quota journalier exigeait `sudo` (mot de passe macOS du parent) :
`timelockctl` écrivait lui-même la configuration, et le code parent ne servait qu'aux
levées temporaires (rallonge, déblocage du jour). Pour qu'une interface graphique puisse
régler les quotas depuis n'importe quelle session — y compris celle de l'enfant surveillé —
nous décidons que le **code parent** suffit : le Gardien vérifie le code puis écrit
lui-même les nouveaux quotas dans la configuration.

## Considered Options

- **Mot de passe admin macOS (dialogue d'authentification système)** : garde la séparation « secret fort pour le permanent, code pour le temporaire », mais oblige à taper le mot de passe admin dans la session de l'enfant — le secret dont la fuite ruine tout (prérequis de l'ADR 0001). Rejeté.
- **Laisser les quotas à `sudo timelockctl` uniquement** : pas d'interface graphique possible pour le réglage. Rejeté.

## Consequences

- Le code parent protège désormais un réglage permanent. Risque jugé acceptable : il donnait déjà un déblocage du jour illimité, et le Gardien limite les essais (5 puis 5 min de blocage).
- Le Gardien devient écrivain de la configuration, plus seulement lecteur.
- Seuls les quotas passent par le code parent. Changer le code parent, le couvre-feu ou l'enfant surveillé reste réservé à `sudo` : si l'enfant apprend le code, le parent peut toujours le remplacer avec son mot de passe admin.
- `sudo timelockctl set-quota` reste disponible.
