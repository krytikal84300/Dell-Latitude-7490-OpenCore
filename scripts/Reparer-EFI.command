#!/bin/bash
# Reparer-EFI : verifie et repare l'EFI du disque interne (disk0s1)
# a partir de la cle OpenCore. Fait d'abord une sauvegarde complete.

echo "=== Reparation de l'EFI interne ==="
sudo -v || exit 1

sudo diskutil mount disk0s1 >/dev/null
sudo diskutil mount OPENCORE >/dev/null 2>&1
I=$(diskutil info disk0s1 | sed -n 's/.*Mount Point: *//p')/EFI/OC
K=/Volumes/OPENCORE/EFI/OC
[ -f "$I/config.plist" ] || { echo "ARRET : EFI interne introuvable ($I)"; exit 1; }
[ -d "$K/Kexts" ] || { echo "ARRET : cle OPENCORE introuvable, branche-la"; exit 1; }

# 1. Sauvegarde complete
S=~/Desktop/EFI-interne-sauvegarde-$(date +%Y%m%d-%H%M%S)
cp -R "$(dirname "$I")" "$S" && echo "1. Sauvegarde : $S" || { echo "ARRET : sauvegarde impossible"; exit 1; }

# 2. Remettre les plugins manquants depuis la cle
echo "2. Plugins manquants :"
for P in VoodooI2C.kext/Contents/PlugIns/VoodooI2CServices.kext VoodooPS2Controller.kext/Contents/PlugIns/VoodooPS2Keyboard.kext; do
  if [ ! -d "$I/Kexts/$P" ] && [ -d "$K/Kexts/$P" ]; then
    sudo cp -R "$K/Kexts/$P" "$I/Kexts/$P" && echo "   remis : $P"
  else
    echo "   deja present : $P"
  fi
done
# Autres fichiers presents dans la cle mais absents du disque (memes kexts)
for k in "$K"/Kexts/*.kext; do
  n=$(basename "$k"); [ -d "$I/Kexts/$n" ] || continue
  (cd "$k" && find . -type f) | while read -r f; do
    [ -e "$I/Kexts/$n/$f" ] || { sudo mkdir -p "$(dirname "$I/Kexts/$n/$f")"; sudo cp "$k/$f" "$I/Kexts/$n/$f" && echo "   remis : $n/$f"; }
  done
done

# 3. Verifier que tout ce que config.plist demande existe
echo "3. Verification de config.plist :"
PB=/usr/libexec/PlistBuddy; C="$I/config.plist"; KO=0
i=0
while B=$($PB -c "Print :Kernel:Add:$i:BundlePath" "$C" 2>/dev/null); do
  E=$($PB -c "Print :Kernel:Add:$i:Enabled" "$C"); X=$($PB -c "Print :Kernel:Add:$i:ExecutablePath" "$C"); L=$($PB -c "Print :Kernel:Add:$i:PlistPath" "$C")
  if [ "$E" = "true" ]; then
    [ -f "$I/Kexts/$B/$L" ] || { echo "   MANQUE : $B/$L"; KO=1; }
    [ -z "$X" ] || [ -f "$I/Kexts/$B/$X" ] || { echo "   MANQUE : $B/$X"; KO=1; }
  fi
  i=$((i+1))
done
echo "   $i extensions declarees"
i=0
while P=$($PB -c "Print :ACPI:Add:$i:Path" "$C" 2>/dev/null); do
  [ "$($PB -c "Print :ACPI:Add:$i:Enabled" "$C")" = "true" ] && { [ -f "$I/ACPI/$P" ] || { echo "   MANQUE : ACPI/$P"; KO=1; }; }
  i=$((i+1))
done
i=0
while P=$($PB -c "Print :UEFI:Drivers:$i:Path" "$C" 2>/dev/null); do
  [ "$($PB -c "Print :UEFI:Drivers:$i:Enabled" "$C")" = "true" ] && { [ -f "$I/Drivers/$P" ] || { echo "   MANQUE : Drivers/$P"; KO=1; }; }
  i=$((i+1))
done
i=0
while P=$($PB -c "Print :Misc:Tools:$i:Path" "$C" 2>/dev/null); do
  [ "$($PB -c "Print :Misc:Tools:$i:Enabled" "$C")" = "true" ] && { [ -f "$I/Tools/$P" ] || { echo "   MANQUE : Tools/$P"; KO=1; }; }
  i=$((i+1))
done

# 4. Extensions Broadcom : comparer avec les originaux
echo "4. Extensions Broadcom :"
while read -r SUM F; do
  if [ -f "$I/Kexts/$F" ]; then
    [ "$(md5 -q "$I/Kexts/$F")" = "$SUM" ] && echo "   OK : $F" || { echo "   ABIME : $F"; KO=1; }
  else
    echo "   MANQUE : $F"; KO=1
  fi
done <<'EOF'
d48da6a6be48f39b4dd5f42acc201733 BrcmPatchRAM3.kext/Contents/MacOS/BrcmPatchRAM3
650895e599eac4f08cf1b94c4251ebb5 BrcmFirmwareData.kext/Contents/MacOS/BrcmFirmwareData
fa0cc34af4ce8792287cb1fcad59c66e IOSkywalkFamily.kext/Contents/MacOS/IOSkywalkFamily
81fd778bd169725727e5fa1253c99ac9 AirportBrcmFixup.kext/Contents/MacOS/AirportBrcmFixup
47cd05254b0c4e7923d724ad1ae5202c IO80211FamilyLegacy.kext/Contents/PlugIns/AirPortBrcmNIC.kext/Contents/MacOS/AirPortBrcmNIC
b6af7a436e029406d334e5a23aeee456 IO80211FamilyLegacy.kext/Contents/MacOS/IO80211FamilyLegacy
EOF
[ -d "$I/Kexts/AirportBrcmFixup.kext/Contents/PlugIns/AirPortBrcmNIC_Injector.kext" ] && echo "   OK : AirPortBrcmNIC_Injector" || { echo "   MANQUE : AirPortBrcmNIC_Injector"; KO=1; }

plutil -lint -s "$C" && echo "5. config.plist valide"
echo
[ $KO = 0 ] && echo "=== TERMINE : rien ne manque. Redemarre SANS la cle et choisis macOS. ===" \
            || echo "=== TERMINE AVEC DES MANQUES : envoie-moi cet ecran. ==="
