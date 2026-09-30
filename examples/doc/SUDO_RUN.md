# Tester une application Ruby avec sudo avant publication

## Le problème

Avec mise ou rbenv, Ruby et les gems sont généralement installés pour l'utilisateur
de développement. Sur cette machine, Ruby est installé pour `dib` via mise, mais
root n'a pas son propre Ruby.

Une commande comme `sudo bundle exec ruby exe/mon_application` ne retrouve pas
nécessairement cet environnement : sudo filtre les variables et utilise un PATH
différent. Elle peut donc échouer avec `bundle: command not found`, utiliser un
autre Ruby ou ne pas trouver les gems attendues.

Installer Ruby séparément pour root ne suffit pas à partager les dépendances :
les chemins des gems et la configuration Bundler peuvent rester différents.

Enfin, cette commande n'enregistre pas le chemin d'installation pour les lancements
suivants :

```bash
BUNDLE_PATH="$PWD/vendor/bundle" bundle install
```

La variable ne s'applique qu'à cette commande. Sans configuration persistante,
un `bundle exec` ultérieur peut chercher les dépendances ailleurs.

## Préparer le projet en utilisateur

Depuis la racine du projet à tester, avec le Ruby de développement actif :

```bash
bundle config set --local path vendor/bundle
bundle install
bundle check
```

Bundler enregistre `BUNDLE_PATH: "vendor/bundle"` dans `.bundle/config`. Il n'est
plus nécessaire d'exporter `BUNDLE_PATH`. Ajouter `.bundle/` et `vendor/bundle/`
à `.gitignore` : ce sont des fichiers locaux, pas des sources à publier.

Installer les dépendances en utilisateur. Un `sudo bundle install` peut créer
des fichiers appartenant à root dans le projet et modifier le lockfile si une
résolution est nécessaire.

## Utiliser bin/sudo_run.sh

Dans le dépôt elx_app :

```bash
bin/sudo_run.sh examples/hello_app "Jean Dupont"
```

Depuis un autre projet, rester dans sa racine et appeler le script par son chemin :

```bash
cd /chemin/vers/mon_projet
/home/dib/src/oclane/elx_app/bin/sudo_run.sh exe/mon_application --name "Jean Dupont"
```

Le premier argument est un fichier Ruby, suivi de ses arguments. Passer les
arguments séparément, comme pour toute commande shell ; ne pas transmettre toute
la commande dans une seule chaîne. Les chemins contenant des espaces doivent être
entourés de guillemets. L'entrée standard reste disponible pour l'application.

Le script appartient au dépôt de développement elx_app et utilise son implémentation
locale de `RootUtils`. Il n'est pas un exécutable installé par la gemme. Dans le
projet cible, les dépendances sont celles de son propre Gemfile ; `-Ilib` permet de
charger son code local sans construire ni installer sa gemme.

## Comment fonctionne la relance

Le script démarre Bundler en utilisateur pour lire la configuration du projet, puis
utilise `ElxApp::RootUtils.sudo_command` pour construire une liste d'arguments :

- le chemin absolu du Ruby courant, obtenu via `RbConfig.ruby` ;
- le Bundler de la version active et le Gemfile du projet ;
- les chemins résolus des gems et du bundle, même sans `BUNDLE_PATH` exporté ;
- les chemins de chargement Ruby et les arguments originaux du programme.

sudo exécute cette commande avec `-H`, puis `env` transmet explicitement le contexte
Ruby/Bundler. Aucune configuration du shell de root n'est chargée et aucune détection
de mise ou rbenv n'est nécessaire. Root peut exécuter le Ruby de l'utilisateur sans
avoir sa propre installation.

`BUNDLE_FROZEN=true` est appliqué dès le lancement utilisateur et lors de la relance :
une incohérence entre le Gemfile et le lockfile produit une erreur, au lieu de
modifier le lockfile. Les autres variables d'environnement restent soumises à la
politique habituelle de sudo.

## Lien avec RootUtils et gestion des sorties

Une application qui inclut `ElxApp::RootUtils` peut directement appeler
`ensure_root_app(argv: ARGV)` : elle utilise le même constructeur de commande.
Le script sert également aux programmes sans élévation automatique et démarre
systématiquement la commande via sudo, y compris pour `--help`.

À l'inverse, `ensure_root_app` traite les options d'aide et de version avant
l'élévation. L'exécutable doit intercepter `ElxApp::ExitError` et appeler
`exit(e.status_code)` ; sinon, une sortie normale peut afficher une trace Ruby.
Voir [l'exemple complet RootUtils](ROOT_UTILS_DEMO.md).

## Vérifications et limites

Si le lancement échoue, vérifier d'abord `ruby --version`, `bundle check` et
`bundle config get path` dans le projet cible. Si le bundle est incomplet ou le
lockfile incohérent, corriger la configuration et relancer `bundle install` en
utilisateur avant de réessayer.

Les tests du script simulent sudo mais exécutent réellement la chaîne env, Ruby et
Bundler. Ils vérifient les arguments avec espaces, l'entrée standard et l'absence
de `BUNDLE_PATH` exporté. Ils ne valident pas la politique sudo de la machine.

Ce workflow exécute du code et des dépendances appartenant à l'utilisateur avec les
droits root ; il est destiné aux projets locaux de confiance. Les fichiers créés
par l'application, notamment les logs, peuvent appartenir à root. Pour une installation
permanente, utiliser un environnement Ruby et des dépendances administrés par root.
