#!/bin/bash
# Déploie l'application sur l'hébergement o2switch.
#
# À lancer depuis le terminal o2switch, dans un clone du dépôt situé hors du
# dossier web (ex. ~/depots/rupture) :
#
#   scripts/deployer-o2switch.sh ~/rupture.mondomaine.fr
#
# Étapes : mise à jour de main, npm ci, build Vite, puis copie de dist/ dans le
# dossier du site. Le contenu de ce dossier est remplacé : tout ce qui n'est pas
# dans dist/ y est supprimé, il doit donc être réservé à l'application.

# Tout le script est dans une fonction : bash la lit en entier avant de
# l'exécuter, ce qui évite les surprises quand `git pull` modifie ce fichier
# en cours de route.
main() {
  set -euo pipefail

  local destination="${1:-}"
  if [[ -z "$destination" ]]; then
    echo "Usage : $0 <dossier du site>   (ex. ~/rupture.mondomaine.fr)" >&2
    exit 1
  fi
  if [[ ! -d "$destination" ]]; then
    echo "Le dossier $destination n'existe pas." >&2
    exit 1
  fi
  destination="$(cd "$destination" && pwd)"
  if [[ "$destination" == "$HOME" || "$destination" == "$HOME/public_html" ]]; then
    echo "Refus de déployer dans $destination : son contenu serait effacé." >&2
    echo "Utilise un dossier réservé à l'application (ex. le dossier d'un sous-domaine)." >&2
    exit 1
  fi

  cd "$(dirname "$0")/.."

  if [[ "$(git branch --show-current)" != "main" ]]; then
    echo "Le clone doit être sur la branche main." >&2
    exit 1
  fi
  if [[ -n "$(git status --porcelain)" ]]; then
    echo "Le clone contient des modifications locales, le build serait marqué -dirty :" >&2
    git status --short >&2
    exit 1
  fi

  activer_node

  echo "→ Mise à jour de main"
  git pull --ff-only

  echo "→ Installation des dépendances"
  npm ci --no-audit --no-fund

  echo "→ Build"
  npm run build

  echo "→ Copie vers $destination"
  rsync -a --delete dist/ "$destination/"

  echo "✓ Déployé : $(git describe --always --dirty)"
}

# Vite exige Node ^20.19 ou >=22.12. Si le Node du PATH ne convient pas, on
# cherche la version la plus récente parmi celles fournies par CloudLinux.
activer_node() {
  if node_compatible node; then
    echo "→ Node $(node -v)"
    return
  fi

  local bin
  for bin in $(ls -d /opt/alt/alt-nodejs*/root/usr/bin 2>/dev/null | sort -rV); do
    if node_compatible "$bin/node"; then
      export PATH="$bin:$PATH"
      echo "→ Node $(node -v) ($bin)"
      return
    fi
  done

  echo "Aucun Node compatible trouvé (Vite exige ^20.19 ou >=22.12)." >&2
  echo "Active-en un via cPanel > Setup Node.js App, puis relance le script." >&2
  exit 1
}

node_compatible() {
  command -v "$1" > /dev/null 2>&1 || return 1
  "$1" -e '
    const [maj, min] = process.versions.node.split(".").map(Number);
    process.exit((maj === 20 && min >= 19) || (maj === 22 && min >= 12) || maj > 22 ? 0 : 1);
  '
}

main "$@"
