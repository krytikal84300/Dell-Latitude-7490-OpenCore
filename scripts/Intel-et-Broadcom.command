#!/bin/bash
# Intel-et-Broadcom : remet les pilotes de la carte Intel (itlwm,
# IntelBluetoothFirmware, IntelBTPatcher) A COTE des pilotes Broadcom,
# puis installe HeliPort. Sauvegarde config.plist avant.

echo "=== Pilotes Intel + Broadcom ==="
sudo -v || exit 1
sudo diskutil mount disk0s1 >/dev/null
E=$(diskutil info disk0s1 | sed -n 's/.*Mount Point: *//p')/EFI
I="$E/OC"; C="$I/config.plist"; PB=/usr/libexec/PlistBuddy
[ -f "$C" ] || { echo "ARRET : EFI interne introuvable"; exit 1; }

B="$C.avant-intel-$(date +%Y%m%d-%H%M%S)"
sudo cp "$C" "$B" && echo "1. Sauvegarde : $B" || { echo "ARRET : sauvegarde impossible"; exit 1; }

sudo diskutil mount OPENCORE >/dev/null 2>&1
echo "2. Copie des extensions :"
for N in itlwm IntelBluetoothFirmware IntelBTPatcher; do
  if [ -d "$I/Kexts/$N.kext" ]; then echo "   deja la : $N"; continue; fi
  SRC=""
  for D in "$E/Kexts-Intel-retires" "/Volumes/OPENCORE/EFI/OC/Kexts"; do
    [ -d "$D/$N.kext" ] && { SRC="$D/$N.kext"; break; }
  done
  [ -n "$SRC" ] || { echo "ARRET : $N.kext introuvable (branche la cle OPENCORE)"; exit 1; }
  sudo cp -R "$SRC" "$I/Kexts/" && echo "   copie : $N (depuis $(dirname "$SRC"))"
done

echo "3. Declaration dans config.plist :"
for N in itlwm IntelBluetoothFirmware IntelBTPatcher; do
  i=0; FOUND=0
  while P=$($PB -c "Print :Kernel:Add:$i:BundlePath" "$C" 2>/dev/null); do
    [ "$P" = "$N.kext" ] && { FOUND=1; sudo $PB -c "Set :Kernel:Add:$i:Enabled true" "$C"; }
    i=$((i+1))
  done
  if [ $FOUND = 1 ]; then echo "   deja declare (active) : $N"; continue; fi
  X=$(defaults read "$I/Kexts/$N.kext/Contents/Info" CFBundleExecutable 2>/dev/null)
  sudo $PB -c "Add :Kernel:Add:$i dict" \
    -c "Add :Kernel:Add:$i:Arch string Any" \
    -c "Add :Kernel:Add:$i:BundlePath string $N.kext" \
    -c "Add :Kernel:Add:$i:Comment string $N" \
    -c "Add :Kernel:Add:$i:Enabled bool true" \
    -c "Add :Kernel:Add:$i:ExecutablePath string Contents/MacOS/$X" \
    -c "Add :Kernel:Add:$i:MaxKernel string" \
    -c "Add :Kernel:Add:$i:MinKernel string" \
    -c "Add :Kernel:Add:$i:PlistPath string Contents/Info.plist" "$C" \
    && echo "   ajoute : $N ($X)"
done

if ! plutil -lint -s "$C"; then
  sudo cp "$B" "$C"; echo "ARRET : config.plist invalide, sauvegarde remise"; exit 1
fi
echo "4. config.plist valide"

echo "5. HeliPort :"
if [ -d /Applications/HeliPort.app ]; then
  echo "   deja installe"
else
  T=$(mktemp -d)
  if curl -fsSL -o "$T/HeliPort.dmg" https://github.com/OpenIntelWireless/HeliPort/releases/latest/download/HeliPort.dmg; then
    V=$(hdiutil attach -nobrowse "$T/HeliPort.dmg" | tail -1 | sed 's/.*\(\/Volumes\/.*\)/\1/')
    cp -R "$V/HeliPort.app" /Applications/ && echo "   installe dans Applications"
    hdiutil detach "$V" >/dev/null
    xattr -dr com.apple.quarantine /Applications/HeliPort.app 2>/dev/null
  else
    echo "   telechargement impossible (Ethernet branche ?)"
  fi
  rm -rf "$T"
fi
osascript -e 'tell application "System Events" to if not (exists login item "HeliPort") then make login item at end with properties {path:"/Applications/HeliPort.app", hidden:false}' >/dev/null 2>&1 \
  && echo "   lance a l'ouverture de session"

echo
echo "=== TERMINE. Redemarre, puis ouvre HeliPort (icone en haut a droite). ==="
echo "Secours si macOS ne demarre plus : cle OPENCORE (F12), puis :"
echo "sudo diskutil mount disk0s1; sudo cp \"$B\" \"$C\""
