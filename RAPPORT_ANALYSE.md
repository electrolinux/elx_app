# Rapport d'analyse du projet ElxApp

**Date** : 2026-10-01
**Version analysée** : 0.5.4
**Auteur** : Didier Belot
**Licence** : MIT

---

## 1. Résumé exécutif

ElxApp est un framework Ruby léger pour applications en ligne de commande (CLI). Il fournit un cycle de vie d'application prévisible, des options réutilisables, une configuration YAML avec un système de plugins, l'exécution de commandes, une sortie formatée, des prompts interactifs et des utilitaires de génération de fichiers.

Le projet est en version 0.5.4 (2026-09-30), avec un historique de ~40 versions depuis mai 2025. Il est activement maintenu, bien testé et documenté avec YARD.

---

## 2. Architecture et structure

### 2.1 Structure du dépôt

```
elx_app/
├── lib/
│   ├── elx_app.rb              # Point d'entrée, namespace, exceptions, autoload
│   └── elx_app/
│       ├── application.rb      # Classe de base Application
│       ├── options.rb          # Gestion des options CLI
│       ├── config.rb           # Configuration YAML + plugins
│       ├── config_key_navigation.rb  # Navigation par clés pointées
│       ├── configurator.rb     # Configuration interactive
│       ├── display.rb          # Sortie formatée
│       ├── display/            # Formatters (texte, markdown, verbosité)
│       ├── plugins/            # Plugins de configuration
│       │   ├── builder.rb
│       │   ├── file_loader.rb
│       │   ├── reader.rb
│       │   └── vars_loader.rb
│       ├── generator.rb        # Génération via Mustache
│       ├── template_view.rb    # Vue Mustache personnalisée
│       ├── cli.rb              # Exécution de commandes
│       ├── cli_helper.rb       # Utilitaires CLI
│       ├── log.rb              # Module de logging
│       ├── prompt.rb           # Prompts interactifs
│       ├── path_utils.rb       # Utilitaires de chemins
│       ├── root_utils.rb       # Gestion sudo/root
│       ├── text_files.rb       # Détection de fichiers texte
│       ├── text_files/         # Sélection de fichiers (git, patterns)
│       │   ├── from_git.rb
│       │   └── from_patterns.rb
│       ├── file_data_reader.rb # Lecture de données après __END__
│       ├── file_section_updater.rb  # Mise à jour de sections
│       ├── yaml_show.rb        # Affichage YAML coloré
│       └── version.rb          # VERSION = "0.5.4"
├── exe/
│   ├── create_app              # Générateur de skeleton
│   ├── gem_to_markdown         # Export vers Markdown
│   └── update_file_section     # Mise à jour de sections
├── examples/                   # Exemples et démos
├── spec/                       # Tests RSpec (28 fichiers)
├── coverage/                   # Couverture SimpleCov
├── sig/                        # Signatures RBS
├── doc/ , md/                  # Documentation YARD / exports Markdown
├── bin/                        # Scripts de dev (setup, console, sudo_run.sh)
├── __ATTIC__/                  # Résidus de dev archivés (ignoré par git)
├── Manifest.txt                # Source de vérité des fichiers empaquetés
├── CHANGELOG.md
├── LICENSE.txt
├── elx_app.gemspec
├── Gemfile / Gemfile.lock
├── Rakefile
└── README.md
```

### 2.2 Dépendances

| Gem | Version | Usage |
|-----|---------|-------|
| dotenv | ~> 3.1.8 | Variables d'environnement |
| logger | >= 1.6 | Journalisation |
| mustache | ~> 1.1 | Templates |
| rainbow | ~> 3.1.1 | Couleurs ANSI |
| tty-prompt | ~> 0.23 | Prompts interactifs |
| wisper | ~> 2.0 | Pub/Sub (événements) |

**Ruby requis** : >= 3.2.0

### 2.3 Configuration

- **Rakefile** : tâches `spec`, `rubocop`, `doc` (YARD), défaut = spec + rubocop
- **RuboCop** : configuration `.rubocop.yml` + `.rubocop_todo.yml`
- **RSpec** : configuration `.rspec`, helper `spec/spec_helper.rb`

---

## 3. Analyse des composants principaux

### 3.1 Application (`lib/elx_app/application.rb`)

Classe de base pour toute application CLI. Cycle de vie :

```
start(argv) → parse(argv) → broadcast(:parsed) → validate → run
```

- **Construction sans effet de bord** : `initialize` ne fait rien, `start` lance l'exécution
- **Événements Wisper** : broadcasting de `:parsed` après parsing des options
- **Validation** : configuration du logger et chargement de la config si nécessaire
- **Gestion d'erreurs** : `ensure_app` capture les erreurs et quitte proprement

### 3.2 Options (`lib/elx_app/options.rb`)

Gestion de `OptionParser` avec options génériques modulaires :

- **Options génériques** : `output_level` (verbose/quiet), `log` (fichier, niveau), `config` (fichier de config)
- **Options d'aide** : `-h/--help`, `-v/--version` (toujours disponibles)
- **Personnalisation** : `define_app_options(parser)` pour les options spécifiques
- **Sélection** : `selected_generics` pour choisir un sous-ensemble d'options génériques

### 3.3 Config (`lib/elx_app/config.rb`)

Configuration YAML avec navigation par clés pointées (`foo.bar.baz`) :

- **Chargement** : `Config.from_file(path)` ou `Config.create_for_file(path)`
- **Navigation** : `get(key, default)`, `set(key, value)`, `delete(key)`, `key?(key)`
- **Écriture** : `write` sauvegarde en YAML (avec préservation des références plugins)
- **Plugins** : résolution automatique par préfixes (`file:`, `builder:`, `readfile:`, `vars:`)
- **Validation** : clés normalisées, chemins vérifiés, références croisées

### 3.4 Plugins de configuration (`lib/elx_app/plugins/`)

Système d'extension par préfixes :

| Plugin | Préfixe | Description | Écriture |
|--------|---------|-------------|----------|
| `FileLoaderPlugin` | `file:` | Charge une section depuis un fichier YAML | Oui |
| `BuilderPlugin` | `builder:` | Construit un mapping depuis un glob de fichiers YAML | Non |
| `ReaderPlugin` | `readfile:` | Lit le contenu d'un fichier texte | Non |
| `VarsLoaderPlugin` | `vars:` | Interpole des variables `{key}` depuis la config | Non |

**Avantages** :
- Extensible : nouveau plugin = nouvelle classe + enregistrement
- Transparent : l'utilisateur utilise `config.get("database.host")` sans savoir qu'un plugin est en lecture
- Persistant : les références plugins sont préservées dans `to_raw_h` et réécrites

### 3.5 Display (`lib/elx_app/display.rb`)

Sortie formatée avec niveaux de verbosité :

- **Niveaux** : DEBUG (0), VERBOSE (1), INFO (2), QUIET (3), CRITICAL (4)
- **Couleurs** : cyan, yellow, green, ivory, red (selon niveau)
- **Méthodes** : `debug`, `verbose`, `info`, `critical`, `quiet`
- **Formatage** : titres (1-3), listes, tables, notes
- **Formats** : texte (ASCII) ou Markdown
- **Report** : collecte de messages pour rapport différé

### 3.6 Generator (`lib/elx_app/generator.rb`)

Génération de contenu via Mustache :

- **Templates** : chargement depuis fichier
- **Partials** : détection automatique du dossier `partials/` ou chemin explicite
- **Données** : injection de `config.settings` dans la vue
- **Événements** : `before_render`, `after_render`

### 3.7 Cli / CliHelper (`lib/elx_app/cli.rb`, `lib/elx_app/cli_helper.rb`)

Exécution de commandes et pipelines :

- **Commandes** : `run(*command, **options)` avec capture stdout/stderr/status
- **Pipelines** : `pipeline(*commands)` avec `|`
- **Timeout** : support avec TERM puis KILL
- **Processus** : suivi des PIDs, cleanup gracieux
- **Logging** : via `Log.with_logging`

### 3.8 RootUtils (`lib/elx_app/root_utils.rb`)

Gestion de la relance sudo :

- **Détection** : `Process.uid.zero?` pour root
- **Relance** : construction d'une commande `sudo -H -- env ...` avec l'environnement Ruby/Bundler
- **Préservation** : `BUNDLE_GEMFILE`, `BUNDLE_PATH`, `BUNDLE_FROZEN`, `PATH`, `GEM_HOME`, `GEM_PATH`
- **Arguments** : préservation des arguments et load paths

### 3.9 PathUtils (`lib/elx_app/path_utils.rb`)

Utilitaires de chemins :

- **Validation** : nil, vide, type, null bytes
- **Vérification** : `path_readable?`, `path_writable?` (récursif)
- **Création** : `ensure_writable_file`, `ensure_writable_path`, `ensure_readable_path`
- **Conventions** : `config_path(app_name)`, `log_path(app_name)` avec support `BASE_PATH`/`LOG_PATH`
- **Protection** : détection de récursion infinie, limite de profondeur

### 3.10 Autres utilitaires

| Composant | Fichier | Description |
|-----------|---------|-------------|
| `Prompt` | `prompt.rb` | Prompts interactifs (yes?, select, ask) |
| `Log` | `log.rb` | Module de logging avec `with_logging` |
| `TextFiles` | `text_files.rb` | Détection de fichiers texte par extension/contenu |
| `FileSectionUpdater` | `file_section_updater.rb` | Remplacement de sections marquées |
| `YamlShow` | `yaml_show.rb` | Affichage YAML coloré |
| `Configurator` | `configurator.rb` | Configuration interactive |
| `TemplateView` | `template_view.rb` | Vue Mustache avec partials |
| `FileDataReader` | `file_data_reader.rb` | Lecture après `__END__` |

---

## 4. Exécutables inclus

### 4.1 `create_app`

Générateur de skeleton d'application ElxApp :

- **Options** : `--path` pour le répertoire cible
- **Configuration interactive** : nom, usage, type d'options, type de config
- **Génération** : `lib/{app}/app.rb`, `options.rb`, `config.rb`, `exe/{app}`
- **Validation** : nom d'application, chemins non existants

### 4.2 `gem_to_markdown`

Export de sources gem vers Markdown :

- **Sélections** : `spec`, `lib`, `exe`, `gem` (défaut)
- **Sorties** : arborescence de fichiers `.md` ou fichier unique (`-s`)
- **Options** : `--gem-path`, `--path`, `--single-file`
- **Filtrage** : exclusion des fichiers ignorés par Git

### 4.3 `update_file_section`

Remplacement de sections marquées dans un fichier texte :

- **Markers** : `# BEGIN {section}` / `# END {section}` (préfixe configurable)
- **Contenu** : depuis fichier (`-r`) ou stdin (`-r -`)
- **Options** : `--section-name`, `--section-prefix`, `--read-from`

---

## 5. Tests et qualité

### 5.1 Tests RSpec

~20 fichiers de spec couvrant :

- `application_spec.rb` : cycle de vie, parsing, validation
- `config_spec.rb` : navigation, plugins, écriture
- `options_spec.rb` : options génériques et spécifiques
- `display_spec.rb` : verbosité, couleurs, formatage
- `cli_spec.rb` : commandes, pipelines, timeout
- `generator_spec.rb` : rendu Mustache
- `plugin_spec.rb` : plugins de configuration
- `path_utils_spec.rb` / `path_utils_coverage_spec.rb` : validation, récursion
- `root_utils_spec.rb` : sudo, environnement
- `spec/exe/gem_to_markdown_spec.rb`, `spec/exe/sudo_run_spec.rb` : exécutables
- `spec/exe/create_app_spec.rb`, `spec/exe/update_file_section_spec.rb` : exécutables
  (ajoutés le 2026-10-01, voir §8.3)
- Et plus...

**Résultat du 2026-10-03** : `bundle exec rspec` → **407 examples, 0 failures** *(404 le 2026-10-01, voir §8.3)*.

### 5.2 Chiffres clés

| Métrique | Valeur |
|----------|--------|
| Fichiers `lib/*.rb` | 31 (~3 152 lignes) |
| Fichiers de spec | 28 (~4 114 lignes, soit plus que le code source) |
| Exemples RSpec | 407, 0 failure |
| Couverture de lignes | **95,78 %** (1 655/1 728 lignes, 31 fichiers instrumentés) |
| RuboCop | **68 fichiers inspectés, 0 offense** |
| Fichiers empaquetés (`Manifest.txt`) | 37 |
| Exécutables livrés | 3 |

### 5.3 Couverture (SimpleCov)

- **Outils** : SimpleCov + simplecov-console, résultats dans `coverage/` (`index.html`, `coverage.json`)
- **Fichiers à 100 %** : 22 sur 31 instrumentés
- **Points faibles** : `template_view.rb` (79 %), `config.rb` (81,6 %), `exe/gem_to_markdown` (82,6 %),
  puis `exe/create_app` (97,8 % — seul le bloc `if $PROGRAM_NAME == __FILE__` échappe aux specs)
- **Non instrumentés** (jamais chargés par la suite) : `lib/elx_app/file_data_reader.rb`,
  `lib/elx_app/version.rb`, `lib/elx_app/__generator.rb`

### 5.4 Qualité du code

- **RuboCop** : intégré au Rakefile, `NewCops: enable`, plugins rubocop-rspec + rubocop-rake, **0 offense** (vérifié le 2026-10-01)
- **YARD** : documentation des classes et méthodes (tâche `rake doc`)
- **frozen_string_literal** : présent dans tous les fichiers
- **Copyright** : présent dans tous les fichiers source
- **Dette** : `.rubocop_todo.yml` fait **181 lignes** — à réduire progressivement

---

## 6. Historique et maturité

### 6.1 Versions récentes

| Version | Date | Points clés |
|---------|------|-------------|
| 0.5.4 | 2026-09-30 | Relance sudo avec Ruby/Bundler courant, préservation des arguments |
| 0.5.3 | 2026-09-29 | Exports Markdown structurés, exclusion Git, exemple hello_app |
| 0.5.2 | 2026-08-22 | Arborescence Markdown, sélections multiples, options `-s` |
| 0.5.1 | 2026-08-21 | Mise à jour Gemstash, ignore script Codex |
| 0.5.0 | 2026-08-17 | Cycle de vie sans effets de bord, ExitError, capacités des plugins |
| 0.4.3 | 2025-10-22 | Fix validate, commentaires regex |
| 0.4.2 | 2025-10-12 | Amélioration VarsLoaderPlugin, BuilderPlugin |
| 0.4.1 | 2025-09-28 | Refactor Options, suppression BaseOption |
| 0.4.0 | 2025-09-24 | Introduction du système de plugins |

### 6.2 Progrès notables

- **0.4.0** : Passage à un système de plugins de configuration extensible
- **0.5.0** : Cycle de vie sans effets de bord, gestion d'erreurs structurée
- **0.5.2** : Exports Markdown structurés pour documentation
- **0.5.4** : Gestion sudo/Bundler robuste pour développement

### 6.3 Bonnes pratiques observées

- Hiérarchie d'exceptions structurée (`Error` → `ConfigurationError` → `PluginError`)
- Autoload pour performance
- Documentation YARD complète
- Tests RSpec complets
- `frozen_string_literal` systématique
- Copyright dans tous les fichiers

---

## 7. Points forts

1. **Architecture plugin extensible** : système de plugins de configuration par préfixes, facile à étendre
2. **API cohérente et documentée** : YARD, exemples, README clair
3. **Tests complets** : 28 fichiers de spec, couverture 95,78 %
4. **Système de logs et de sortie riche** : Display avec verbosité, couleurs, formats
5. **Gestion sudo/Bundler bien pensée** : RootUtils préserve l'environnement
6. **Cycle de vie prévisible** : `parse → validate → run` avec événements
7. **Utilitaires réutilisables** : PathUtils, TextFiles, FileSectionUpdater, etc.

---

## 8. Points d'attention / opportunités d'amélioration

### 8.1 Nettoyage du dépôt — ✅ effectué le 2026-10-01

**30 entrées** archivées dans `__ATTIC__/` (arborescence de la racine conservée) :

- `__grok/` : notes diverses
- `__demo/` : anciennes démos
- `__md/` : anciens exports Markdown
- `__cfg_demo/`, `__gem_doc/`, `__prompts/` : démos cfg, documentation gem, prompts
- `__installed_gems_initial.txt` : liste des gems installées
- `__bof`, `__generator.rb`, `__snippet_module.rb`, `__template_view.rb` : fichiers temporaires
- `__trae_*.diff` : patches temporaires
- `__test_symlinks.rb`, `__testing__.log` : tests temporaires
- `__00_performance_review.md` : note de performance
- `__missing_coverage_for_config_loader.png` : capture d'écran
- `codex-session-*.md` : session Codex
- `.resume_codex.sh` : script de reprise Codex
- `elx_app-*.gem.md`, `elx_app-*.lib.md`, `elx_app-*.spec.md`, `elx_app-*.exe.md` : anciens exports

**Validation** : aucun fichier référencé dans `Manifest.txt` ni dans le code ; aucun tracké par git.
`bundle exec rspec` → 355 examples, 0 failures · `rubocop` → 0 offense *(constaté le 2026-10-01
lors du nettoyage ; chiffres réactualisés en §5.2 après ajout des specs §8.3)*.

> **Note** : le pattern `__*` du `.gitignore` couvre `__ATTIC__/` — cet archive est donc
> **locale uniquement** et ne sera jamais committée. Pour un backup durable, la copier
> hors du dépôt ou la versionner explicitement.

### 8.2 Packaging

- **Rassurant** : `Manifest.txt` (37 fichiers) ne référençait aucun résidu déplacé — le
  contenu du gem `elx_app-0.5.4` est inchangé par le nettoyage.
- À terme : scripter la génération de `Manifest.txt` (aujourd'hui maintenu à la main).

### 8.3 Couverture de tests — ✅ specs `exe/` ajoutées le 2026-10-01

- Taux mesuré : **95,72 %** (contre 95,16 % avant) — s'assurer qu'il reste ≥ 95 % avec les
  nouvelles fonctionnalités
- **Ajouts du 2026-10-01** : `spec/exe/create_app_spec.rb` (33 exemples) et
  `spec/exe/update_file_section_spec.rb` (16 exemples), portant la suite de **355 à 404 exemples**
  - `exe/create_app` : **97,8 %** (136/139 lignes) — génération complète (squelette, kinds
    d'`Options`/`Config`, mode dépôt `examples/created_apps`, prompts, refus de nom/surcharge),
    + tests unitaires de `CreateAppScaffold`, `CreateAppConfigurator` et `Configurator`
  - `exe/update_file_section` : **100 %** — création/remplacement de section, préfixe custom,
    lecture fichier/stdin, validations d'options, + point d'entrée `main` (succès et erreurs)
  - `lib/elx_app/configurator.rb` : **100 %** (désormais instrumenté, +25 lignes dans le dénominateur)
  - Seul résidu non couvert sur `create_app` : le bloc `if $PROGRAM_NAME == __FILE__`
    (3 lignes), comme pour `gem_to_markdown`
- Fichiers toujours non instrumentés : `lib/elx_app/file_data_reader.rb`, `lib/elx_app/version.rb`,
  `lib/elx_app/__generator.rb` (jamais chargés)
- Fichiers les plus faibles : `template_view.rb` (79 %), `config.rb` (81,6 %)

### 8.4 Documentation

- `sig/elx_app.rbs` présent mais quasi vide (seule la constante `VERSION` y figure) et non mentionné dans le README
- Ajouter des instructions de contribution (`CONTRIBUTING.md`)
- Documenter le processus de release (CHANGELOG.md à tenir à jour systématiquement)

### 8.5 Code

- ✅ **Namespace global pollué** — corrigé le 2026-10-02 : `QuickLog` et `NilLog` sont
  désormais `ElxApp::QuickLog` et `ElxApp::NilLog` (toujours dans `lib/elx_app/log.rb`),
  et `TfDemo` a été déplacé hors de `lib/elx_app/text_files.rb` vers
  `spec/support/tf_demo.rb` (`ElxApp::TfDemo`, chargé automatiquement par `spec_helper`)
  — suite toujours verte (404 examples, 0 failure), couverture 95,71 % (1652/1726,
  5 lignes de `TfDemo` sorties du dénominateur de `lib/`)
- ✅ **Incohérence d'exceptions** — corrigé le 2026-10-02 : plus aucun `raise "chaîne"`
  (→ `RuntimeError`) dans `lib/`, donc tout est désormais intercepté par les
  `rescue ElxApp::Error` — `plugins/builder.rb`, `plugins/reader.rb`,
  `plugins/file_loader.rb` et `plugins/vars_loader.rb` lèvent `InvalidKeyError`
  (clé invalide / sous-clé sur une feuille) et `PluginError` (variables non résolues),
  `config.rb` lève `FileNotWritableError` (écriture refusée) et `ConfigParseError`
  (YAML illisible ou ne pointant pas vers un Hash — exception ajoutée dans
  `lib/elx_app.rb`) ; les specs associées assertent désormais sur ces classes
- ✅ **Code commenté résiduel** — supprimé le 2026-10-02 : l'implémentation commentée
  de `TemplateView#[]=` (`template_view.rb` lignes 30-32)
- ✅ **`YamlShow`** — fiabilisé et documenté le 2026-10-02 : `split(": ", 2)` dans
  `parse_key_value` (les valeurs contenant `: ` ne sont plus tronquées), en-tête de
  scal bloc en fin de document traité comme une clé (avant : `NoMethodError`), une
  ligne non reconnue n'est plus imprimée deux fois, et les règles de tokenisation —
  et leur limite, usage affichage uniquement, `YAML.safe_load` pour tout traitement
  réel — sont documentées en tête de classe ; specs de non-régression ajoutées
  — état final : 407 examples, 0 failure, 0 offense RuboCop, couverture 95,78 % (1655/1728)
- **Dette RuboCop** : `.rubocop_todo.yml` fait **181 lignes** — à réduire progressivement
- **Pas de CI** : envisager GitHub Actions (ou équivalent) pour automatiser tests + rubocop

---

## 9. Recommandations

**Priorité haute**

1. ✅ **Nettoyer le dépôt** — fait le 2026-10-01 (30 entrées archivées dans `__ATTIC__/`, voir §8.1)
2. ✅ **Vérifier la couverture** — fait : 95,78 %, 407 examples, 0 failure (voir §5.2)
3. ✅ **Ajouter des specs pour `create_app` et `update_file_section`** — fait le 2026-10-01 :
   49 exemples ajoutés, couverture portée à 95,72 % (§8.3)
4. ✅ **Corriger l'incohérence d'exceptions** — fait le 2026-10-02 : `raise "chaîne"`
   remplacés par `InvalidKeyError`, `PluginError`, `FileNotWritableError` et le nouveau
   `ConfigParseError` (§8.5)

**Priorité moyenne**

5. **Documenter la couverture** : ajouter le taux de couverture dans le README
6. **Ajouter un CONTRIBUTING.md** : instructions pour les contributeurs
7. **Documenter RBS** : mentionner `sig/elx_app.rbs` dans le README (ou le retirer s'il reste vide)
8. ✅ **Déplacer `QuickLog`/`NilLog`/`TfDemo`** hors du namespace global — fait le
   2026-10-02 : `ElxApp::QuickLog`/`ElxApp::NilLog` et `spec/support/tf_demo.rb` (§8.5)
9. **Mettre en place une CI** : automatiser `bundle exec rake` (spec + rubocop)

**Priorité basse**

10. **Réduire `.rubocop_todo.yml`** (181 lignes de dette)
11. ✅ **Sécuriser les `raise` dans `config.rb`** et documenter le parsing `YamlShow`
    — fait le 2026-10-02 (§8.5)
12. **Envisager une version 1.0** : le projet est mature, une version 1.0 pourrait être envisagée

**À committer** : ce rapport (`RAPPORT_ANALYSE.md`, mise à jour 2026-10-03).

---

## 10. Conclusion

ElxApp est un framework Ruby CLI bien conçu, mature et maintenu. Son architecture plugin extensible, sa documentation complète et ses tests solides (407 exemples, 95,78 % de couverture, 0 offense RuboCop) en font une base fiable pour développer des applications en ligne de commande.

Le nettoyage du dépôt (§8.1) a été effectué et validé : les 30 résidus de développement sont archivés dans `__ATTIC__/`, le contenu du gem est inchangé et la suite de tests reste verte. Les deux exécutables (`create_app`, `update_file_section`) sont désormais couverts par des specs dédiées, ce qui fait passer la couverture de 95,16 % à 95,72 %.

Les améliorations restantes sont ciblées : cohérence de la hiérarchie d'exceptions, documentation (README, CONTRIBUTING, RBS) et mise en place d'une CI. Aucun de ces points ne remet en cause l'architecture ou la qualité globale du code.

---

*Rapport généré le 2026-10-01 · Dernière mise à jour : 2026-10-03 (refactor §8.5 : namespace, exceptions typées, `YamlShow` + chiffres réactualisés)*
