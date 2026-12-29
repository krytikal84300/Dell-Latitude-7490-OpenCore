# EFI (OpenCore 1.0.8)

Copiez ce dossier `EFI` sur votre clé USB (FAT32) ou sur la partition EFI du disque interne.

## À faire avant le premier démarrage

1. **Générez vos identifiants** : dans `OC/config.plist`, `PlatformInfo > Generic` contient `A-GENERER` et des zéros.
   Générez un numéro de série, un MLB et un UUID pour **MacBookPro16,1** avec [GenSMBIOS](https://github.com/corpnewt/GenSMBIOS) ou le script `scripts/Tahoe-1-modele.command`,
   et mettez l'adresse MAC de votre carte Ethernet dans `ROM`.
2. **Carte Broadcom DW1560 sous Sonoma ou plus récent** : ajoutez `IOSkywalkFamily.kext` et `IO80211FamilyLegacy.kext`
   (fichiers d'Apple, dans les payloads d'OpenCore Legacy Patcher / OCLP-Mod) dans `OC/Kexts`,
   puis passez à `true` leurs trois lignes dans `Kernel > Add` et la ligne `com.apple.iokit.IOSkywalkFamily` dans `Kernel > Block`.
   Elles sont désactivées ici, car ces fichiers ne sont pas fournis. Avec la carte Intel, rien à faire.

`OC/Resources` vient d'[OcBinaryData](https://github.com/acidanthera/OcBinaryData) (Font, Image, Label) pour le menu graphique GoldenGate.
