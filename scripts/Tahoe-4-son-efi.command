#!/bin/bash
# Prépare l'EFI pour réinstaller le son (AppleHDA) dans macOS Tahoe avec OCLP-Mod :
#  - SIP partiellement désactivé : csr-active-config = 03080000 (0x803)
#  - Secure Boot d'Apple désactivé : Misc > Security > SecureBootModel = Disabled
# Modifie uniquement EFI/OC/config.plist sur le disque interne, après en avoir fait une copie.

arret() { echo; echo "ARRÊT : $1"; echo "Rien n'a été modifié, sauf mention contraire plus haut."; exit 1; }
G="7C436110-AB2A-4BBB-A880-FE41995C9F82"

echo "=== Préparation de l'EFI pour le son de Tahoe ==="
echo
[ "$(uname)" = "Darwin" ] || arret "ce script doit être lancé sous macOS."
echo "Ton mot de passe de session va être demandé (il ne s'affiche pas quand tu le tapes)."
sudo -v || arret "mot de passe refusé."

[ -f /Volumes/EFI/EFI/OC/config.plist ] || sudo diskutil mount disk0s1 >/dev/null 2>&1
P=/Volumes/EFI/EFI/OC/config.plist
[ -f "$P" ] || arret "je ne trouve pas EFI/OC/config.plist sur la partition EFI du disque (disk0s1)."
plutil -lint "$P" >/dev/null || arret "config.plist n'est pas lisible par plutil."
plutil -extract "NVRAM.Add.$G" xml1 -o /dev/null "$P" 2>/dev/null || arret "section NVRAM > Add > $G absente."
plutil -extract Misc.Security.SecureBootModel raw -o - "$P" >/dev/null 2>&1 || arret "clé Misc > Security > SecureBootModel absente."

echo "Avant :"
echo "  SecureBootModel   : $(plutil -extract Misc.Security.SecureBootModel raw -o - "$P")"
echo "  csr-active-config : $(plutil -extract "NVRAM.Add.$G.csr-active-config" raw -o - "$P" 2>/dev/null | base64 -D 2>/dev/null | xxd -p)"

SAUVE="$P.avant-son-$(date +%Y%m%d-%H%M%S)"
sudo cp "$P" "$SAUVE" || arret "impossible de sauvegarder config.plist."
echo "Copie de sauvegarde : $SAUVE"

remettre() { sudo cp "$SAUVE" "$P"; arret "$1 L'ancien config.plist a été remis."; }

sudo plutil -replace "NVRAM.Add.$G.csr-active-config" -data "AwgAAA==" "$P" || remettre "modification de csr-active-config impossible."
sudo plutil -replace Misc.Security.SecureBootModel -string Disabled "$P" || remettre "modification de SecureBootModel impossible."

# Pour que le nouveau réglage SIP remplace l'ancien sans « Reset NVRAM »
NVRAM_OK=1
if plutil -extract "NVRAM.Delete.$G" xml1 -o - "$P" 2>/dev/null | grep -q "<string>csr-active-config</string>"; then
    :
elif ! sudo plutil -insert "NVRAM.Delete.$G" -string csr-active-config -append "$P" 2>/dev/null; then
    NVRAM_OK=0
fi
plutil -lint "$P" >/dev/null || remettre "config.plist invalide après modification."

echo
echo "TERMINÉ. Après :"
echo "  SecureBootModel   : $(plutil -extract Misc.Security.SecureBootModel raw -o - "$P")"
echo "  csr-active-config : $(plutil -extract "NVRAM.Add.$G.csr-active-config" raw -o - "$P" | base64 -D | xxd -p)"
echo
echo "À faire maintenant :"
if [ "$NVRAM_OK" = 0 ]; then
    echo "  1. Redémarre. Dans le menu OpenCore, appuie sur Espace et choisis « Reset NVRAM » une fois,"
    echo "     puis démarre Tahoe."
else
    echo "  1. Redémarre et démarre Tahoe."
fi
echo "  2. Dans le Terminal de Tahoe, tape : csrutil status"
echo "     Il doit indiquer une configuration personnalisée (Custom Configuration) ou « disabled »."
echo
echo "En cas de problème : démarre sur la clé USB (F12) et remets la sauvegarde"
echo "  ($SAUVE) à la place de config.plist."
