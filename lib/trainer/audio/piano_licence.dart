import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;

/// The credit CC BY 3.0 asks for: author, title, source, licence and what was
/// changed. Shown under Settings > Help and privacy > Thanks.
const pianoCreditTr =
    'Piyano notaları: Salamander Grand Piano V3, Alexander Holm. '
    'Lisans: CC BY 3.0 (creativecommons.org/licenses/by/3.0). '
    'Kaynak: github.com/sfzinstruments/SalamanderGrandPiano. '
    'Kayıtlar kısaltıldı, tek kanala indirildi, akordu ve gürlüğü düzeltildi.';
const pianoCreditEn =
    'Piano notes: Salamander Grand Piano V3 by Alexander Holm. '
    'Licence: CC BY 3.0 (creativecommons.org/licenses/by/3.0). '
    'Source: github.com/sfzinstruments/SalamanderGrandPiano. '
    'The recordings were shortened, reduced to one channel, retuned and '
    'evened out in loudness.';

/// Adds the credit to the app's licence registry too.
void registerPianoLicence() => LicenseRegistry.addLicense(
  () => Stream.value(
    const LicenseEntryWithLineBreaks(['Salamander Grand Piano'], pianoCreditEn),
  ),
);
