# Dell Latitude 7490 – OpenCore (macOS Sequoia + Windows 11)

Multi-boot **macOS Sequoia + Windows 11 Pro** sur un **Dell Latitude 7490**, démarré par **OpenCore 1.0.8** installé sur le disque interne.
Le même EFI marche avec la carte Wi-Fi **Intel d'origine (8265)** comme avec une **Broadcom DW1560 (BCM94352Z)** : il suffit de changer la carte.

> 🤖 **Projet mené avec [Claude](https://claude.ai) (Anthropic), via Claude Code.** Claude a été le moteur de ce projet : diagnostics, configuration d'OpenCore, scripts, dépannage (jusqu'à la panne d'EFI causée par Windows) et rédaction de ce guide. Le propriétaire du PC a fait les manipulations, les tests et le montage du matériel.

> 🇬🇧 *French guide for a Dell Latitude 7490 Hackintosh (OpenCore 1.0.8, macOS Sequoia, dual boot with Windows 11). The EFI supports both the stock Intel 8265 card (itlwm + HeliPort) and a Broadcom DW1560 (native Wi-Fi + AirDrop after an OCLP-Mod root patch). Project driven by Claude (Anthropic) through Claude Code: diagnostics, OpenCore configuration, scripts, troubleshooting and this guide; the owner did the hands-on work and testing.*

---

## ⚠️ Avant tout

- **Générez vos propres numéros de série.** Dans `config.plist`, `SystemSerialNumber`, `MLB`, `SystemUUID` et `ROM` sont remplacés par `A-GENERER` et des zéros. Ne réutilisez **jamais** les numéros de quelqu'un d'autre : Apple les relie au compte iCloud. Le script `scripts/Tahoe-1-modele.command` les génère pour vous avec `macserial` (voir plus bas).
- Pour `ROM`, mettez l'**adresse MAC de votre carte Ethernet** (sans les deux-points).
- Ce dépôt est fourni tel quel, sans garantie. **Sauvegardez vos données** avant de toucher aux partitions.

---

## Matériel testé

| Élément | Détail |
|---|---|
| Modèle | Dell Latitude 7490, BIOS **1.42.0** |
| Processeur / graphique | Intel Core **7ᵉ génération** (Kaby Lake), Intel HD Graphics 620. *Les 7490 en 8ᵉ génération (Kaby Lake R, UHD 620) utilisent la même plateforme et devraient marcher avec le même EFI, mais n'ont pas été testés.* |
| Disque | SSD M.2 SATA (Micron 1100 256 Go) |
| Wi-Fi / Bluetooth | Intel 8265 d'origine **ou** Dell DW1560 (BCM94352Z) |
| Modèle de Mac imité | **MacBookPro16,1** (compatible Sonoma, Sequoia et Tahoe) |

## Ce qui marche

| Fonction | Intel 8265 | DW1560 (Broadcom) |
|---|---|---|
| Wi-Fi | ✅ avec **HeliPort** | ✅ natif, après le patch **OCLP-Mod** « BCM无线网卡 » |
| Bluetooth (souris, clavier) | ✅ | ✅ |
| AirDrop / Handoff | ❌ | ✅ sous Sequoia |
| Son (ALC256, `alcid=17`) | ✅ | ✅ |
| Clavier, pavé tactile, batterie, luminosité | ✅ | ✅ |
| Veille / réveil | ✅ (`hibernatemode 0`) | ✅ |
| Ethernet (IntelMausi) | ✅ | ✅ |
| Compte Apple / iCloud | ✅ avec vos propres numéros | ✅ |

**Ne marche pas / limites :**
- La sortie **VGA** du dock WD15 ne marche pas sous macOS.
- **Tahoe (macOS 26)** : démarre, mais AirDrop ne marche pas avec la puce Bluetooth BCM20702 de la DW1560, et chaque mise à jour efface les patchs OCLP-Mod (son, Wi-Fi). Sequoia est plus stable.
- La carte **Qualcomm** (QCNFA344A) n'a aucun pilote macOS.

---

## Réglages du BIOS (F2)

| Réglage | Valeur |
|---|---|
| System Configuration → **SATA Operation** | **AHCI** (prévenez Windows avant de changer, sinon il ne démarre plus) |
| Secure Boot → **Secure Boot Enable** | **Désactivé** |
| Virtualization Support → **VT for Direct I/O** | **Désactivé** |
| Security → **Intel SGX** | Disabled |
| Power Management → Wireless Radio Control | Décoché |
| Boot Sequence | **OpenCore** en premier (`\EFI\OC\OpenCore.efi`) |

---

## Contenu de l'EFI

**Extensions (Kexts) :** Lilu, VirtualSMC (+ SMCBatteryManager, SMCProcessor, SMCDellSensors), WhateverGreen, AppleALC, ECEnabler, IntelMausi, NVMeFix, RestrictEvents, VoodooPS2Controller, VoodooI2C + VoodooI2CHID, BlueToolFixup,
**Intel :** itlwm, IntelBluetoothFirmware, IntelBTPatcher,
**Broadcom :** AirportBrcmFixup, BrcmPatchRAM3, BrcmFirmwareData, IOSkywalkFamily, IO80211FamilyLegacy (+ AirPortBrcmNIC).

**Pilotes :** OpenRuntime, OpenHfsPlus, OpenCanopy (menu graphique, thème GoldenGate), ResetNvramEntry (`--preserve-boot`).

**Réglages notables de `config.plist` :**
- `boot-args` : `keepsyms=1 debug=0x100 alcid=17 amfi=0x80 brcmfx-aspm=0`
  - `amfi=0x80` : nécessaire aux patchs OCLP-Mod ;
  - `brcmfx-aspm=0` : coupe l'économie d'énergie PCIe de la Broadcom (évite que le Bluetooth décroche).
- `csr-active-config` = `03080000` et `SecureBootModel` = `Disabled` : nécessaires aux patchs OCLP-Mod.
- **Bluetooth** : `bluetoothExternalDongleFailed` (`00`) et `bluetoothInternalControllerInfo` (14 octets à zéro) dans `NVRAM > Add` et `Delete`, sous `7C436110-AB2A-4BBB-A880-FE41995C9F82`. Sans eux, BlueToolFixup 2.7+ ne démarre pas le Bluetooth (Intel comme Broadcom).
- `Kernel > Block` : `com.apple.iokit.IOSkywalkFamily` (MinKernel 23.0.0), pour charger l'ancienne version fournie dans l'EFI, comme le fait OpenCore Legacy Patcher.
- **Pas besoin de mappage USB** : le BIOS déclare déjà le port Bluetooth (HS07) comme interne.

> **IOSkywalkFamily et IO80211FamilyLegacy sont des fichiers d'Apple.** Ils ne sont pas inclus ici, et leurs lignes (ainsi que le `Kernel > Block`) sont **désactivées** dans le `config.plist` publié. Si vous utilisez une DW1560 sous Sonoma ou plus récent, récupérez-les dans les *payloads* d'[OpenCore Legacy Patcher](https://github.com/dortania/OpenCore-Legacy-Patcher) (ou d'OCLP-Mod), copiez-les dans `EFI/OC/Kexts`, puis réactivez ces quatre lignes. Avec la carte Intel, rien à faire.

---

## Installation (résumé)

1. **Windows d'abord** (ou déjà installé). Réduisez sa partition dans *Gestion des disques* pour laisser la place à macOS.
2. Créez une **clé USB OpenCore** : une clé en FAT32, avec le dossier `EFI` de ce dépôt et une image de récupération de Sequoia (`com.apple.recovery.boot`, obtenue avec `macrecovery.py` d'OpenCore).
3. **Générez vos numéros de série** (voir *Avant tout*) et l'adresse MAC dans `ROM`.
4. Démarrez sur la clé (**F12**), puis lancez la récupération. Dans *Utilitaire de disque*, formatez l'espace libre en **APFS**. **Ne touchez pas** aux partitions de Windows, et ne mettez pas de taille fixe.
5. Installez Sequoia. À chaque redémarrage, passez par la clé et choisissez **macOS Installer**, puis **macOS**.
6. Une fois sous macOS, copiez le dossier `EFI` sur la **partition EFI du disque interne** (`sudo diskutil mount disk0s1`), à côté du dossier `Microsoft` de Windows.
7. Dans le BIOS, ajoutez une entrée de démarrage vers `\EFI\OC\OpenCore.efi` et mettez-la en premier.
8. Dans le menu OpenCore, **Ctrl + Entrée** sur Sequoia pour qu'il démarre par défaut.

### Après l'installation

```bash
# Mises à jour automatiques de macOS coupées (elles effacent les patchs OCLP-Mod)
sudo softwareupdate --schedule off
# Veille fiable
sudo pmset -a hibernatemode 0 standby 0
# TRIM pour le SSD
sudo trimforce enable
```
- **Heure** : sous Windows, mettez macOS et Windows d'accord avec
  `reg add "HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation" /v RealTimeIsUniversal /t REG_DWORD /d 1 /f`
- **Clavier** : choisissez « Français – PC » dans *Réglages → Clavier* (la touche Windows sert de touche Cmd).

---

## Wi-Fi et Bluetooth

### Carte Intel 8265 (d'origine)
- **Bluetooth** : marche tout seul.
- **Wi-Fi** : installez **[HeliPort](https://github.com/OpenIntelWireless/HeliPort/releases)** et lancez-le à l'ouverture de session.
- Pas d'AirDrop ni de Handoff : le pilote Intel ne gère pas AWDL.

### Dell DW1560 (Broadcom BCM94352Z)
- **Bluetooth** : marche tout seul.
- **Wi-Fi + AirDrop** : installez **OCLP-Mod**, puis appliquez le patch **« 网卡: BCM无线网卡 »**, et redémarrez.
- Préférez une **vraie DW1560 Dell** (référence **06XRYC** ou **0VW3T3** sur l'étiquette). Une copie générique « BCM94352ZAE » vendue 8 € a figé **Windows** dès que le Wi-Fi était utilisé, même avec le pilote de Windows.
- **Pilote Windows** : l'installateur Dell refuse le 7490. Extrayez-le avec `.\FICHIER.exe /s /e=C:\DW1560`, puis *Gestionnaire de périphériques → Mettre à jour le pilote → Disque fourni*.

### Changer de carte
L'EFI contient les pilotes des deux cartes, donc rien à y changer. Il faut seulement **refaire le patch OCLP-Mod** : *删除已安装的补丁* (retirer les patchs), redémarrer, puis appliquer la variante qui correspond à la carte montée. OCLP-Mod choisit tout seul la variante **Intel** quand c'est la 8265 qui est montée.

---

## 🛑 Pièges rencontrés (à lire)

1. **Windows peut abîmer la partition EFI.** Après des plantages répétés de Windows, sa réparation automatique a **supprimé des fichiers d'OpenCore** (`VoodooPS2Keyboard.kext`, `VoodooI2CServices.kext`, `SSDT-BTNV.aml`). Résultat : **tous les macOS et leurs récupérations bloquaient sur la pomme**, alors que la clé USB démarrait. On a même retrouvé `SSDT-BTNV.aml` renommé en `SSDT-B~2.AM0` (nom court FAT) : la trace d'une « réparation » par Windows. Le script `scripts/Reparer-EFI.command` détecte et remet les fichiers manquants.
   - **Gardez toujours une clé USB OpenCore qui marche**, et une copie de votre EFI.
   - Sous Windows : `powercfg /h off` (désactive le démarrage rapide).
2. **Reset NVRAM** peut effacer l'entrée OpenCore du BIOS. Ajoutez l'argument `--preserve-boot` à `ResetNvramEntry.efi`.
3. **Les mises à jour de macOS effacent les patchs OCLP-Mod** (Wi-Fi Broadcom, son sous Tahoe). Coupez-les, ou réappliquez le patch après chaque mise à jour.
4. **Réinstaller macOS** demande au moins 35 Go libres dans le conteneur APFS.
5. `-v` dans le menu OpenCore : place-vous sur macOS et appuyez sur **Cmd (Windows) + V** avant **Entrée** pour voir où le démarrage bloque.

---

## Scripts (`scripts/`)

Les scripts se lancent depuis macOS, avec `bash nom-du-script.command`. Chacun **sauvegarde `config.plist`** avant de le modifier et affiche une commande de secours.

| Script | Rôle |
|---|---|
| `Tahoe-1-modele.command` | Passe le modèle imité à **MacBookPro16,1** et génère un **numéro de série, un MLB et un UUID neufs** avec `macserial` |
| `Tahoe-2-installer.command` | Crée un volume APFS à côté de Sequoia et lance l'installateur de Tahoe |
| `Tahoe-3-telecharger.command` | Télécharge l'installateur de Tahoe avec `mist-cli` |
| `Tahoe-4-son-efi.command` | Règle SIP (`03080000`) et `SecureBootModel` pour les patchs OCLP-Mod (son sous Tahoe) |
| `Tahoe-5-menu-graphique.command` | Installe le **menu graphique** OpenCanopy (thème GoldenGate) |
| `broadcom/Tahoe-6-carte-broadcom.command` | Passe l'EFI de la carte Intel à la Broadcom *(ancienne méthode : l'EFI de ce dépôt contient déjà les deux)*. Il faut ajouter IOSkywalkFamily et IO80211FamilyLegacy dans `broadcom/Broadcom/` |
| `Intel-et-Broadcom.command` | Remet les pilotes Intel **à côté** des pilotes Broadcom et installe HeliPort |
| `Reparer-EFI.command` | Vérifie l'EFI du disque (tout ce que `config.plist` demande existe-t-il ?) et remet les fichiers manquants depuis la clé OPENCORE |

---

## Crédits

**Conception et réalisation :** [Claude](https://claude.ai), l'IA d'[Anthropic](https://www.anthropic.com), via Claude Code, moteur du projet : analyse du matériel, `config.plist`, scripts `.command`, diagnostics et guide.
**Tests, matériel et mise en pratique :** [krytikal84300](https://github.com/krytikal84300), sur son Latitude 7490.

**Outils et projets libres utilisés :**
[Acidanthera](https://github.com/acidanthera) (OpenCore, Lilu, VirtualSMC, WhateverGreen, AppleALC, AirportBrcmFixup, BrcmPatchRAM, OcBinaryData…), [OpenIntelWireless](https://github.com/OpenIntelWireless) (itlwm, HeliPort, IntelBluetoothFirmware), [VoodooI2C](https://github.com/VoodooI2C), [Dortania](https://dortania.github.io) (guides et OpenCore Legacy Patcher), OCLP-Mod.
