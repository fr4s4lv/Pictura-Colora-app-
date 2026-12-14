import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// Tavole del «Cours de dessin» di Charles Bargue con Jean-Léon Gérôme
/// (Parigi, Goupil & Cie, 1868-1871), in pubblico dominio.
const kPlateCredit = 'Tavole: Charles Bargue e Jean-Léon Gérôme, «Cours de dessin» (Parigi, 1868-1871), pubblico dominio.';

const kPlateNames = [
  'viso_costruzione', 'viso_valori', 'viso_finito', 'omero_costruzione', 'omero_finito',
  'tremezzi_costruzione', 'tremezzi_valori', 'tremezzi_finito', 'uomo_costruzione', 'uomo_finito',
  'profilo', 'acconciatura', 'occhi', 'nasi', 'bocche', 'orecchie',
  'ragazza', 'sorriso', 'bambino', 'giovane', 'berretto',
  'mani_profilo', 'mano_impugna', 'mano_indica', 'mano_tiene', 'piede_profilo', 'piede_tallone',
  'braccio_schema', 'braccio', 'gamba', 'statua', 'torso', 'statua_azione',
  'posa_china', 'posa_appoggio', 'posa_braccia',
];

/// Opere e tavole del corso di pittura (cartella assets/pittura), tutte in pubblico dominio,
/// con la fonte da citare.
const Map<String, String> kPaintPlates = {
  'durer_lepre': 'Albrecht Dürer, «Giovane lepre», 1502, Albertina, Vienna.',
  'durer_zolla': 'Albrecht Dürer, «La grande zolla», 1503, Albertina, Vienna.',
  'turner_rigi_rosso': 'J. M. W. Turner, «Il Rigi rosso», 1842, National Gallery of Victoria, Melbourne.',
  'turner_rigi_scuro': 'J. M. W. Turner, «Il Rigi scuro, studio», 1841-42, Tate, Londra.',
  'homer_tempesta': 'Winslow Homer, «La tempesta in arrivo», 1901, National Gallery of Art, Washington.',
  'sargent_rio': 'John Singer Sargent, «Rio dei Mendicanti, Venezia», 1909 ca., Brooklyn Museum.',
  'sargent_venezia': 'John Singer Sargent, «Venezia», 1880-82 ca., Metropolitan Museum of Art, New York.',
  'constable_nuvole': 'John Constable, «Studio di nuvole», 1830-35 ca., Metropolitan Museum of Art, New York.',
  'monet_estate': 'Claude Monet, «Covoni (fine dell\'estate)», 1890-91, Art Institute of Chicago.',
  'monet_autunno': 'Claude Monet, «Covoni (fine del giorno, autunno)», 1890-91, Art Institute of Chicago.',
  'rembrandt': 'Rembrandt van Rijn, «Autoritratto», 1659, National Gallery of Art, Washington.',
  'seurat_studio': 'Georges Seurat, studio a olio per «Una domenica pomeriggio alla Grande Jatte», 1884, Art Institute of Chicago.',
  'seurat_jatte': 'Georges Seurat, «Una domenica pomeriggio alla Grande Jatte», 1884-86, Art Institute of Chicago.',
  'vangogh_grano': 'Vincent van Gogh, «Campo di grano con corvi», 1890, Van Gogh Museum, Amsterdam.',
  'vangogh_girasoli': 'Vincent van Gogh, «Vaso con dodici girasoli», 1888, Neue Pinakothek, Monaco.',
  'vermeer_lattaia': 'Johannes Vermeer, «La lattaia», 1658 ca., Rijksmuseum, Amsterdam.',
  'corot_marino': 'Camille Corot, «Paesaggio italiano presso Marino, in autunno», anni 1820, olio su carta incollata su tela.',
  'fantin_rose': 'Henri Fantin-Latour, «Rose in una coppa», anni 1880, Metropolitan Museum of Art, New York.',
  'fantin_gigli': 'Henri Fantin-Latour, «Rose e gigli», 1888, Metropolitan Museum of Art, New York.',
  'redoute_alba': 'Pierre-Joseph Redouté, «Rosa alba foliacea», da «Les Roses», 1817-24.',
  'redoute_gallica': 'Pierre-Joseph Redouté, «Rosa gallica flore giganteo», da «Les Roses», 1817-24.',
  'caravaggio_matteo': 'Caravaggio, «Vocazione di san Matteo», 1599-1600, San Luigi dei Francesi, Roma.',
  'angelico_annunciazione': 'Beato Angelico, «Annunciazione», affresco, 1440-45 ca., convento di San Marco, Firenze.',
  'signac_porto': 'Paul Signac, «Il porto al tramonto, Opus 236 (Saint-Tropez)», 1892, collezione privata.',
  'vaneyck_arnolfini': 'Jan van Eyck, «Ritratto dei coniugi Arnolfini», 1434, National Gallery, Londra.',
  'vangogh_terrazza': 'Vincent van Gogh, «Terrazza del caffè la sera», 1888, Kröller-Müller Museum, Otterlo.',
  'tiziano': 'Tiziano, «Autoritratto», 1562-67 ca., Museo del Prado, Madrid.',
  'botticelli_venere': 'Sandro Botticelli, «Nascita di Venere», 1485 ca., tempera su tela, Galleria degli Uffizi, Firenze.',
  'monet_impressione': 'Claude Monet, «Impressione, levar del sole», 1872, Musée Marmottan Monet, Parigi.',
  'zorn_danza': 'Anders Zorn, «Danza di mezza estate», 1897, Nationalmuseum, Stoccolma.',
  'reni_michele': 'Guido Reni, «San Michele Arcangelo», 1635, Santa Maria della Concezione dei Cappuccini, Roma.',
  'cezanne_mele': 'Paul Cézanne, «Natura morta con mele e pere», 1891-92 ca., Metropolitan Museum of Art, New York.',
  'chardin_gatto': 'Jean-Siméon Chardin, «Natura morta con gatto e pesci», 1728, Museo Thyssen-Bornemisza, Madrid.',
  'harris_prismatico': 'Moses Harris, cerchio «prismatico» da «The Natural System of Colours», 1766, Library of Congress, Washington.',
  'harris_composto': 'Moses Harris, cerchio «composto» da «The Natural System of Colours», 1766, Library of Congress, Washington.',
  'goethe_cerchio': 'Johann Wolfgang von Goethe, cerchio dei colori, 1809, Freies Deutsches Hochstift, Francoforte.',
  'chevreul_aloni': 'Michel-Eugène Chevreul, «De la loi du contraste simultané des couleurs», 1839 (ed. inglese 1861).',
  'chevreul_aloni2': 'Michel-Eugène Chevreul, «De la loi du contraste simultané des couleurs», 1839 (ed. inglese 1861).',
  'chevreul_contrasto': 'Michel-Eugène Chevreul, «De la loi du contraste simultané des couleurs», 1839 (ed. inglese 1861).',
  'chevreul_cerchi': 'Michel-Eugène Chevreul, «De la loi du contraste simultané des couleurs», 1839 (ed. inglese 1861).',
  'chevreul_fili': 'Michel-Eugène Chevreul, «De la loi du contraste simultané des couleurs», 1839 (ed. inglese 1861).',
  'chevreul_valori': 'Michel-Eugène Chevreul, «De la loi du contraste simultané des couleurs», 1839 (ed. inglese 1861).',
  'chevreul_fondi': 'Michel-Eugène Chevreul, «De la loi du contraste simultané des couleurs», 1839 (ed. inglese 1861).',
  'chevreul_punti': 'Michel-Eugène Chevreul, «De la loi du contraste simultané des couleurs», atlante, Parigi 1839.',
  'chevreul_ovale': 'Michel-Eugène Chevreul, «De la loi du contraste simultané des couleurs», atlante, Parigi 1839.',
  'munsell_tinte': 'Albert H. Munsell, «Atlas of the Munsell Color System», Boston 1915.',
  'munsell_valori': 'Albert H. Munsell, «Atlas of the Munsell Color System», Boston 1915.',
  'munsell_croma': 'Albert H. Munsell, «Atlas of the Munsell Color System», Boston 1915.',
  'munsell_rosso': 'Albert H. Munsell, «Atlas of the Munsell Color System», Boston 1915.',
  'munsell_stella': 'Albert H. Munsell, «Atlas of the Munsell Color System», Boston 1915.',
  'munsell_sfera': 'Albert H. Munsell, «A Color Notation», Boston 1907.',
  'munsell_tavola': 'Albert H. Munsell, «A Color Notation», Boston 1907.',
  'werner': 'Patrick Syme, «Werner\'s Nomenclature of Colours», Edimburgo 1814.',
};

/// Fonte da citare per una tavola.
String plateCredit(String name) {
  final p = kPaintPlates[name];
  return p == null ? kPlateCredit : '$p Pubblico dominio.';
}

final Map<String, ui.Image> _plates = {};

/// Carica le tavole dagli asset (una sola volta, all'avvio).
Future<void> loadPlates() async {
  for (final n in [...kPlateNames, ...kPaintPlates.keys]) {
    if (_plates.containsKey(n)) continue;
    try {
      final dir = kPaintPlates.containsKey(n) ? 'pittura' : 'tavole';
      final data = await rootBundle.load('assets/$dir/$n.jpg');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      _plates[n] = (await codec.getNextFrame()).image;
    } catch (_) {
      // Tavola mancante: la lezione usa le illustrazioni disegnate.
    }
  }
}

ui.Image? plateImage(String name) => _plates[name];

/// Disegna la tavola [name] centrata nel riquadro 1000×1000 delle lezioni.
bool drawPlate(ui.Canvas c, String name, {ui.Rect box = const ui.Rect.fromLTWH(0, 0, 1000, 1000)}) {
  final img = _plates[name];
  if (img == null) return false;
  final k = math.min(box.width / img.width, box.height / img.height);
  final dst = ui.Rect.fromCenter(center: box.center, width: img.width * k, height: img.height * k);
  c.drawRect(dst.shift(const ui.Offset(0, 6)).inflate(2),
      ui.Paint()
        ..color = const ui.Color(0x33000000)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 8));
  c.drawImageRect(img, ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), dst,
      ui.Paint()..filterQuality = ui.FilterQuality.medium);
  return true;
}
