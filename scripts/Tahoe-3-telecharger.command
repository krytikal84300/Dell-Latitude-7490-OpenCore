#!/bin/bash
# Télécharge l'installateur de macOS Tahoe depuis les serveurs d'Apple avec mist-cli
# (outil libre de ninxsoft, signé et notarisé par Apple), puis l'ouvre.

arret() { echo; echo "ARRÊT : $1"; exit 1; }

echo "=== Téléchargement de macOS Tahoe ==="
echo
[ "$(uname)" = "Darwin" ] || arret "ce script doit être lancé sous macOS."
echo "Ton mot de passe de session va être demandé (il ne s'affiche pas quand tu le tapes)."
sudo -v || arret "mot de passe refusé."
# garder sudo actif pendant le long téléchargement
( while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done ) 2>/dev/null &

# 1. Vérifier le volume Tahoe
[ -d /Volumes/Tahoe ] || arret "le volume Tahoe n'existe pas. Relance d'abord Tahoe-2-installer.command."

# 2. Installer mist-cli s'il n'est pas déjà là
MIST=$(command -v mist || true)
[ -z "$MIST" ] && [ -x /usr/local/bin/mist ] && MIST=/usr/local/bin/mist
if [ -z "$MIST" ]; then
    echo "Recherche de la dernière version de mist-cli..."
    URL=$(curl -fsSL https://api.github.com/repos/ninxsoft/mist-cli/releases/latest | grep -o '"browser_download_url": *"[^"]*\.pkg"' | head -n 1 | sed 's/.*"\(https[^"]*\)"/\1/')
    [ -n "$URL" ] || arret "lien de téléchargement de mist-cli introuvable (connexion Internet ?)."
    T=$(mktemp -d)
    echo "Téléchargement : $URL"
    curl -fsSL -o "$T/mist.pkg" "$URL" || arret "téléchargement de mist-cli impossible."
    pkgutil --check-signature "$T/mist.pkg" | grep -q "Developer ID Installer" || arret "le paquet mist-cli n'est pas signé correctement."
    sudo installer -pkg "$T/mist.pkg" -target / >/dev/null || arret "installation de mist-cli impossible."
    rm -rf "$T"
    MIST=/usr/local/bin/mist
    [ -x "$MIST" ] || arret "mist-cli installé mais introuvable."
fi
echo "mist-cli prêt : $MIST"

# 3. Lister les versions de Tahoe disponibles
echo
echo "Versions de macOS Tahoe proposées par Apple :"
sudo "$MIST" list installer "Tahoe" || arret "impossible d'obtenir la liste (voir le message ci-dessus)."

# 4. Télécharger la plus récente au format Application, dans /Applications
APP=$(ls -d /Applications/*Tahoe*.app 2>/dev/null | head -n 1)
if [ -z "$APP" ]; then
    echo
    echo "Téléchargement de l'installateur (environ 15 Go, de 10 minutes à plus d'une heure)."
    echo "Laisse cette fenêtre ouverte."
    sudo "$MIST" download installer "Tahoe" application --output-directory /Applications || arret "téléchargement échoué (voir le message ci-dessus). Relance le script."
    APP=$(ls -d /Applications/*Tahoe*.app 2>/dev/null | head -n 1)
    [ -n "$APP" ] || arret "installateur introuvable dans Applications après le téléchargement."
fi

echo
echo "TERMINÉ. L'installateur va s'ouvrir : $APP"
echo "Au choix du disque : « Afficher tous les disques », puis « Tahoe » (PAS « macOS »)."
echo "Pendant l'installation, dans OpenCore : « macOS Installer » tant qu'il existe, puis « Tahoe »."
open "$APP"
