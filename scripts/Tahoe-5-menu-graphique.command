#!/bin/bash
# Remplace le menu OpenCore en texte par le menu graphique (OpenCanopy, avec icônes).
# Ajoute OpenCanopy.efi (OpenCore 1.0.8) et le dossier Resources (OcBinaryData d'Acidanthera)
# dans EFI/OC du disque interne, puis règle config.plist. Sauvegarde config.plist avant.
# Si le menu graphique ne se charge pas, OpenCore revient tout seul au menu texte.

OC_VERSION="1.0.8"
OC_URL="https://github.com/acidanthera/OpenCorePkg/releases/download/${OC_VERSION}/OpenCore-${OC_VERSION}-RELEASE.zip"
RES_URL="https://github.com/acidanthera/OcBinaryData/archive/refs/heads/master.zip"

arret() { echo; echo "ARRÊT : $1"; echo "Rien n'a été modifié, sauf mention contraire plus haut."; exit 1; }

echo "=== Menu OpenCore graphique ==="
echo
[ "$(uname)" = "Darwin" ] || arret "ce script doit être lancé sous macOS."
echo "Ton mot de passe de session va être demandé (il ne s'affiche pas quand tu le tapes)."
sudo -v || arret "mot de passe refusé."

[ -f /Volumes/EFI/EFI/OC/config.plist ] || sudo diskutil mount disk0s1 >/dev/null 2>&1
OC=/Volumes/EFI/EFI/OC
P=$OC/config.plist
[ -f "$P" ] || arret "je ne trouve pas EFI/OC/config.plist sur disk0s1."
plutil -lint "$P" >/dev/null || arret "config.plist n'est pas lisible par plutil."
VER=$(nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:opencore-version 2>/dev/null | awk '{print $2}')
echo "Version d'OpenCore qui a démarré ce Mac : ${VER:-inconnue}"
plutil -extract UEFI.Drivers raw -o - "$P" >/dev/null 2>&1 || arret "section UEFI > Drivers absente."

T=$(mktemp -d)
echo "Téléchargement d'OpenCore $OC_VERSION (pour OpenCanopy)..."
curl -fsSL -o "$T/oc.zip" "$OC_URL" || arret "téléchargement d'OpenCore impossible."
unzip -q -o "$T/oc.zip" X64/EFI/OC/Drivers/OpenCanopy.efi -d "$T/oc" || arret "OpenCanopy.efi introuvable dans l'archive."
echo "Téléchargement des icônes et polices (OcBinaryData)..."
curl -fsSL -o "$T/res.zip" "$RES_URL" || arret "téléchargement des ressources impossible."
unzip -q -o "$T/res.zip" -d "$T/res" || arret "archive des ressources illisible."
R="$T/res/OcBinaryData-master/Resources"
if [ "${VER:0:7}" != "REL-108" ]; then
    unzip -q -o "$T/oc.zip" X64/EFI/OC/OpenCore.efi -d "$T/oc"
    cmp -s "$T/oc/X64/EFI/OC/OpenCore.efi" "$OC/OpenCore.efi" || arret "l'OpenCore installé n'est pas la version $OC_VERSION (OpenCanopy doit avoir la même version). Envoie-moi la ligne « Version d'OpenCore » ci-dessus."
fi
[ -d "$R/Image/Acidanthera/GoldenGate" ] && [ -d "$R/Font" ] && [ -d "$R/Label" ] || arret "ressources incomplètes."

# Place libre sur la partition EFI (il faut environ 4 Mo)
LIBRE=$(df -k /Volumes/EFI | awk 'NR==2{print $4}')
[ "${LIBRE:-0}" -gt 8000 ] || arret "pas assez de place sur la partition EFI (${LIBRE} Ko libres)."

SAUVE="$P.avant-menu-$(date +%Y%m%d-%H%M%S)"
sudo cp "$P" "$SAUVE" || arret "impossible de sauvegarder config.plist."
echo "Copie de sauvegarde : $SAUVE"
remettre() { sudo cp "$SAUVE" "$P"; arret "$1 L'ancien config.plist a été remis."; }

# Copie des fichiers (Audio non copié : inutile ici)
sudo cp "$T/oc/X64/EFI/OC/Drivers/OpenCanopy.efi" "$OC/Drivers/" || arret "copie d'OpenCanopy.efi impossible."
[ -d "$OC/Resources" ] && sudo mv "$OC/Resources" "$OC/Resources.ancien-$(date +%Y%m%d-%H%M%S)"
sudo mkdir -p "$OC/Resources" && sudo cp -R "$R/Font" "$R/Image" "$R/Label" "$OC/Resources/" || arret "copie du dossier Resources impossible."
sudo mkdir -p "$OC/Resources/Audio"
echo "Fichiers copiés dans EFI/OC (Drivers/OpenCanopy.efi et Resources)."

# Déclarer OpenCanopy.efi dans UEFI > Drivers
N=$(plutil -extract UEFI.Drivers raw -o - "$P")
TROUVE=""
for ((i=0; i<N; i++)); do
    if plutil -extract "UEFI.Drivers.$i.Path" raw -o - "$P" 2>/dev/null | grep -qi "^OpenCanopy.efi$"; then TROUVE=$i; break; fi
    if plutil -extract "UEFI.Drivers.$i" raw -o - "$P" 2>/dev/null | grep -qi "^#*OpenCanopy.efi$"; then TROUVE="s$i"; break; fi
done
if [ -z "$TROUVE" ]; then
    if [ "$N" -gt 0 ] && plutil -extract UEFI.Drivers.0.Path raw -o - "$P" >/dev/null 2>&1; then
        sudo plutil -insert UEFI.Drivers -xml '<dict><key>Arguments</key><string></string><key>Comment</key><string>Menu graphique</string><key>Enabled</key><true/><key>HideVerbose</key><false/><key>LoadEarly</key><false/><key>Path</key><string>OpenCanopy.efi</string></dict>' -append "$P" || remettre "ajout d'OpenCanopy dans Drivers impossible."
    else
        sudo plutil -insert UEFI.Drivers -string OpenCanopy.efi -append "$P" || remettre "ajout d'OpenCanopy dans Drivers impossible."
    fi
elif [ "${TROUVE:0:1}" = "s" ]; then
    sudo plutil -replace "UEFI.Drivers.${TROUVE:1}" -string OpenCanopy.efi "$P" || remettre "activation d'OpenCanopy impossible."
else
    sudo plutil -replace "UEFI.Drivers.$TROUVE.Enabled" -bool YES "$P" || remettre "activation d'OpenCanopy impossible."
fi

# Réglages du menu
sudo plutil -replace Misc.Boot.PickerMode -string External "$P" || remettre "réglage PickerMode impossible."
sudo plutil -replace Misc.Boot.PickerAttributes -integer 17 "$P" || remettre "réglage PickerAttributes impossible."
sudo plutil -replace Misc.Boot.PickerVariant -string 'Acidanthera\GoldenGate' "$P" || remettre "réglage PickerVariant impossible."
plutil -lint "$P" >/dev/null || remettre "config.plist invalide après modification."
rm -rf "$T"

echo
echo "TERMINÉ."
echo "  PickerMode    : $(plutil -extract Misc.Boot.PickerMode raw -o - "$P")"
echo "  PickerVariant : $(plutil -extract Misc.Boot.PickerVariant raw -o - "$P")"
echo
echo "Redémarre : tu devrais voir des icônes au lieu de la liste en texte."
echo "Choix avec les flèches gauche/droite + Entrée (ou la souris/le pavé tactile)."
echo "Espace affiche toujours les entrées cachées (Reset NVRAM, récupérations)."
echo "Si le menu texte revient quand même, envoie une photo : rien n'est cassé."
