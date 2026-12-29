#!/bin/bash
# Étape 2 de l'essai de macOS Tahoe :
# crée un volume APFS « Tahoe » à côté de Sequoia (même conteneur, sans toucher à Windows),
# télécharge l'installateur complet de Tahoe depuis Apple et le lance.

arret() { echo; echo "ARRÊT : $1"; exit 1; }

echo "=== Étape 2 : volume Tahoe et installateur ==="
echo
[ "$(uname)" = "Darwin" ] || arret "ce script doit être lancé sous macOS."

MODELE=$(sysctl -n hw.model)
echo "Modèle de Mac vu par macOS : $MODELE"
case "$MODELE" in
    MacBookPro16,1|MacBookPro16,2|MacBookPro16,4) ;;
    *) arret "le modèle est $MODELE, que Tahoe ne prend pas en charge. Lance d'abord Tahoe-1-modele.command, puis redémarre." ;;
esac

echo "Ton mot de passe de session va être demandé (il ne s'affiche pas quand tu le tapes)."
sudo -v || arret "mot de passe refusé."

# 1. Volume Tahoe dans le conteneur APFS de Sequoia
if [ -d /Volumes/Tahoe ]; then
    echo "Le volume Tahoe existe déjà."
else
    CONT=$(diskutil info -plist / | plutil -extract APFSContainerReference raw -o - - 2>/dev/null)
    [ -n "$CONT" ] || arret "conteneur APFS de Sequoia introuvable."
    echo "Création du volume Tahoe dans $CONT (il partage l'espace libre avec Sequoia)..."
    sudo diskutil apfs addVolume "$CONT" APFS Tahoe >/dev/null || arret "création du volume impossible."
    [ -d /Volumes/Tahoe ] || arret "le volume Tahoe n'apparaît pas."
    echo "Volume Tahoe créé."
fi

# 2. Trouver la version de Tahoe la plus récente proposée par Apple
echo
echo "Recherche des installateurs proposés par Apple (une minute)..."
LISTE=$(softwareupdate --list-full-installers 2>/dev/null)
VERSION=$(echo "$LISTE" | grep -i "Title: macOS Tahoe" | sed -n 's/.*Version: \([0-9.]*\).*/\1/p' | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)
if [ -z "$VERSION" ]; then
    echo "$LISTE"
    arret "Apple ne propose pas Tahoe pour ce modèle (liste ci-dessus)."
fi
echo "Version trouvée : macOS Tahoe $VERSION"

# 3. Télécharger l'installateur complet (environ 15 Go)
APP=$(ls -d /Applications/*Tahoe*.app 2>/dev/null | head -n 1)
if [ -n "$APP" ]; then
    echo "Installateur déjà présent : $APP"
else
    echo "Téléchargement de l'installateur (environ 15 Go, de 10 minutes à plus d'une heure)..."
    sudo softwareupdate --fetch-full-installer --full-installer-version "$VERSION" || arret "téléchargement échoué. Relance le script."
    APP=$(ls -d /Applications/*Tahoe*.app 2>/dev/null | head -n 1)
    [ -n "$APP" ] || arret "installateur introuvable dans Applications après le téléchargement."
fi

echo
echo "TERMINÉ. L'installateur va s'ouvrir : $APP"
echo
echo "Dans l'installateur :"
echo "  - Continuer, accepter les conditions ;"
echo "  - au choix du disque, clique sur « Afficher tous les disques » et choisis « Tahoe »"
echo "    (PAS « macOS », qui est ton Sequoia)."
echo "Pendant l'installation, dans le menu OpenCore : « macOS Installer » tant qu'il existe, puis « Tahoe »."
open "$APP"
