#!/bin/bash
# Étape 1 avant l'essai de macOS Tahoe :
# passe le modèle de Mac imité à MacBookPro16,1 (MacBook Pro 16" 2019, compatible Sequoia ET Tahoe),
# avec un numéro de série neuf généré par macserial (outil officiel d'OpenCore).
# Modifie uniquement EFI/OC/config.plist sur le disque interne, après en avoir fait une copie.

MODELE="${1:-MacBookPro16,1}"
OC_VERSION="1.0.8"
OC_URL="https://github.com/acidanthera/OpenCorePkg/releases/download/${OC_VERSION}/OpenCore-${OC_VERSION}-RELEASE.zip"

arret() { echo; echo "ARRÊT : $1"; echo "Rien n'a été modifié, sauf mention contraire plus haut."; exit 1; }

echo "=== Étape 1 : changement du modèle de Mac (pour Tahoe) ==="
echo
[ "$(uname)" = "Darwin" ] || arret "ce script doit être lancé sous macOS."

echo "Ton mot de passe de session va être demandé (il ne s'affiche pas quand tu le tapes)."
sudo -v || arret "mot de passe refusé."

# 1. Rendre visible la partition EFI du disque interne
if [ ! -f /Volumes/EFI/EFI/OC/config.plist ]; then
    sudo diskutil mount disk0s1 >/dev/null 2>&1
fi
P=/Volumes/EFI/EFI/OC/config.plist
[ -f "$P" ] || arret "je ne trouve pas EFI/OC/config.plist sur la partition EFI du disque (disk0s1)."
echo "Fichier trouvé : $P"

# 2. Vérifier la structure attendue
for k in SystemProductName SystemSerialNumber MLB SystemUUID; do
    plutil -extract "PlatformInfo.Generic.$k" raw -o - "$P" >/dev/null 2>&1 || arret "clé PlatformInfo > Generic > $k absente du config.plist."
done
ANCIEN=$(plutil -extract PlatformInfo.Generic.SystemProductName raw -o - "$P")
echo "Modèle actuel : $ANCIEN"
[ "$ANCIEN" = "$MODELE" ] && arret "le modèle est déjà $MODELE : cette étape est déjà faite."

# 3. Télécharger macserial (dans le zip officiel d'OpenCore)
T=$(mktemp -d)
echo "Téléchargement de macserial (OpenCore $OC_VERSION)..."
curl -fsSL -o "$T/oc.zip" "$OC_URL" || arret "téléchargement impossible (connexion Internet ?)."
unzip -q -o "$T/oc.zip" "Utilities/macserial/macserial" -d "$T" || arret "macserial absent du zip OpenCore."
MS="$T/Utilities/macserial/macserial"
xattr -c "$MS" 2>/dev/null; chmod +x "$MS"

# 4. Générer le numéro de série, le MLB et l'UUID
LIGNE=$("$MS" --model "$MODELE" --num 1 2>/dev/null | grep '|' | head -n 1)
SERIE=$(echo "$LIGNE" | awk -F'|' '{gsub(/ /,"",$1); print $1}')
MLB=$(echo "$LIGNE" | awk -F'|' '{gsub(/ /,"",$2); print $2}')
UUID=$(uuidgen)
[ ${#SERIE} -eq 12 ] && [ ${#MLB} -ge 13 ] || arret "macserial n'a pas donné de numéro valide ($LIGNE)."

# 5. Sauvegarde puis modification
SAUVE="$P.avant-tahoe-$(date +%Y%m%d-%H%M%S)"
sudo cp "$P" "$SAUVE" || arret "impossible de sauvegarder config.plist."
echo "Copie de sauvegarde : $SAUVE"
sudo plutil -replace PlatformInfo.Generic.SystemProductName -string "$MODELE" "$P" &&
sudo plutil -replace PlatformInfo.Generic.SystemSerialNumber -string "$SERIE" "$P" &&
sudo plutil -replace PlatformInfo.Generic.MLB -string "$MLB" "$P" &&
sudo plutil -replace PlatformInfo.Generic.SystemUUID -string "$UUID" "$P" || {
    sudo cp "$SAUVE" "$P"; arret "la modification a échoué, l'ancien config.plist a été remis."; }
plutil -lint "$P" >/dev/null || { sudo cp "$SAUVE" "$P"; arret "config.plist invalide après modification, l'ancien a été remis."; }
rm -rf "$T"

echo
echo "TERMINÉ."
echo "  Modèle          : $MODELE (avant : $ANCIEN)"
echo "  Numéro de série : $SERIE"
echo "  MLB             : $MLB"
echo
echo "À faire maintenant :"
echo "  1. Dans Safari, va sur https://checkcoverage.apple.com et tape le numéro $SERIE."
echo "     Il doit être déclaré NON VALIDE. S'il appartient à un vrai Mac, préviens Claude"
echo "     avant d'aller plus loin (on en générera un autre)."
echo "  2. Redémarre, choisis macOS dans OpenCore, et vérifie que Sequoia démarre bien."
echo "  3. Ensuite, lance Tahoe-2-installer.command."
echo
echo "En cas de problème au démarrage : démarre sur la clé USB (F12) et remets la sauvegarde"
echo "  ($SAUVE) à la place de config.plist."
