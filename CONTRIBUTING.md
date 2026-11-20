# Contribuer

## Branches

- `develop` est la branche par défaut. Tout le travail y arrive par PR.
- `main` suit la production. Elle se met à jour par une PR de `develop` vers `main`.
- Personne ne pousse directement sur `develop` ni sur `main`.
- Une épique, une branche `epic/<slug>` (le slug de son label `epic:<slug>`), créée depuis `develop` avant sa première issue. L'épique finie, une PR `epic/<slug>` → `develop`.
- Une issue, une branche, créée depuis la branche de son épique (depuis `develop` pour une issue hors épique) et nommée `<type>/<N>-<slug>`. Exemple : `feat/12-outil-relances-du-jour`.

## Pull requests

- Une PR traite une seule issue. Elle vise la branche de son épique, ou `develop` hors épique.
- Son corps contient `Closes #N`. GitHub ne ferme l'issue qu'au merge dans `develop`, donc à la fin de l'épique.
- Rien n'est commité, poussé ni mergé sans l'accord d'Olivier sur le diff.
- Le modèle `.github/pull_request_template.md` est rempli en entier : contexte, ce qui change, comment tester, checklist.
- La PR met à jour la documentation et le [runbook](docs/runbook.md) quand elle change le comportement ou le déploiement.
- Une décision structurante ajoute un ADR dans [`docs/adr/`](docs/adr/README.md), avec le label `adr`.

## TDD obligatoire

Chaque changement de code suit le cycle rouge, vert, nettoyage.

1. Rouge. Écrire le test qui décrit le comportement attendu, le lancer, le voir échouer pour la bonne raison.
2. Vert. Écrire le code minimal qui le fait passer.
3. Nettoyage. Améliorer le code, les tests restent verts.

Pas de code applicatif sans un test qui l'a demandé. Un test ne se désactive, ne se supprime ni ne s'affaiblit pour passer au vert.

## Conventional Commits

Format : `<type>(<portée>): <description>`, en français, à l'impératif, sans point final.

Types :

- `feat` : nouvelle fonctionnalité
- `fix` : correction de bug
- `test` : ajout ou correction de tests
- `refactor` : changement de code sans changement de comportement
- `docs` : documentation, ADR, runbook
- `build` : dépendances, images Docker
- `ci` : intégration continue
- `chore` : le reste, configuration du dépôt comprise

Portées : `deploy`, `mcp`, `migration`, `vault`, `docs`, `adr`.

Exemples :

```
feat(mcp): ajoute l'outil relances_du_jour
fix(deploy): autorise l'origine Obsidian dans le CORS de CouchDB
docs(adr): accepte l'ADR 0003
```

Un changement cassant prend un `!` après la portée (`feat(mcp)!: ...`) et un pied de message `BREAKING CHANGE:` qui explique quoi faire.

## Langue

Documentation, issues, PR et messages de commit s'écrivent en français. Les noms de fichiers techniques gardent leur forme habituelle.

## Services et secrets

- Services européens uniquement (Union européenne ou Suisse). Une PR qui ajoute une dépendance hors Europe le dit dans sa description et l'inscrit dans l'[ADR 0005](docs/adr/0005-hebergement-serveur-betclash.md#dépendances-hors-europe).
- Aucun secret dans le dépôt. `.env.example` liste les variables, sans valeur.
