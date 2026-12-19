import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

part 'coloring_pages_extra.dart';
part 'coloring_pages_feste.dart';

/// Pagine da colorare generate dall'app (disegni originali, a regioni chiuse).
class ColoringPage {
  final String name;
  final int width, height;
  final void Function(Canvas c, Size s) draw;
  final String category;

  /// Per i disegni a immagine: percorso dell'asset senza estensione
  /// («….png» il disegno, «…_mini.png» la miniatura).
  final String? asset;
  const ColoringPage(this.name, this.width, this.height, this.draw, [this.category = 'Motivi']) : asset = null;

  /// Disegno da colorare preparato come immagine (contorni neri su bianco).
  const ColoringPage.immagine(this.name, this.width, this.height, this.category, String this.asset) : draw = _nessunDisegno;
}

void _nessunDisegno(Canvas c, Size s) {}

const kColoringCategories = ['Natale e renne', 'Inverno e neve', 'Mare', 'Fiori, natura e paesaggi', 'Cuccioli e animali', 'Stelle e cuori', 'Pasqua e primavera', 'Carnevale', 'Halloween e autunno', 'Dinosauri', 'Natale e inverno', 'Estate', 'Feste', 'Animali', 'Mandala', 'Paesaggi', 'Fiori e natura', 'Stagioni e feste', 'Motivi'];

final List<ColoringPage> kColoringPages = [
  ColoringPage('Pallina di Natale', 1448, 2048, _pallinaNatale, 'Natale e inverno'),
  ColoringPage('Corona dell\'Avvento', 2048, 2048, _ghirlandaNatale, 'Natale e inverno'),
  ColoringPage('Casetta di pan di zenzero', 2048, 2048, _casettaZenzero, 'Natale e inverno'),
  ColoringPage('Calza della Befana', 1448, 2048, _calzaBefana, 'Natale e inverno'),
  ColoringPage('Fiocco di neve', 2048, 2048, _fioccoGigante, 'Natale e inverno'),
  ColoringPage('Pupazzo di neve', 1448, 2048, _pupazzoNeve, 'Natale e inverno'),
  ColoringPage('Maschera veneziana', 2048, 2048, _mascheraVeneziana, 'Carnevale'),
  ColoringPage('Cappello da giullare', 2048, 2048, _cappelloGiullare, 'Carnevale'),
  ColoringPage('Coriandoli e stelle filanti', 2048, 1448, _coriandoli, 'Carnevale'),
  ColoringPage('Uovo decorato', 1448, 2048, _uovoDecorato, 'Pasqua e primavera'),
  ColoringPage('Colomba della pace', 2048, 1448, _colomba, 'Pasqua e primavera'),
  ColoringPage('Farfalla ornata', 2048, 1600, _farfallaZentangle, 'Pasqua e primavera'),
  ColoringPage('Ghirlanda di fiori', 2048, 2048, _ghirlandaFiori, 'Pasqua e primavera'),
  ColoringPage('Fondale marino', 2048, 2048, _fondaleMarino, 'Estate'),
  ColoringPage('Conchiglie e stella marina', 1448, 2048, _conchiglie, 'Estate'),
  ColoringPage('Sole d\'estate', 2048, 2048, _soleZentangle, 'Estate'),
  ColoringPage('Mongolfiere', 2048, 2048, _mongolfiere, 'Estate'),
  ColoringPage('Zucca intagliata', 2048, 2048, _zuccaIntagliata, 'Halloween e autunno'),
  ColoringPage('Ragnatela', 2048, 2048, _ragnatela, 'Halloween e autunno'),
  ColoringPage('Foglia d\'acero', 2048, 2048, _fogliaZentangle, 'Halloween e autunno'),
  ColoringPage('Funghi nel bosco', 2048, 2048, _funghiBosco, 'Halloween e autunno'),
  ColoringPage('Fuochi d\'artificio', 2048, 2048, _fuochiArtificio, 'Feste'),
  ColoringPage('Torta di compleanno', 2048, 2048, _tortaCompleanno, 'Feste'),
  ColoringPage('Cuore di San Valentino', 2048, 2048, _cuoreValentino, 'Feste'),
  ColoringPage('Palloncini', 2048, 2048, _palloncini, 'Feste'),
  ColoringPage('Gatto ornato', 1448, 2048, _gattoZentangle, 'Animali'),
  ColoringPage('Pesce ornato', 2048, 1448, _pesceZentangle, 'Animali'),
  ColoringPage('Elefante', 2048, 2048, _elefante, 'Animali'),
  ColoringPage('Gufo ornato', 1448, 2048, _gufoZentangle, 'Animali'),
  ColoringPage('Mandala dei fiori', 2048, 2048, _mandalaFlowers, 'Mandala'),
  ColoringPage('Mandala geometrico', 2048, 2048, _mandalaGeometric, 'Mandala'),
  ColoringPage('Rosone', 2048, 2048, _rosette, 'Mandala'),
  ColoringPage('Farfalla', 2048, 1600, _butterfly, 'Animali'),
  ColoringPage('Fiore nel vaso', 1448, 2048, _flowerPot, 'Fiori e natura'),
  ColoringPage('Pesce', 2048, 1448, _fish, 'Animali'),
  ColoringPage('Casetta', 2048, 1448, _house, 'Paesaggi'),
  ColoringPage('Paesaggio', 2048, 1448, _landscape, 'Paesaggi'),
  ColoringPage('Vetrata', 1448, 2048, _stainedGlass, 'Motivi'),
  ColoringPage('Cuori', 2048, 2048, _hearts, 'Motivi'),
  ColoringPage('Esagoni', 2048, 2048, _hexagons, 'Motivi'),
  ColoringPage('Stelle e lune', 2048, 1448, _starsMoons, 'Motivi'),
  ColoringPage('Mandala del loto', 2048, 2048, _mandalaLotus, 'Mandala'),
  ColoringPage('Mandala a stella', 2048, 2048, _mandalaStar, 'Mandala'),
  ColoringPage('Mandala delle onde', 2048, 2048, _mandalaWaves, 'Mandala'),
  ColoringPage('Gufo', 1448, 2048, _owl, 'Animali'),
  ColoringPage('Tartaruga', 2048, 1448, _turtle, 'Animali'),
  ColoringPage('Chiocciola', 2048, 1448, _snail, 'Animali'),
  ColoringPage('Balena', 2048, 1448, _whale, 'Animali'),
  ColoringPage('Gatto sul cuscino', 1448, 2048, _cat, 'Animali'),
  ColoringPage('Montagne e lago', 2048, 1448, _mountains, 'Paesaggi'),
  ColoringPage('Barca a vela', 2048, 1448, _sailboat, 'Paesaggi'),
  ColoringPage('Borgo', 2048, 1448, _village, 'Paesaggi'),
  ColoringPage('Tulipani', 2048, 2048, _tulips, 'Fiori e natura'),
  ColoringPage('Foglie d\'autunno', 2048, 1448, _autumn, 'Stagioni e feste'),
  ColoringPage('Fiocchi di neve', 2048, 1448, _snowflakes, 'Stagioni e feste'),
  ColoringPage('Albero di Natale', 1448, 2048, _christmasTree, 'Stagioni e feste'),
  ColoringPage('Uova di Pasqua', 2048, 1448, _easterEggs, 'Stagioni e feste'),
  ColoringPage('Gelati d\'estate', 2048, 1800, _iceCreams, 'Stagioni e feste'),
  ColoringPage('Zucche', 2048, 1448, _pumpkins, 'Stagioni e feste'),
  // Sezioni a immagine: Inverno e neve, Mare, Natale e renne, Fiori, natura e paesaggi
  ColoringPage.immagine('Stelle alpine nella neve', 2048, 1877, 'Inverno e neve', 'assets/teneri/neve_01'),
  ColoringPage.immagine('Stella di Natale alla finestra', 2048, 2031, 'Inverno e neve', 'assets/teneri/neve_02'),
  ColoringPage.immagine('Bucaneve e riccio', 2048, 1889, 'Inverno e neve', 'assets/teneri/neve_03'),
  ColoringPage.immagine('Bambini e pupazzo di neve', 2048, 1955, 'Inverno e neve', 'assets/teneri/neve_04'),
  ColoringPage.immagine('Prato di stelle alpine', 2048, 1193, 'Inverno e neve', 'assets/teneri/neve_05'),
  ColoringPage.immagine('Finestra con le stelle di Natale', 2048, 1212, 'Inverno e neve', 'assets/teneri/neve_06'),
  ColoringPage.immagine('Bucaneve sulla collina', 2048, 1212, 'Inverno e neve', 'assets/teneri/neve_07'),
  ColoringPage.immagine('Giochi sulla neve', 2048, 1177, 'Inverno e neve', 'assets/teneri/neve_08'),
  ColoringPage.immagine('Seggiovia in montagna', 2048, 2006, 'Inverno e neve', 'assets/teneri/neve_09'),
  ColoringPage.immagine('Orsetto sugli sci', 2048, 1933, 'Inverno e neve', 'assets/teneri/neve_10'),
  ColoringPage.immagine('Renne nel bosco', 2048, 1940, 'Inverno e neve', 'assets/teneri/neve_11'),
  ColoringPage.immagine('Baita sotto la luna', 2048, 1980, 'Inverno e neve', 'assets/teneri/neve_12'),
  ColoringPage.immagine('Fiocchi di neve sorridenti', 2048, 1349, 'Inverno e neve', 'assets/teneri/neve_13'),
  ColoringPage.immagine('Bosco innevato', 2048, 1347, 'Inverno e neve', 'assets/teneri/neve_14'),
  ColoringPage.immagine('Orsi polari e igloo', 2048, 1369, 'Inverno e neve', 'assets/teneri/neve_15'),
  ColoringPage.immagine('Volpe sugli sci', 2048, 1376, 'Inverno e neve', 'assets/teneri/neve_16'),
  ColoringPage.immagine('Pupazzo di neve con la scopa', 2048, 1896, 'Inverno e neve', 'assets/teneri/neve_17'),
  ColoringPage.immagine('Pinguino sui pattini', 2048, 1934, 'Inverno e neve', 'assets/teneri/neve_18'),
  ColoringPage.immagine('Orsetto sullo slittino', 2048, 1855, 'Inverno e neve', 'assets/teneri/neve_19'),
  ColoringPage.immagine('Casetta nella neve', 2048, 1974, 'Inverno e neve', 'assets/teneri/neve_20'),
  ColoringPage.immagine('Pupazzo con il berretto', 2048, 1988, 'Inverno e neve', 'assets/teneri/neve_21'),
  ColoringPage.immagine('Pinguino pattinatore', 2048, 1960, 'Inverno e neve', 'assets/teneri/neve_22'),
  ColoringPage.immagine('Orsetto in slitta', 2048, 1962, 'Inverno e neve', 'assets/teneri/neve_23'),
  ColoringPage.immagine('Casetta con il camino', 2048, 1992, 'Inverno e neve', 'assets/teneri/neve_24'),
  ColoringPage.immagine('Conchiglie sulla spiaggia', 2048, 1407, 'Mare', 'assets/teneri/mare_01'),
  ColoringPage.immagine('Granchietti', 2048, 1264, 'Mare', 'assets/teneri/mare_02'),
  ColoringPage.immagine('Ombrellone in riva al mare', 2048, 1486, 'Mare', 'assets/teneri/mare_03'),
  ColoringPage.immagine('Pesci e coralli', 2048, 1462, 'Mare', 'assets/teneri/mare_04'),
  ColoringPage.immagine('Rimorchiatore', 2048, 1988, 'Mare', 'assets/teneri/mare_05'),
  ColoringPage.immagine('Nave in mare aperto', 2048, 1954, 'Mare', 'assets/teneri/mare_06'),
  ColoringPage.immagine('Castello di sabbia e aquilone', 1927, 2048, 'Mare', 'assets/teneri/mare_07'),
  ColoringPage.immagine('Barca a vela', 1971, 2048, 'Mare', 'assets/teneri/mare_08'),
  ColoringPage.immagine('Squalo sorridente', 2048, 1488, 'Mare', 'assets/teneri/mare_09'),
  ColoringPage.immagine('Barriera corallina', 2048, 1479, 'Mare', 'assets/teneri/mare_10'),
  ColoringPage.immagine('Pesce spada', 2048, 1465, 'Mare', 'assets/teneri/mare_11'),
  ColoringPage.immagine('Cavallucci marini', 2048, 1564, 'Mare', 'assets/teneri/mare_12'),
  ColoringPage.immagine('Balenottera', 1962, 2048, 'Mare', 'assets/teneri/mare_13'),
  ColoringPage.immagine('Cavalluccio marino', 1917, 2048, 'Mare', 'assets/teneri/mare_14'),
  ColoringPage.immagine('Razza', 1923, 2048, 'Mare', 'assets/teneri/mare_15'),
  ColoringPage.immagine('Pesce palla', 2000, 2048, 'Mare', 'assets/teneri/mare_16'),
  ColoringPage.immagine('Granchio e castello di sabbia', 2048, 1601, 'Mare', 'assets/teneri/mare_17'),
  ColoringPage.immagine('Polpo', 2048, 1965, 'Mare', 'assets/teneri/mare_18'),
  ColoringPage.immagine('Tartaruga marina', 2048, 1960, 'Mare', 'assets/teneri/mare_19'),
  ColoringPage.immagine('Ombrellone e pallone', 2048, 1948, 'Mare', 'assets/teneri/mare_20'),
  ColoringPage.immagine('Babbo Natale sul tetto', 2048, 1533, 'Natale e renne', 'assets/teneri/natale_01'),
  ColoringPage.immagine('Babbo Natale nel camino', 2048, 1511, 'Natale e renne', 'assets/teneri/natale_02'),
  ColoringPage.immagine('Finestra addobbata', 2048, 1713, 'Natale e renne', 'assets/teneri/natale_03'),
  ColoringPage.immagine('Slitta sotto la luna', 2048, 1489, 'Natale e renne', 'assets/teneri/natale_04'),
  ColoringPage.immagine('Renna e slitta tra le nuvole', 2048, 1414, 'Natale e renne', 'assets/teneri/natale_05'),
  ColoringPage.immagine('Stelle di Natale e agrifoglio', 2048, 1480, 'Natale e renne', 'assets/teneri/natale_06'),
  ColoringPage.immagine('Addobbi di Natale', 2048, 1438, 'Natale e renne', 'assets/teneri/natale_07'),
  ColoringPage.immagine('Pupazzo, renna e casetta', 2048, 1354, 'Natale e renne', 'assets/teneri/natale_08'),
  ColoringPage.immagine('Babbo Natale dal camino', 2048, 1903, 'Natale e renne', 'assets/teneri/natale_09'),
  ColoringPage.immagine('Slitta sui tetti', 2048, 1495, 'Natale e renne', 'assets/teneri/natale_10'),
  ColoringPage.immagine('Albero con i regali e l\'orsetto', 2048, 2022, 'Natale e renne', 'assets/teneri/natale_11'),
  ColoringPage.immagine('Buon Natale', 2048, 1433, 'Natale e renne', 'assets/teneri/natale_12'),
  ColoringPage.immagine('Renna con la slitta', 2048, 1873, 'Natale e renne', 'assets/teneri/natale_13'),
  ColoringPage.immagine('Babbo Natale con il sacco', 2048, 1943, 'Natale e renne', 'assets/teneri/natale_14'),
  ColoringPage.immagine('Albero di Natale con i regali', 1582, 2048, 'Natale e renne', 'assets/teneri/natale_15'),
  ColoringPage.immagine('Babbo Natale in slitta', 2048, 2001, 'Natale e renne', 'assets/teneri/natale_16'),
  ColoringPage.immagine('Renna con il fiocco', 1949, 2048, 'Natale e renne', 'assets/teneri/natale_17'),
  ColoringPage.immagine('Musetto di renna', 1807, 2048, 'Natale e renne', 'assets/teneri/natale_18'),
  ColoringPage.immagine('Orsetto con il berretto', 2048, 1898, 'Natale e renne', 'assets/teneri/natale_19'),
  ColoringPage.immagine('Albero di Natale addobbato', 1746, 2048, 'Natale e renne', 'assets/teneri/natale_20'),
  ColoringPage.immagine('Vulcano tra le palme', 2048, 1551, 'Fiori, natura e paesaggi', 'assets/teneri/natura_01'),
  ColoringPage.immagine('Faro sulla scogliera', 2048, 1531, 'Fiori, natura e paesaggi', 'assets/teneri/natura_02'),
  ColoringPage.immagine('Campagna con il mulino', 2048, 1503, 'Fiori, natura e paesaggi', 'assets/teneri/natura_03'),
  ColoringPage.immagine('Lago sotto la luna', 2048, 1512, 'Fiori, natura e paesaggi', 'assets/teneri/natura_04'),
  ColoringPage.immagine('Sole, nuvole e uccellini', 2048, 1497, 'Fiori, natura e paesaggi', 'assets/teneri/natura_05'),
  ColoringPage.immagine('Rondini in primavera', 2048, 1468, 'Fiori, natura e paesaggi', 'assets/teneri/natura_06'),
  ColoringPage.immagine('Tartarughe e cavallucci marini', 2048, 1438, 'Fiori, natura e paesaggi', 'assets/teneri/natura_07'),
  ColoringPage.immagine('Pini sul mare', 2048, 1530, 'Fiori, natura e paesaggi', 'assets/teneri/natura_08'),
  ColoringPage.immagine('Arcobaleno sulle colline', 2048, 1997, 'Fiori, natura e paesaggi', 'assets/teneri/natura_09'),
  ColoringPage.immagine('Alberi in fiore', 2048, 1945, 'Fiori, natura e paesaggi', 'assets/teneri/natura_10'),
  ColoringPage.immagine('Sentiero tra i prati', 2048, 1971, 'Fiori, natura e paesaggi', 'assets/teneri/natura_11'),
  ColoringPage.immagine('Sentiero nel bosco', 2011, 2048, 'Fiori, natura e paesaggi', 'assets/teneri/natura_12'),
  ColoringPage.immagine('Faro e barca a vela', 2048, 1484, 'Fiori, natura e paesaggi', 'assets/teneri/natura_13'),
  ColoringPage.immagine('Baita in montagna', 2048, 1509, 'Fiori, natura e paesaggi', 'assets/teneri/natura_14'),
  ColoringPage.immagine('Fondale con tartaruga e medusa', 2048, 1532, 'Fiori, natura e paesaggi', 'assets/teneri/natura_15'),
  ColoringPage.immagine('Rondini in volo', 2048, 1488, 'Fiori, natura e paesaggi', 'assets/teneri/natura_16'),
  ColoringPage.immagine('Papaveri', 1580, 2048, 'Fiori, natura e paesaggi', 'assets/teneri/natura_17'),
  ColoringPage.immagine('Margherite', 1561, 2048, 'Fiori, natura e paesaggi', 'assets/teneri/natura_18'),
  ColoringPage.immagine('Viole del pensiero', 1635, 2048, 'Fiori, natura e paesaggi', 'assets/teneri/natura_19'),
  ColoringPage.immagine('Dalie', 1603, 2048, 'Fiori, natura e paesaggi', 'assets/teneri/natura_20'),
  ColoringPage.immagine('Mazzo di fiori di primavera', 2048, 1935, 'Fiori, natura e paesaggi', 'assets/teneri/natura_21'),
  ColoringPage.immagine('Fiori di campo', 2048, 1546, 'Fiori, natura e paesaggi', 'assets/teneri/natura_22'),
  ColoringPage.immagine('Peonie, rose e ortensie', 2048, 1702, 'Fiori, natura e paesaggi', 'assets/teneri/natura_23'),
  ColoringPage.immagine('Girasole e fiori d\'estate', 2048, 1703, 'Fiori, natura e paesaggi', 'assets/teneri/natura_24'),
  ColoringPage.immagine('Cesto di uva e melograni', 2048, 1614, 'Fiori, natura e paesaggi', 'assets/teneri/natura_25'),
  ColoringPage.immagine('Cornucopia d\'autunno', 2048, 1608, 'Fiori, natura e paesaggi', 'assets/teneri/natura_26'),
  ColoringPage.immagine('Bosco', 2048, 1461, 'Fiori, natura e paesaggi', 'assets/teneri/natura_27'),
  ColoringPage.immagine('Pianta in vaso', 2048, 2007, 'Fiori, natura e paesaggi', 'assets/teneri/natura_28'),
  ColoringPage.immagine('Mazzo di rose', 2048, 1793, 'Fiori, natura e paesaggi', 'assets/teneri/natura_29'),
  ColoringPage.immagine('Margherite al sole', 2048, 1534, 'Fiori, natura e paesaggi', 'assets/teneri/natura_30'),
  ColoringPage.immagine('Cesto di frutta', 2048, 1541, 'Fiori, natura e paesaggi', 'assets/teneri/natura_31'),
  ColoringPage.immagine('Frutta d\'estate', 2048, 1596, 'Fiori, natura e paesaggi', 'assets/teneri/natura_32'),
  ColoringPage.immagine('Girasoli sorridenti', 1706, 2048, 'Fiori, natura e paesaggi', 'assets/teneri/natura_33'),
  ColoringPage.immagine('Mazzo di tulipani', 1721, 2048, 'Fiori, natura e paesaggi', 'assets/teneri/natura_34'),
  ColoringPage.immagine('Viole e bruco', 1924, 2048, 'Fiori, natura e paesaggi', 'assets/teneri/natura_35'),
  ColoringPage.immagine('Petunie nel vaso sospeso', 1741, 2048, 'Fiori, natura e paesaggi', 'assets/teneri/natura_36'),
  ColoringPage.immagine('Rose con il fiocco', 1568, 2048, 'Fiori, natura e paesaggi', 'assets/teneri/natura_37'),
  ColoringPage.immagine('Prato di fiori sorridenti', 1660, 2048, 'Fiori, natura e paesaggi', 'assets/teneri/natura_38'),
  ColoringPage.immagine('Vaso di fiori', 1608, 2048, 'Fiori, natura e paesaggi', 'assets/teneri/natura_39'),
  ColoringPage.immagine('Giardino con l\'annaffiatoio', 1714, 2048, 'Fiori, natura e paesaggi', 'assets/teneri/natura_40'),
  ColoringPage.immagine('Amici della savana', 2048, 1506, 'Cuccioli e animali', 'assets/teneri/animali_01'),
  ColoringPage.immagine('Tigre con i cuccioli', 2048, 1526, 'Cuccioli e animali', 'assets/teneri/animali_02'),
  ColoringPage.immagine('Orsetti nel bosco', 2048, 1511, 'Cuccioli e animali', 'assets/teneri/animali_03'),
  ColoringPage.immagine('Orsa polare con i cuccioli', 2048, 1477, 'Cuccioli e animali', 'assets/teneri/animali_04'),
  ColoringPage.immagine('Scimmietta tra le liane', 1569, 2048, 'Cuccioli e animali', 'assets/teneri/animali_05'),
  ColoringPage.immagine('Elefantino', 1858, 2048, 'Cuccioli e animali', 'assets/teneri/animali_06'),
  ColoringPage.immagine('Giraffina', 1834, 2048, 'Cuccioli e animali', 'assets/teneri/animali_07'),
  ColoringPage.immagine('Leoncino', 1710, 2048, 'Cuccioli e animali', 'assets/teneri/animali_08'),
  ColoringPage.immagine('Cagnolino con il fiocco', 2043, 2048, 'Cuccioli e animali', 'assets/teneri/animali_09'),
  ColoringPage.immagine('Gattino con il gomitolo', 2048, 1983, 'Cuccioli e animali', 'assets/teneri/animali_10'),
  ColoringPage.immagine('Criceti e ruota', 2048, 1875, 'Cuccioli e animali', 'assets/teneri/animali_11'),
  ColoringPage.immagine('Pappagallino canterino', 1900, 2048, 'Cuccioli e animali', 'assets/teneri/animali_12'),
  ColoringPage.immagine('Gattini e topolino', 2048, 1299, 'Cuccioli e animali', 'assets/teneri/animali_13'),
  ColoringPage.immagine('Cuccioli di cane', 2048, 1275, 'Cuccioli e animali', 'assets/teneri/animali_14'),
  ColoringPage.immagine('Pesci rossi nella boccia', 2048, 1891, 'Cuccioli e animali', 'assets/teneri/animali_15'),
  ColoringPage.immagine('Uccellino sul trespolo', 1983, 2048, 'Cuccioli e animali', 'assets/teneri/animali_16'),
  ColoringPage.immagine('Cucciolo con la palla', 2019, 2048, 'Cuccioli e animali', 'assets/teneri/animali_17'),
  ColoringPage.immagine('Micio e gomitolo', 2048, 2036, 'Cuccioli e animali', 'assets/teneri/animali_18'),
  ColoringPage.immagine('Coniglietto con la carota', 1978, 2048, 'Cuccioli e animali', 'assets/teneri/animali_19'),
  ColoringPage.immagine('Volpe addormentata', 1893, 2048, 'Cuccioli e animali', 'assets/teneri/animali_20'),
  ColoringPage.immagine('Leone e leoncino', 2048, 1491, 'Cuccioli e animali', 'assets/teneri/animali_21'),
  ColoringPage.immagine('Tigre e tigrotto', 2048, 1537, 'Cuccioli e animali', 'assets/teneri/animali_22'),
  ColoringPage.immagine('Mamma orsa e orsetti', 2048, 1537, 'Cuccioli e animali', 'assets/teneri/animali_23'),
  ColoringPage.immagine('Maialina e porcellini', 2048, 1481, 'Cuccioli e animali', 'assets/teneri/animali_24'),
  ColoringPage.immagine('Farfalla nel prato', 2048, 1547, 'Cuccioli e animali', 'assets/teneri/animali_25'),
  ColoringPage.immagine('Lumaca sul fungo', 2048, 1488, 'Cuccioli e animali', 'assets/teneri/animali_26'),
  ColoringPage.immagine('Topolino con il formaggio', 2048, 1466, 'Cuccioli e animali', 'assets/teneri/animali_27'),
  ColoringPage.immagine('Cagnolino e gattino', 2048, 1477, 'Cuccioli e animali', 'assets/teneri/animali_28'),
  ColoringPage.immagine('Zebretta', 2048, 2002, 'Cuccioli e animali', 'assets/teneri/animali_29'),
  ColoringPage.immagine('Scoiattolo con la ghianda', 2043, 2048, 'Cuccioli e animali', 'assets/teneri/animali_30'),
  ColoringPage.immagine('Coccinelle', 2048, 2004, 'Cuccioli e animali', 'assets/teneri/animali_31'),
  ColoringPage.immagine('Farfallina sul fiore', 2048, 2002, 'Cuccioli e animali', 'assets/teneri/animali_32'),
  ColoringPage.immagine('Cavallo e puledro', 2048, 1552, 'Cuccioli e animali', 'assets/teneri/animali_33'),
  ColoringPage.immagine('Mucca e vitellino', 2048, 1488, 'Cuccioli e animali', 'assets/teneri/animali_34'),
  ColoringPage.immagine('Animali della fattoria', 2048, 1488, 'Cuccioli e animali', 'assets/teneri/animali_35'),
  ColoringPage.immagine('Chioccia e pulcini', 2048, 1480, 'Cuccioli e animali', 'assets/teneri/animali_36'),
  ColoringPage.immagine('Scimmietta con la banana', 2022, 2048, 'Cuccioli e animali', 'assets/teneri/animali_37'),
  ColoringPage.immagine('Porcellini', 2048, 1614, 'Cuccioli e animali', 'assets/teneri/animali_38'),
  ColoringPage.immagine('Agnellini', 2048, 1722, 'Cuccioli e animali', 'assets/teneri/animali_39'),
  ColoringPage.immagine('Asinello', 2048, 1966, 'Cuccioli e animali', 'assets/teneri/animali_40'),
  ColoringPage.immagine('Stelle e comete', 2048, 1991, 'Stelle e cuori', 'assets/teneri/stelle_01'),
  ColoringPage.immagine('Cuori a palloncino', 2048, 2022, 'Stelle e cuori', 'assets/teneri/stelle_02'),
  ColoringPage.immagine('Cuori e stelle cadenti', 2037, 2048, 'Stelle e cuori', 'assets/teneri/stelle_03'),
  ColoringPage.immagine('Stelle scintillanti', 2048, 2019, 'Stelle e cuori', 'assets/teneri/stelle_04'),
  ColoringPage.immagine('Pioggia di stelle', 1808, 2048, 'Stelle e cuori', 'assets/teneri/stelle_05'),
  ColoringPage.immagine('Cuori e fiori', 1842, 2048, 'Stelle e cuori', 'assets/teneri/stelle_06'),
  ColoringPage.immagine('Ghirlanda di cuori', 1987, 2048, 'Stelle e cuori', 'assets/teneri/stelle_07'),
  ColoringPage.immagine('Stella cometa', 1886, 2048, 'Stelle e cuori', 'assets/teneri/stelle_08'),
  ColoringPage.immagine('Cielo stellato', 2048, 1523, 'Stelle e cuori', 'assets/teneri/stelle_09'),
  ColoringPage.immagine('Giardino dei cuori', 2048, 1547, 'Stelle e cuori', 'assets/teneri/stelle_10'),
  ColoringPage.immagine('Cuori e decori', 2048, 1543, 'Stelle e cuori', 'assets/teneri/stelle_11'),
  ColoringPage.immagine('Costellazioni e stelle', 2048, 1564, 'Stelle e cuori', 'assets/teneri/stelle_12'),
  ColoringPage.immagine('Cuore fiorito', 2048, 2040, 'Stelle e cuori', 'assets/teneri/stelle_13'),
  ColoringPage.immagine('Orsetto con il cuore', 2048, 1968, 'Stelle e cuori', 'assets/teneri/stelle_14'),
  ColoringPage.immagine('Mazzo di fiori e cuori', 2017, 2048, 'Stelle e cuori', 'assets/teneri/stelle_15'),
  ColoringPage.immagine('Angioletti con i cuori', 2048, 1922, 'Stelle e cuori', 'assets/teneri/stelle_16'),
  ColoringPage.immagine('Cuori con il fiocco', 2048, 1602, 'Stelle e cuori', 'assets/teneri/stelle_17'),
  ColoringPage.immagine('Grande stella', 2048, 1612, 'Stelle e cuori', 'assets/teneri/stelle_18'),
  ColoringPage.immagine('Pianeti e stelle', 2048, 1566, 'Stelle e cuori', 'assets/teneri/stelle_19'),
  ColoringPage.immagine('Galassie', 2048, 1536, 'Stelle e cuori', 'assets/teneri/stelle_20'),
  ColoringPage.immagine('Strega sulla scopa', 2048, 1478, 'Halloween e autunno', 'assets/teneri/halloween_01'),
  ColoringPage.immagine('Scheletri ballerini', 2048, 1450, 'Halloween e autunno', 'assets/teneri/halloween_02'),
  ColoringPage.immagine('Mostriciattoli e ragnatele', 2048, 1536, 'Halloween e autunno', 'assets/teneri/halloween_03'),
  ColoringPage.immagine('Castello stregato', 2048, 1511, 'Halloween e autunno', 'assets/teneri/halloween_04'),
  ColoringPage.immagine('Fantasmini e zucche', 1858, 2048, 'Halloween e autunno', 'assets/teneri/halloween_05'),
  ColoringPage.immagine('Gattino stregone', 2048, 1974, 'Halloween e autunno', 'assets/teneri/halloween_06'),
  ColoringPage.immagine('Pipistrello e casa stregata', 1732, 2048, 'Halloween e autunno', 'assets/teneri/halloween_07'),
  ColoringPage.immagine('Dolcetto o scherzetto', 1762, 2048, 'Halloween e autunno', 'assets/teneri/halloween_08'),
  ColoringPage.immagine('Festa in maschera', 2048, 1522, 'Carnevale', 'assets/teneri/carnevale_01'),
  ColoringPage.immagine('Il carro del drago', 2048, 1569, 'Carnevale', 'assets/teneri/carnevale_02'),
  ColoringPage.immagine('Maschere e trombette', 2048, 1513, 'Carnevale', 'assets/teneri/carnevale_03'),
  ColoringPage.immagine('Pagliaccio e trampoliere', 2048, 1500, 'Carnevale', 'assets/teneri/carnevale_04'),
  ColoringPage.immagine('Arlecchino e Colombina', 1585, 2048, 'Carnevale', 'assets/teneri/carnevale_05'),
  ColoringPage.immagine('Pulcinella con la chitarra', 1581, 2048, 'Carnevale', 'assets/teneri/carnevale_06'),
  ColoringPage.immagine('Maschere di carnevale', 1549, 2048, 'Carnevale', 'assets/teneri/carnevale_07'),
  ColoringPage.immagine('Carnevale a Venezia', 1653, 2048, 'Carnevale', 'assets/teneri/carnevale_08'),
  ColoringPage.immagine('Arlecchino', 2034, 2048, 'Carnevale', 'assets/teneri/carnevale_09'),
  ColoringPage.immagine('Colombina', 2048, 2029, 'Carnevale', 'assets/teneri/carnevale_10'),
  ColoringPage.immagine('Pulcinella', 1985, 2048, 'Carnevale', 'assets/teneri/carnevale_11'),
  ColoringPage.immagine('Giullare con la maschera', 2048, 2014, 'Carnevale', 'assets/teneri/carnevale_12'),
  ColoringPage.immagine('Coniglietto pittore', 2048, 1582, 'Pasqua e primavera', 'assets/teneri/pasqua_01'),
  ColoringPage.immagine('Pulcino nell\'uovo', 2048, 1538, 'Pasqua e primavera', 'assets/teneri/pasqua_02'),
  ColoringPage.immagine('Cesto di uova', 2048, 1635, 'Pasqua e primavera', 'assets/teneri/pasqua_03'),
  ColoringPage.immagine('Agnellino e uova', 2048, 1466, 'Pasqua e primavera', 'assets/teneri/pasqua_04'),
  ColoringPage.immagine('Uovo con il fiocco', 2048, 1509, 'Pasqua e primavera', 'assets/teneri/pasqua_05'),
  ColoringPage.immagine('Coniglietto con l\'uovo', 2048, 1425, 'Pasqua e primavera', 'assets/teneri/pasqua_06'),
  ColoringPage.immagine('Amici di Pasqua', 2048, 1475, 'Pasqua e primavera', 'assets/teneri/pasqua_07'),
  ColoringPage.immagine('Coniglietti e cesto', 2048, 1425, 'Pasqua e primavera', 'assets/teneri/pasqua_08'),
  ColoringPage.immagine('Pulcino e coniglietto nel cesto', 1833, 2048, 'Pasqua e primavera', 'assets/teneri/pasqua_09'),
  ColoringPage.immagine('Coniglietto e uovo decorato', 1887, 2048, 'Pasqua e primavera', 'assets/teneri/pasqua_10'),
  ColoringPage.immagine('Agnellino con la campanella', 1909, 2048, 'Pasqua e primavera', 'assets/teneri/pasqua_11'),
  ColoringPage.immagine('Uovo tra i tulipani', 1935, 2048, 'Pasqua e primavera', 'assets/teneri/pasqua_12'),
  ColoringPage.immagine('Coniglietto e paperella', 1661, 2048, 'Pasqua e primavera', 'assets/teneri/pasqua_13'),
  ColoringPage.immagine('Rondini tra i fiori', 1696, 2048, 'Pasqua e primavera', 'assets/teneri/pasqua_14'),
  ColoringPage.immagine('Uccellini che cantano', 1723, 2048, 'Pasqua e primavera', 'assets/teneri/pasqua_15'),
  ColoringPage.immagine('Nido sul ramo fiorito', 1681, 2048, 'Pasqua e primavera', 'assets/teneri/pasqua_16'),
  ColoringPage.immagine('Coniglietto e agnellino', 2048, 1551, 'Pasqua e primavera', 'assets/teneri/pasqua_17'),
  ColoringPage.immagine('Rondini in volo', 2048, 1530, 'Pasqua e primavera', 'assets/teneri/pasqua_18'),
  ColoringPage.immagine('Paperelle nello stagno', 2048, 1530, 'Pasqua e primavera', 'assets/teneri/pasqua_19'),
  ColoringPage.immagine('Casetta di primavera', 2048, 1481, 'Pasqua e primavera', 'assets/teneri/pasqua_20'),
  ColoringPage.immagine('Brachiosauro e triceratopo', 2048, 1533, 'Dinosauri', 'assets/teneri/dino_01'),
  ColoringPage.immagine('Nido di pterodattili', 2048, 1527, 'Dinosauri', 'assets/teneri/dino_02'),
  ColoringPage.immagine('Tirannosauro e stegosauro', 2048, 1538, 'Dinosauri', 'assets/teneri/dino_03'),
  ColoringPage.immagine('Nel lago dei dinosauri', 2048, 1540, 'Dinosauri', 'assets/teneri/dino_04'),
  ColoringPage.immagine('Brachiosauro al fiume', 1578, 2048, 'Dinosauri', 'assets/teneri/dino_05'),
  ColoringPage.immagine('Pterodattili e nido', 1589, 2048, 'Dinosauri', 'assets/teneri/dino_06'),
  ColoringPage.immagine('Dinosauri alla cascata', 1574, 2048, 'Dinosauri', 'assets/teneri/dino_07'),
  ColoringPage.immagine('Plesiosauro e triceratopo', 1532, 2048, 'Dinosauri', 'assets/teneri/dino_08'),
];

Paint _ink(double w) => Paint()
  ..color = const Color(0xFF111111)
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Offset _polar(Offset c, double r, double a) => c + Offset(math.cos(a) * r, math.sin(a) * r);

/// Petalo a mandorla tra due punti.
Path _petal(Offset a, Offset b, double width) {
  final mid = Offset.lerp(a, b, 0.5)!;
  final d = b - a;
  final l = d.distance;
  final n = Offset(-d.dy / l, d.dx / l) * width;
  return Path()
    ..moveTo(a.dx, a.dy)
    ..quadraticBezierTo(mid.dx + n.dx, mid.dy + n.dy, b.dx, b.dy)
    ..quadraticBezierTo(mid.dx - n.dx, mid.dy - n.dy, a.dx, a.dy)
    ..close();
}

/// Petalo arrotondato (cuore della forma più largo verso l'esterno).
Path _roundPetal(Offset a, Offset b, double width) {
  final d = b - a;
  final l = d.distance;
  final n = Offset(-d.dy / l, d.dx / l) * width;
  final p1 = Offset.lerp(a, b, 0.35)! + n;
  final p2 = Offset.lerp(a, b, 1.15)! + n * 0.6;
  final p3 = Offset.lerp(a, b, 1.15)! - n * 0.6;
  final p4 = Offset.lerp(a, b, 0.35)! - n;
  return Path()
    ..moveTo(a.dx, a.dy)
    ..cubicTo(p1.dx, p1.dy, p2.dx, p2.dy, b.dx, b.dy)
    ..cubicTo(p3.dx, p3.dy, p4.dx, p4.dy, a.dx, a.dy)
    ..close();
}

Path _star(Offset c, double r1, double r2, int points, double rot) {
  final p = Path();
  for (var i = 0; i < points * 2; i++) {
    final r = i.isEven ? r1 : r2;
    final a = rot + i * math.pi / points;
    final q = _polar(c, r, a);
    if (i == 0) {
      p.moveTo(q.dx, q.dy);
    } else {
      p.lineTo(q.dx, q.dy);
    }
  }
  return p..close();
}

Path _polygon(Offset c, double r, int sides, double rot) {
  final p = Path();
  for (var i = 0; i < sides; i++) {
    final q = _polar(c, r, rot + i * 2 * math.pi / sides);
    if (i == 0) {
      p.moveTo(q.dx, q.dy);
    } else {
      p.lineTo(q.dx, q.dy);
    }
  }
  return p..close();
}

Path _heart(Offset c, double size) {
  final s = size;
  return Path()
    ..moveTo(c.dx, c.dy + s * 0.35)
    ..cubicTo(c.dx - s * 0.55, c.dy - s * 0.05, c.dx - s * 0.45, c.dy - s * 0.55, c.dx, c.dy - s * 0.28)
    ..cubicTo(c.dx + s * 0.45, c.dy - s * 0.55, c.dx + s * 0.55, c.dy - s * 0.05, c.dx, c.dy + s * 0.35)
    ..close();
}

void _frame(Canvas c, Size s, double w) {
  c.drawRect(Rect.fromLTWH(w * 3, w * 3, s.width - w * 6, s.height - w * 6), _ink(w));
}

// ---------------------------------------------------------------------------

void _mandalaFlowers(Canvas c, Size s) {
  final ink = _ink(6);
  final cen = Offset(s.width / 2, s.height / 2);
  final rings = [110.0, 260.0, 430.0, 600.0, 760.0, 900.0];
  for (final r in rings) {
    c.drawCircle(cen, r, ink);
  }
  c.drawCircle(cen, 45, ink);
  for (var i = 0; i < 8; i++) {
    final a = i * math.pi / 4;
    c.drawPath(_petal(_polar(cen, 45, a), _polar(cen, 110, a), 22), ink);
  }
  for (var i = 0; i < 12; i++) {
    final a = i * math.pi / 6;
    c.drawPath(_roundPetal(_polar(cen, 110, a), _polar(cen, 240, a), 48), ink);
  }
  for (var i = 0; i < 16; i++) {
    final a = i * math.pi / 8 + math.pi / 16;
    c.drawPath(_petal(_polar(cen, 260, a), _polar(cen, 430, a), 44), ink);
    c.drawCircle(_polar(cen, 400, a + math.pi / 16), 16, ink);
  }
  for (var i = 0; i < 24; i++) {
    final a = i * math.pi / 12;
    final p = Path()
      ..moveTo(_polar(cen, 430, a).dx, _polar(cen, 430, a).dy)
      ..quadraticBezierTo(_polar(cen, 600, a + math.pi / 24).dx, _polar(cen, 600, a + math.pi / 24).dy,
          _polar(cen, 430, a + math.pi / 12).dx, _polar(cen, 430, a + math.pi / 12).dy);
    c.drawPath(p, ink);
    c.drawCircle(_polar(cen, 530, a + math.pi / 24), 20, ink);
  }
  for (var i = 0; i < 32; i++) {
    final a = i * math.pi / 16;
    final p = Path()
      ..moveTo(_polar(cen, 600, a).dx, _polar(cen, 600, a).dy)
      ..lineTo(_polar(cen, 760, a + math.pi / 32).dx, _polar(cen, 760, a + math.pi / 32).dy)
      ..lineTo(_polar(cen, 600, a + math.pi / 16).dx, _polar(cen, 600, a + math.pi / 16).dy);
    c.drawPath(p, ink);
  }
  for (var i = 0; i < 40; i++) {
    final a = i * math.pi / 20;
    c.drawCircle(_polar(cen, 830, a), 38, ink);
  }
  for (var i = 0; i < 48; i++) {
    final a = i * math.pi / 24;
    final p = Path()
      ..moveTo(_polar(cen, 900, a).dx, _polar(cen, 900, a).dy)
      ..quadraticBezierTo(_polar(cen, 990, a + math.pi / 48).dx, _polar(cen, 990, a + math.pi / 48).dy,
          _polar(cen, 900, a + math.pi / 24).dx, _polar(cen, 900, a + math.pi / 24).dy);
    c.drawPath(p, ink);
  }
}

void _mandalaGeometric(Canvas c, Size s) {
  final ink = _ink(6);
  final cen = Offset(s.width / 2, s.height / 2);
  for (var k = 0; k < 6; k++) {
    final r = 140.0 + k * 150;
    c.drawPath(_star(cen, r, r * 0.72, 8 + k * 2, k.isEven ? 0 : math.pi / (8 + k * 2)), ink);
    c.drawCircle(cen, r * 0.72, ink);
  }
  c.drawCircle(cen, 960, ink);
  c.drawPath(_polygon(cen, 90, 6, 0), ink);
  c.drawCircle(cen, 40, ink);
  for (var i = 0; i < 6; i++) {
    final a = i * math.pi / 3;
    c.drawLine(_polar(cen, 40, a), _polar(cen, 90, a), ink);
  }
}

void _rosette(Canvas c, Size s) {
  final ink = _ink(6);
  final cen = Offset(s.width / 2, s.height / 2);
  const n = 12;
  c.drawCircle(cen, 950, ink);
  c.drawCircle(cen, 120, ink);
  c.drawPath(_star(cen, 120, 60, 6, 0), ink);
  for (var i = 0; i < n; i++) {
    final a = i * 2 * math.pi / n;
    // archi gotici
    final p1 = _polar(cen, 120, a - math.pi / n);
    final p2 = _polar(cen, 120, a + math.pi / n);
    final top = _polar(cen, 820, a);
    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..quadraticBezierTo(_polar(cen, 700, a - math.pi / n).dx, _polar(cen, 700, a - math.pi / n).dy, top.dx, top.dy)
      ..quadraticBezierTo(_polar(cen, 700, a + math.pi / n).dx, _polar(cen, 700, a + math.pi / n).dy, p2.dx, p2.dy);
    c.drawPath(path, ink);
    c.drawCircle(_polar(cen, 560, a), 70, ink);
    c.drawPath(_star(_polar(cen, 560, a), 50, 25, 4, a), ink);
    c.drawCircle(_polar(cen, 330, a), 45, ink);
    c.drawCircle(_polar(cen, 880, a + math.pi / n), 50, ink);
  }
}

void _butterfly(Canvas c, Size s) {
  final ink = _ink(7);
  final cx = s.width / 2, cy = s.height / 2;
  for (final dir in [-1.0, 1.0]) {
    // ala superiore
    final up = Path()
      ..moveTo(cx + dir * 30, cy - 60)
      ..cubicTo(cx + dir * 250, cy - 650, cx + dir * 880, cy - 700, cx + dir * 860, cy - 330)
      ..cubicTo(cx + dir * 840, cy - 80, cx + dir * 400, cy + 20, cx + dir * 30, cy + 10)
      ..close();
    c.drawPath(up, ink);
    // ala inferiore
    final low = Path()
      ..moveTo(cx + dir * 30, cy + 30)
      ..cubicTo(cx + dir * 450, cy + 40, cx + dir * 760, cy + 300, cx + dir * 600, cy + 560)
      ..cubicTo(cx + dir * 450, cy + 760, cx + dir * 150, cy + 500, cx + dir * 25, cy + 200)
      ..close();
    c.drawPath(low, ink);
    // decorazioni
    c.drawCircle(Offset(cx + dir * 580, cy - 380), 120, ink);
    c.drawCircle(Offset(cx + dir * 580, cy - 380), 55, ink);
    c.drawCircle(Offset(cx + dir * 330, cy - 230), 60, ink);
    c.drawPath(_petal(Offset(cx + dir * 120, cy - 40), Offset(cx + dir * 700, cy - 150), 50), ink);
    c.drawCircle(Offset(cx + dir * 450, cy + 320), 90, ink);
    c.drawCircle(Offset(cx + dir * 260, cy + 250), 40, ink);
    c.drawCircle(Offset(cx + dir * 560, cy + 520), 35, ink);
    // antenna
    final ant = Path()
      ..moveTo(cx + dir * 10, cy - 300)
      ..quadraticBezierTo(cx + dir * 60, cy - 520, cx + dir * 200, cy - 620);
    c.drawPath(ant, ink);
    c.drawCircle(Offset(cx + dir * 215, cy - 635), 22, ink);
  }
  // corpo
  c.drawOval(Rect.fromCenter(center: Offset(cx, cy + 80), width: 70, height: 520), ink);
  c.drawCircle(Offset(cx, cy - 250), 55, ink);
  for (var i = 0; i < 6; i++) {
    final y = cy - 120 + i * 70.0;
    c.drawLine(Offset(cx - 33, y), Offset(cx + 33, y), ink);
  }
}

void _flowerPot(Canvas c, Size s) {
  final ink = _ink(7);
  final cx = s.width / 2;
  final cen = Offset(cx, 640);
  // gambo
  final stem = Path()
    ..moveTo(cx - 14, 800)
    ..quadraticBezierTo(cx - 40, 1150, cx - 14, 1460)
    ..lineTo(cx + 14, 1460)
    ..quadraticBezierTo(cx - 10, 1150, cx + 14, 800)
    ..close();
  c.drawPath(stem, ink);
  // foglie
  c.drawPath(_petal(Offset(cx - 20, 1200), Offset(cx - 420, 1000), 110), ink);
  c.drawLine(Offset(cx - 20, 1200), Offset(cx - 400, 1006), ink);
  c.drawPath(_petal(Offset(cx + 10, 1320), Offset(cx + 430, 1120), 110), ink);
  c.drawLine(Offset(cx + 10, 1320), Offset(cx + 410, 1126), ink);
  // petali esterni e interni
  for (var i = 0; i < 10; i++) {
    final a = i * math.pi / 5;
    c.drawPath(_roundPetal(_polar(cen, 120, a), _polar(cen, 420, a), 110), ink);
  }
  for (var i = 0; i < 10; i++) {
    final a = i * math.pi / 5 + math.pi / 10;
    c.drawPath(_petal(_polar(cen, 120, a), _polar(cen, 280, a), 55), ink);
  }
  c.drawCircle(cen, 130, ink);
  for (var i = 0; i < 7; i++) {
    final a = i * 2 * math.pi / 7;
    c.drawCircle(_polar(cen, 70, a), 26, ink);
  }
  c.drawCircle(cen, 30, ink);
  // vaso
  final pot = Path()
    ..moveTo(cx - 330, 1460)
    ..lineTo(cx + 330, 1460)
    ..lineTo(cx + 260, 1960)
    ..lineTo(cx - 260, 1960)
    ..close();
  c.drawPath(pot, ink);
  c.drawRect(Rect.fromLTRB(cx - 370, 1400, cx + 370, 1540), ink);
  for (var i = 0; i < 4; i++) {
    c.drawPath(_heart(Offset(cx - 180 + i * 120.0, 1720), 120), ink);
  }
}

void _fish(Canvas c, Size s) {
  final ink = _ink(7);
  final cy = s.height / 2;
  final body = Path()
    ..moveTo(330, cy)
    ..cubicTo(520, cy - 520, 1250, cy - 520, 1480, cy)
    ..cubicTo(1250, cy + 520, 520, cy + 520, 330, cy)
    ..close();
  c.drawPath(body, ink);
  // coda
  final tail = Path()
    ..moveTo(1460, cy)
    ..lineTo(1880, cy - 330)
    ..quadraticBezierTo(1780, cy, 1880, cy + 330)
    ..close();
  c.drawPath(tail, ink);
  c.drawLine(Offset(1520, cy), Offset(1800, cy - 180), ink);
  c.drawLine(Offset(1520, cy), Offset(1800, cy + 180), ink);
  // pinne
  final top = Path()
    ..moveTo(700, cy - 370)
    ..quadraticBezierTo(900, cy - 640, 1180, cy - 380);
  c.drawPath(top, ink);
  final bottom = Path()
    ..moveTo(820, cy + 380)
    ..quadraticBezierTo(950, cy + 560, 1100, cy + 370);
  c.drawPath(bottom, ink);
  c.drawPath(_petal(const Offset(760, 0) + Offset(0, cy + 60), Offset(980, cy + 190), 60), ink);
  // occhio e bocca
  c.drawCircle(Offset(520, cy - 90), 70, ink);
  c.drawCircle(Offset(535, cy - 95), 28, ink);
  c.drawLine(Offset(345, cy + 20), Offset(430, cy + 40), ink);
  // branchia
  final gill = Path()
    ..moveTo(680, cy - 250)
    ..quadraticBezierTo(780, cy, 680, cy + 250);
  c.drawPath(gill, ink);
  // squame
  for (var row = -2; row <= 2; row++) {
    for (var col = 0; col < 5; col++) {
      final x = 830 + col * 120.0 + (row.isEven ? 0 : 60);
      final y = cy + row * 110.0;
      final rect = Rect.fromCircle(center: Offset(x, y), radius: 60);
      c.drawArc(rect, -math.pi / 2, math.pi, false, ink);
    }
  }
  // bolle e alghe
  for (final b in [const Offset(240, 300), const Offset(180, 180), const Offset(260, 110)]) {
    c.drawCircle(b, b.dy == 300 ? 50 : 32, ink);
  }
  for (var i = 0; i < 4; i++) {
    final x = 1650.0 + i * 90;
    c.drawPath(_petal(Offset(x, s.height - 30), Offset(x + 40, s.height - 420 + i * 40), 45), ink);
  }
  c.drawLine(Offset(0, s.height - 30), Offset(s.width, s.height - 30), ink);
}

void _house(Canvas c, Size s) {
  final ink = _ink(7);
  final ground = s.height - 220;
  c.drawLine(Offset(0, ground), Offset(s.width, ground), ink);
  // casa
  c.drawRect(Rect.fromLTRB(500, 650, 1250, ground), ink);
  final roof = Path()
    ..moveTo(430, 660)
    ..lineTo(875, 260)
    ..lineTo(1320, 660)
    ..close();
  c.drawPath(roof, ink);
  c.drawRect(Rect.fromLTRB(1060, 330, 1160, 520), ink);
  c.drawRect(Rect.fromLTRB(780, 920, 970, ground), ink);
  c.drawCircle(const Offset(940, 1080), 14, ink);
  for (final x in [560.0, 1040.0]) {
    final r = Rect.fromLTWH(x, 760, 150, 150);
    c.drawRect(r, ink);
    c.drawLine(r.topCenter, r.bottomCenter, ink);
    c.drawLine(r.centerLeft, r.centerRight, ink);
  }
  c.drawCircle(const Offset(875, 500), 70, ink);
  // sentiero
  final path = Path()
    ..moveTo(780, ground)
    ..quadraticBezierTo(700, ground + 120, 560, s.height)
    ..moveTo(970, ground)
    ..quadraticBezierTo(1050, ground + 120, 1180, s.height);
  c.drawPath(path, ink);
  // albero
  c.drawRect(Rect.fromLTRB(1560, 820, 1640, ground), ink);
  for (final o in [const Offset(1600, 640), const Offset(1480, 760), const Offset(1720, 760), const Offset(1600, 860)]) {
    c.drawCircle(o, 150, ink);
  }
  // sole
  const sun = Offset(250, 250);
  c.drawCircle(sun, 110, ink);
  for (var i = 0; i < 12; i++) {
    final a = i * math.pi / 6;
    final p = Path()
      ..moveTo(_polar(sun, 135, a - 0.12).dx, _polar(sun, 135, a - 0.12).dy)
      ..lineTo(_polar(sun, 210, a).dx, _polar(sun, 210, a).dy)
      ..lineTo(_polar(sun, 135, a + 0.12).dx, _polar(sun, 135, a + 0.12).dy)
      ..close();
    c.drawPath(p, ink);
  }
  // nuvola
  for (final o in [const Offset(1500, 200), const Offset(1610, 160), const Offset(1720, 210), const Offset(1610, 250)]) {
    c.drawCircle(o, 85, ink);
  }
  // fiori sul prato
  for (var i = 0; i < 6; i++) {
    final f = Offset(140.0 + i * 60 + (i.isEven ? 0 : 20), ground + 110);
    c.drawCircle(f, 16, ink);
    for (var k = 0; k < 5; k++) {
      c.drawCircle(_polar(f, 32, k * 2 * math.pi / 5), 16, ink);
    }
  }
}

void _landscape(Canvas c, Size s) {
  final ink = _ink(7);
  final w = s.width, h = s.height;
  final m1 = Path()
    ..moveTo(0, 850)
    ..lineTo(420, 360)
    ..lineTo(700, 640)
    ..lineTo(1000, 250)
    ..lineTo(1420, 760)
    ..lineTo(1700, 430)
    ..lineTo(w, 800);
  c.drawPath(m1, ink);
  // neve sulle cime
  final snow = Path()
    ..moveTo(330, 465)
    ..lineTo(420, 360)
    ..lineTo(510, 450)
    ..lineTo(460, 430)
    ..lineTo(420, 470)
    ..lineTo(380, 440)
    ..close()
    ..moveTo(900, 372)
    ..lineTo(1000, 250)
    ..lineTo(1100, 372)
    ..lineTo(1040, 350)
    ..lineTo(1000, 390)
    ..lineTo(960, 350)
    ..close();
  c.drawPath(snow, ink);
  // lago e colline
  c.drawOval(Rect.fromLTRB(300, 980, 1250, 1220), ink);
  final hill = Path()
    ..moveTo(0, 940)
    ..quadraticBezierTo(500, 820, 1000, 930)
    ..quadraticBezierTo(1500, 1030, w, 900);
  c.drawPath(hill, ink);
  c.drawLine(Offset(0, 1300), Offset(w, 1300), ink);
  // sole
  c.drawCircle(const Offset(1650, 220), 120, ink);
  // alberi
  for (var i = 0; i < 5; i++) {
    final x = 1380.0 + i * 120;
    final y = 1150.0 + (i.isEven ? 0 : 40);
    final t = Path()
      ..moveTo(x, y - 300)
      ..lineTo(x + 90, y - 40)
      ..lineTo(x - 90, y - 40)
      ..close();
    c.drawPath(t, ink);
    c.drawRect(Rect.fromLTRB(x - 18, y - 40, x + 18, y + 60), ink);
  }
  // uccelli
  for (final b in [const Offset(600, 200), const Offset(720, 160), const Offset(680, 260)]) {
    final p = Path()
      ..moveTo(b.dx - 40, b.dy)
      ..quadraticBezierTo(b.dx - 20, b.dy - 25, b.dx, b.dy)
      ..quadraticBezierTo(b.dx + 20, b.dy - 25, b.dx + 40, b.dy);
    c.drawPath(p, ink);
  }
  // barchetta
  final boat = Path()
    ..moveTo(650, 1080)
    ..lineTo(900, 1080)
    ..lineTo(850, 1140)
    ..lineTo(700, 1140)
    ..close()
    ..moveTo(780, 1080)
    ..lineTo(780, 930)
    ..lineTo(880, 1060)
    ..close();
  c.drawPath(boat, ink);
  c.drawLine(Offset(0, h - 40), Offset(w, h - 40), ink);
}

void _stainedGlass(Canvas c, Size s) {
  final ink = _ink(9);
  final rnd = math.Random(7);
  final rect = Rect.fromLTWH(40, 40, s.width - 80, s.height - 80);
  c.drawRect(rect, ink);
  c.save();
  c.clipRect(rect);
  for (var i = 0; i < 16; i++) {
    final a = Offset(rect.left + rnd.nextDouble() * rect.width, rect.top);
    final b = Offset(rect.left + rnd.nextDouble() * rect.width, rect.bottom);
    final p1 = Offset(rect.left, rect.top + rnd.nextDouble() * rect.height);
    final p2 = Offset(rect.right, rect.top + rnd.nextDouble() * rect.height);
    c.drawLine(i.isEven ? a : p1, i.isEven ? b : p2, ink);
  }
  for (var i = 0; i < 6; i++) {
    c.drawCircle(
        Offset(rect.left + rnd.nextDouble() * rect.width, rect.top + rnd.nextDouble() * rect.height),
        80 + rnd.nextDouble() * 200,
        ink);
  }
  c.restore();
}

void _hearts(Canvas c, Size s) {
  final ink = _ink(6);
  _frame(c, s, 6);
  const cols = 4, rows = 4;
  final cw = s.width / cols, ch = s.height / rows;
  for (var r = 0; r < rows; r++) {
    for (var k = 0; k < cols; k++) {
      final cen = Offset(cw * (k + 0.5), ch * (r + 0.55));
      c.drawPath(_heart(cen, cw * 0.9), ink);
      c.drawPath(_heart(cen.translate(0, -cw * 0.02), cw * 0.55), ink);
      if ((r + k).isEven) {
        c.drawPath(_heart(cen.translate(0, -cw * 0.04), cw * 0.25), ink);
      } else {
        c.drawCircle(cen.translate(0, -cw * 0.05), cw * 0.06, ink);
      }
    }
  }
}

void _hexagons(Canvas c, Size s) {
  final ink = _ink(6);
  const r = 150.0;
  final w = math.sqrt(3) * r;
  for (var row = -1; row < s.height / (1.5 * r) + 1; row++) {
    for (var col = -1; col < s.width / w + 1; col++) {
      final cen = Offset(col * w + (row.isOdd ? w / 2 : 0), row * 1.5 * r);
      c.drawPath(_polygon(cen, r, 6, math.pi / 6), ink);
      if ((row + col) % 3 == 0) {
        c.drawPath(_star(cen, r * 0.7, r * 0.35, 6, -math.pi / 2), ink);
      } else if ((row + col) % 3 == 1) {
        c.drawCircle(cen, r * 0.5, ink);
        c.drawPath(_polygon(cen, r * 0.5, 3, -math.pi / 2), ink);
      } else {
        c.drawPath(_polygon(cen, r * 0.6, 6, 0), ink);
      }
    }
  }
}

void _starsMoons(Canvas c, Size s) {
  final ink = _ink(6);
  _frame(c, s, 6);
  final rnd = math.Random(3);
  // luna grande
  final moon = Path()
    ..addOval(Rect.fromCircle(center: const Offset(520, 560), radius: 330));
  final cut = Path()..addOval(Rect.fromCircle(center: const Offset(680, 470), radius: 300));
  c.drawPath(Path.combine(PathOperation.difference, moon, cut), ink);
  // stelle
  final placed = <Offset>[];
  var tries = 0;
  while (placed.length < 22 && tries < 2000) {
    tries++;
    final p = Offset(120 + rnd.nextDouble() * (s.width - 240), 120 + rnd.nextDouble() * (s.height - 240));
    final rr = 50 + rnd.nextDouble() * 70;
    if ((p - const Offset(520, 560)).distance < 420) continue;
    if (placed.any((q) => (q - p).distance < 220)) continue;
    placed.add(p);
    c.drawPath(_star(p, rr, rr * 0.45, 5, -math.pi / 2), ink);
    if (rr > 90) c.drawCircle(p, rr * 0.2, ink);
  }
  // nuvolette
  for (final o in [const Offset(1500, 1150), const Offset(1300, 1200)]) {
    for (var k = 0; k < 3; k++) {
      c.drawCircle(o + Offset(k * 70.0, (k == 1 ? -40 : 0)), 70, ink);
    }
  }
}
