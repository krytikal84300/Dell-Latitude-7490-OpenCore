#!/bin/bash
# Prépare l'EFI pour la carte Wi-Fi/Bluetooth Broadcom BCM94352Z (DW1560) :
#  - retire les extensions Intel (itlwm, IntelBluetoothFirmware, IntelBTPatcher) -> rangées dans EFI/Kexts-Intel-retires
#  - ajoute AirportBrcmFixup (+ AirPortBrcmNIC_Injector), IOSkywalkFamily, IO80211FamilyLegacy (+ AirPortBrcmNIC),
#    BrcmFirmwareData, BrcmPatchRAM3 (BlueToolFixup est déjà présent)
#  - bloque l'IOSkywalkFamily de macOS (macOS 14 et plus) pour charger l'ancienne version, comme OpenCore Legacy Patcher
#  - désinstalle HeliPort du macOS où le script est lancé
# Sauvegarde config.plist avant. Le dossier « Broadcom » doit être à côté de ce script.

arret() { echo; echo "ARRÊT : $1"; echo "Rien n'a été modifié, sauf mention contraire plus haut."; exit 1; }
ICI="$(cd "$(dirname "$0")" && pwd)"
SRC="$ICI/Broadcom"
NOUVEAUX="AirportBrcmFixup.kext IOSkywalkFamily.kext IO80211FamilyLegacy.kext BrcmFirmwareData.kext BrcmPatchRAM3.kext"
INTEL="itlwm.kext IntelBluetoothFirmware.kext IntelBTPatcher.kext"

echo "=== Préparation de l'EFI pour la carte Broadcom BCM94352Z ==="
echo
[ "$(uname)" = "Darwin" ] || arret "ce script doit être lancé sous macOS."
for k in $NOUVEAUX; do [ -d "$SRC/$k" ] || arret "il manque $k dans le dossier Broadcom (à côté du script)."; done
echo "Ton mot de passe de session va être demandé (il ne s'affiche pas quand tu le tapes)."
sudo -v || arret "mot de passe refusé."

[ -f /Volumes/EFI/EFI/OC/config.plist ] || sudo diskutil mount disk0s1 >/dev/null 2>&1
OC=/Volumes/EFI/EFI/OC
P=$OC/config.plist
[ -f "$P" ] || arret "je ne trouve pas EFI/OC/config.plist sur disk0s1."
plutil -lint "$P" >/dev/null || arret "config.plist n'est pas lisible par plutil."
plutil -extract Kernel.Add raw -o - "$P" >/dev/null 2>&1 || arret "section Kernel > Add absente."
plutil -extract Kernel.Block raw -o - "$P" >/dev/null 2>&1 || arret "section Kernel > Block absente."

DATE=$(date +%Y%m%d-%H%M%S)
SAUVE="$P.avant-broadcom-$DATE"
RETIRES=/Volumes/EFI/EFI/Kexts-Intel-retires
sudo cp "$P" "$SAUVE" || arret "impossible de sauvegarder config.plist."
echo "Copie de sauvegarde : $SAUVE"

remettre() {
    sudo cp "$SAUVE" "$P"
    for k in $INTEL; do [ -d "$RETIRES/$k" ] && [ ! -d "$OC/Kexts/$k" ] && sudo mv "$RETIRES/$k" "$OC/Kexts/"; done
    arret "$1 L'ancien config.plist et les extensions Intel ont été remis."
}

# 1. Retirer les entrées Intel de Kernel > Add (en partant de la fin)
N=$(plutil -extract Kernel.Add raw -o - "$P")
for ((i=N-1; i>=0; i--)); do
    B=$(plutil -extract "Kernel.Add.$i.BundlePath" raw -o - "$P" 2>/dev/null)
    for k in $INTEL; do
        case "$B" in "$k"|"$k"/*) sudo plutil -remove "Kernel.Add.$i" "$P" || remettre "retrait de $B impossible."; echo "Retiré de config.plist : $B";; esac
    done
done
sudo mkdir -p "$RETIRES"
for k in $INTEL; do
    if [ -d "$OC/Kexts/$k" ]; then sudo rm -rf "$RETIRES/$k"; sudo mv "$OC/Kexts/$k" "$RETIRES/" || remettre "déplacement de $k impossible."; echo "Rangé dans EFI/Kexts-Intel-retires : $k"; fi
done

# 2. Copier les nouvelles extensions
for k in $NOUVEAUX; do
    sudo rm -rf "$OC/Kexts/$k"
    sudo cp -R "$SRC/$k" "$OC/Kexts/" || remettre "copie de $k impossible."
done
sudo xattr -rc "$OC/Kexts" 2>/dev/null
echo "Extensions Broadcom copiées dans EFI/OC/Kexts."

# 3. Déclarer les extensions (si absentes)
existe() { local n i; n=$(plutil -extract Kernel.Add raw -o - "$P"); for ((i=0;i<n;i++)); do [ "$(plutil -extract "Kernel.Add.$i.BundlePath" raw -o - "$P" 2>/dev/null)" = "$1" ] && return 0; done; return 1; }
ajoute() { # BundlePath ExecutablePath MinKernel Commentaire
    if existe "$1"; then
        local n i; n=$(plutil -extract Kernel.Add raw -o - "$P")
        for ((i=0;i<n;i++)); do [ "$(plutil -extract "Kernel.Add.$i.BundlePath" raw -o - "$P")" = "$1" ] && sudo plutil -replace "Kernel.Add.$i.Enabled" -bool YES "$P"; done
    else
        sudo plutil -insert Kernel.Add -xml "<dict><key>Arch</key><string>x86_64</string><key>BundlePath</key><string>$1</string><key>Comment</key><string>$4</string><key>Enabled</key><true/><key>ExecutablePath</key><string>$2</string><key>MaxKernel</key><string></string><key>MinKernel</key><string>$3</string><key>PlistPath</key><string>Contents/Info.plist</string></dict>" -append "$P" || remettre "ajout de $1 impossible."
    fi
    echo "Déclaré : $1"
}
ajoute AirportBrcmFixup.kext Contents/MacOS/AirportBrcmFixup "" "Broadcom Wi-Fi"
ajoute AirportBrcmFixup.kext/Contents/PlugIns/AirPortBrcmNIC_Injector.kext "" "" "BCM4352 (14e4:43b1)"
ajoute IOSkywalkFamily.kext Contents/MacOS/IOSkywalkFamily 23.0.0 "Ancien IOSkywalk (OCLP)"
ajoute IO80211FamilyLegacy.kext Contents/MacOS/IO80211FamilyLegacy 23.0.0 "Ancien IO80211 (OCLP)"
ajoute IO80211FamilyLegacy.kext/Contents/PlugIns/AirPortBrcmNIC.kext Contents/MacOS/AirPortBrcmNIC 23.0.0 "Pilote Broadcom (OCLP)"
ajoute BrcmFirmwareData.kext Contents/MacOS/BrcmFirmwareData "" "Bluetooth Broadcom"
ajoute BrcmPatchRAM3.kext Contents/MacOS/BrcmPatchRAM3 "" "Bluetooth Broadcom"
existe BlueToolFixup.kext || echo "ATTENTION : BlueToolFixup.kext n'est pas déclaré, le Bluetooth ne marchera pas."

# 4. Bloquer l'IOSkywalkFamily de macOS (si pas déjà fait)
NB=$(plutil -extract Kernel.Block raw -o - "$P"); BLOC=""
for ((i=0;i<NB;i++)); do [ "$(plutil -extract "Kernel.Block.$i.Identifier" raw -o - "$P" 2>/dev/null)" = "com.apple.iokit.IOSkywalkFamily" ] && BLOC=$i; done
if [ -n "$BLOC" ]; then
    sudo plutil -replace "Kernel.Block.$BLOC.Enabled" -bool YES "$P" || remettre "activation du blocage IOSkywalk impossible."
else
    sudo plutil -insert Kernel.Block -xml '<dict><key>Arch</key><string>Any</string><key>Comment</key><string>Allow IOSkywalk Downgrade</string><key>Enabled</key><true/><key>Identifier</key><string>com.apple.iokit.IOSkywalkFamily</string><key>MaxKernel</key><string></string><key>MinKernel</key><string>23.0.0</string><key>Strategy</key><string>Exclude</string></dict>' -append "$P" || remettre "ajout du blocage IOSkywalk impossible."
fi
echo "Blocage de l'IOSkywalkFamily de macOS : activé."

plutil -lint "$P" >/dev/null || remettre "config.plist invalide après modification."

# 5. Désinstaller HeliPort (dans ce macOS seulement)
if [ -d /Applications/HeliPort.app ]; then
    osascript -e 'quit app "HeliPort"' >/dev/null 2>&1
    osascript -e 'tell application "System Events" to delete (every login item whose name is "HeliPort")' >/dev/null 2>&1
    sudo rm -rf /Applications/HeliPort.app && echo "HeliPort désinstallé de ce macOS."
fi

echo
echo "TERMINÉ."
echo
echo "Après le redémarrage : plus de Wi-Fi (normal, la carte Intel n'a plus de pilote), l'Ethernet marche."
echo "Le jour où la carte Broadcom est montée : Bluetooth direct, puis patch Wi-Fi avec OCLP-Mod."
echo
echo "SI LE PC NE DÉMARRE PLUS : démarre sur la clé USB OpenCore (F12), ouvre le Terminal et tape :"
echo "  sudo diskutil mount disk0s1; sudo cp \"$SAUVE\" $P; sudo mv $RETIRES/*.kext $OC/Kexts/"
echo "Garde une photo de ces lignes."
