// relevance_engine.dart
// Dart port of RelevanceEngine.kt
// Handles Tamil music mood detection, language detection, song scoring & deduplication

import '../models/models.dart';

enum SongMood {
  ganaFolk,
  introMass,
  melodyRomance,
  partyKuthu,
  sadHeartbreak,
  motivationInspiring,
  devotional,
  general,
}

class RelevanceEngine {
  RelevanceEngine._();

  // ── Keyword Lists ──────────────────────────────────────────────────────────

  static const _ganaKeywords = [
    'gana', 'gaana', 'marana gana', 'chennai gana', 'local gana', 'pullingo',
    'danga maari', 'kallamanna', 'tasakku', 'tasaku', 'aaluma doluma', 'jithu jilladi',
    'varuthu da gaana', 'athana pathana', 'ootaanda', 'enna pulla', 'adangatha asuran',
    'dappan', 'dappankuthu', 'thara local', 'oru kuchi', 'madura', 'karuppu nerathazhagi',
    'chinna machan', 'sandakozhi', 'paruthiveeran', 'sooravali', 'komban', 'asuran',
    'nattu koothu', 'folk', 'therukural', 'oppari', 'villupaattu', 'gumbalaga suthuvom',
    'morattu single', 'vaadi pulla vaadi', 'chill bro', 'kattikida', 'kattu kattu', 'machan meesa'
  ];

  static const _ganaArtists = [
    'gana bala', 'marana gana viji', 'gana stephen', 'gana prabha',
    'gana ulaganathan', 'gana vinoth', 'gana muthu', 'anthony daasan',
    'velmurugan', 'deva', 'thenisai thendral', 'kidakkuzhi sabaritha',
    'chinna ponnu', 'rokesh', 'kabilan vairamuthu'
  ];

  static const _introMassKeywords = [
    'intro', 'mass', 'hero', 'entry', 'hukum', 'alappara', 'naa ready',
    'badass', 'hunter', 'vantaar', 'hunter vantaar', 'matta', 'whistle', 'neruppu', 'marana',
    'vaathi', 'dharala', 'jalabulanjangu', 'arabic kuthu', 'verithanam',
    'aalaporaan', 'theemai dhaan', 'beast mode', 'leo', 'jailer', 'coolie', 'coolie disco',
    'master', 'petta', 'kabali', 'mersal', 'vikram', 'vettaiyan', 'kanguva',
    'bloody', 'power', 'roar', 'tiger', 'singam', 'attitude', 'anthem', 'theme', 'bgm'
  ];

  static const _melodyKeywords = [
    'melody', 'love', 'kadhal', 'kaadhal', 'kadhalan', 'kadhale', 'kadhalum',
    'kadhalaada', 'kadhalae', 'kaadhalin', 'kaadhale', 'kaadhalan', 'kadhali',
    'romance', 'romantic', 'soul', 'soulful', 'feel good', 'heart', 'sweet',
    'sweetheart', 'duet', 'kanave', 'kanavugal', 'nenjukkul', 'nenjam', 'nenjame',
    'nenjinile', 'nenjukulla', 'nenje', 'nenjil', 'marakkuma nenjam', 'vaseegara',
    'munbe vaa', 'thalli pogathey', 'thalli pogadhae', 'megham karukatha',
    'kannazhaga', 'poove', 'poovukku', 'oru manam', 'kurumugil', 'vennilave',
    'vennilavae', 'roja', 'minnale', 'vinnaithaandi', 'jeans', 'alaipayuthey',
    'vizhiyil', 'vizhigal', 'uyirin', 'uyire', 'uyirae', 'aaruyire', 'aaruyirae',
    'kannana', 'kannaana', 'kannaana kanney', 'katchi sera', 'unakkul',
    'unakkul naane', 'pirai', 'enodu', 'ennodu', 'poove sempoove',
    'ennodu nee irundhal', 'unakkenna venum sollu', 'kadhale kadhale',
    'kannamma', 'anbe', 'anbae', 'anbendra', 'anbulla', 'anbil', 'anbil avan',
    'thaen thaen', 'mayakkama', 'un perai solla', 'suttum vizhi', 'oru dheyvam thantha',
    'pookkal pookkum', 'hosanna', 'en jeevan', 'new york nagaram',
    'innum konjam neram', 'maruvaarthai', 'maruvarthai', 'un vizhigalil',
    'kanave kanave', 'neeyum naanum', 'avalum naanum', 'usure', 'usuru',
    'usure poguthey', 'usure pogudhey', 'nira', 'vizhi moodi', 'partha mudhal',
    'paartha mudhal', 'venmathi', 'sirimathii', 'yelo pullelo', 'prema',
    'premam', 'priya', 'priyathama', 'sakhi', 'ninnila', 'samajavaragamana',
    'geetha govindam', 'chuttamalle', 'valayapatti', 'thangamey', 'thangame',
    'sirikkadhey', 'po indru neeyaga', 'ey inge paaru', 'oh penne', 'bae',
    'spark', 'mella mella', 'aagayam', 'mudhal mazhai', 'anbae peranbae',
    'nenaithu nenaithu', 'en navel', 'adiye', 'hasili fisili', 'pennie', 'penne',
    'yaakai', 'vizhi', 'kannil', 'kannukulle', 'kannula', 'kannala', 'kaatru',
    'kaatrukkenna', 'malare', 'mallipoo', 'thooriga', 'gundu malli', 'dada',
    'sita ramam', 'lover', 'joe', 'vtv', 'vaaranam aayiram', 'raja rani',
    'neethaane', 'nanban', 'chellamma', 'siragugal', 'pudhu vellai mazhai',
    'chinna chinna asai', 'malare ninne', 'darshana', 'hridayam', 'enathaney',
    'omahana', 'azhage', 'azhagiye', 'orasaadha', 'high on love', 'kadhaippoma',
    'bodhaikaname', 'marandaye', 'parayuvaan', 'aathangara marame', 'senthoora',
    'yeno yeno', 'kaatrae en kaatrae', 'yaaro', 'yaro', 'thentral', 'thendral',
    'pesum', 'mounam', 'kavidhai', 'kavithai', 'rasathi', 'pesadha', 'kannukulle',
    'pala palakurakkum', 'kandaangi', 'visiri', 'adada mazhaida', 'mazhaiye',
    'mazhaikuruvi', 'pachai nirame', 'snehidhane', 'snegidhane', 'evano oruvan',
    'annul maele', 'mundhinam', 'ava enna', 'yennai arindhaal', 'swasamae',
    'swasame', 'thillana', 'kandukondain', 'aarariraro', 'thaalattu',
    'kannukkul pothivaippen', 'poovellam', 'ullam ketkume', 'mazhai thuli',
    'nenjil nenjil', 'kanmoodi', 'kaatru veliyidai', 'vaan', 'azhagiyae',
    'onakkaaga', 'bodhai kodhai', 'adiga adiga', 'inkem inkem', 'butta bomma',
    'choosi choodangane', 'chaleya', 'heeriye', 'kesariya', 'tum hi ho',
    'channa mereya', 'apna bana le', 'o maahi', 've kamleya', 'samjhawan',
    'agar tum saath ho', 'tere vaaste', 'shayad', 'hawayein',
    'phir aur kya chahiye', 'sajni', 'naina', 'ishq', 'mohabbat', 'deewana',
    'pyaar', 'dil', 'unplugged melody', 'acoustic love', 'love duet',
    'melody hits', 'love hits', 'kadhal hits', 'melody songs', 'love songs',
    'romantic hits', 'mudhal nee mudivum nee', 'naan pizhai', 'aasa kooda',
    'chillanjirukkiye', 'vilambara idaiveli', 'veyyon silli', 'kadhal sadugudu',
    'ennavale', 'kannalane', 'uyire uyire', 'poongatrile', 'malargale',
    'hey minnale', 'amaran', 'golden sparrow', 'dhinam dhinamum',
  ];

  static const _melodyArtists = [
    'sid sriram', 'pradeep kumar', 'shreya ghoshal', 'chinmayi', 'bombay jayashri',
    'haricharan', 'karthik', 'vijay prakash', 'swarnalatha', 's.p. balasubrahmanyam',
    'spb', 's. janaki', 'janaki', 'chithra', 'k.s. chithra', 'ks chithra', 'saindhavi',
    'kapil kapilan', 'hesham abdul wahab', 'stephen zechariah', 'dhibu ninan thomas',
    'jonita gandhi', 'shakthisree gopalan', 'unni menon', 'sujatha', 'sujatha mohan',
    'sadhana sargam', 'tippu', 'andrea jeremiah', 'sithara', 'naresh iyer',
    'shashaa tirupati', 'harini', 'anuradha sriram', 'chinmayee', 'govind vasantha',
    'sean roldan', 'alisha thomas', 'siddhu kumar'
  ];

  static const _kuthuKeywords = [
    'kuthu', 'koothu', 'kuththu', 'party', 'dance', 'dappan', 'dappankuthu',
    'rowdy baby', 'kaavaalaa', 'kavala', 'local', 'thara local', 'chilla',
    'goli soda', 'dandanakka', 'machan', 'donu donu', 'sodakku', 'sarattu vandiyila',
    'sarakku', 'vaathi coming', 'dippam dappam', 'thee thalapathy', 'nakku mukka',
    'tasakku', 'appa takkaru', 'aaluma doluma', 'jithu jilladi', 'jalabulanjangu',
    'naa ready', 'badass', 'matta', 'whistle', 'verithanam', 'ranjithame',
    'jimikki ponnu', 'otha sollaala', 'va machaney', 'gubeer', 'pottu thaakku',
    'pistah', 'jingunamani', 'vaadi pulla', 'varalam vaa', 'appadi podu',
    'ottagatha kattiko', 'bale lakka', 'oru kuchi', 'chinna machan', 'sandakozhi',
    'jimmiki kammal', 'enjoy enjaami', 'private party', 'chellamma', 'single pasanga',
    'rakita rakita', 'morattu single', 'danga maari', 'selfie pulla', 'open the tasmac',
    'ullaallaa', 'maari thara local', 'chill bro', 'jingi chakka', 'kacheri',
    'kalyanam than katti', 'machan meesa', 'aal thotta boopathy', 'thirunelveli halwada',
    'karuppu nerathazhagi', 'manmatha raasa', 'kurchi madathapetti', 'tauba tauba',
    'aayi nai', 'fast beat', 'dance beat', 'dj remix', 'party songs', 'kuthu songs',
    'kuthu hits', 'dance hits', 'party dance', 'manasilaayo', 'pathikichu', 'vidaamuyarchi',
  ];

  static const _sadKeywords = [
    'sad', 'breakup', 'pain', 'kanneer', 'pirivu', 'sogam', 'valigal',
    'thanimai', 'pogadha pogadha', 'en kanmani', 'nenje nenje', 'kannukulla',
    'valikidhu', 'po nee po', 'yen ennai pirindhai', 'idhu varai', 'yaaro ivan'
  ];

  static const _motivationKeywords = [
    'motivation', 'motivational', 'inspiring', 'inspiration', 'confidence',
    'hard work', 'struggle', 'success', 'vetri', 'vettri', 'poradu',
    'saadhithu', 'saadhikkalaam', 'nambikkai', 'kanavugal', 'uyarvu',
    'valarum', 'singapenney', 'ethir neechal', 'oruvan oruvan', 'vetri kodi kattu',
    'vaazhkai', 'velaiyilla pattathari', 'vip', 'surviva', 'neruppu da',
    'believer', 'unstoppable', 'hall of fame', 'aalaporaan thamizhan', 'aarambam',
    'thunivom', 'vidumurai', 'padayappa', 'baba', 'anbe sivam', 'jeithu',
    'jeippom', 'vijayam', 'dhillu', 'veera', 'porattam', 'valigalai thaandi',
    'kanavu', 'ezhunthu vaa', 'thuninthu nil', 'nimirndhu nil', 'unnal mudiyum',
    'vada chennai', 'soorarai pottru', 'rise', 'champion', 'warrior', 'anthem'
  ];

  static const _devotionalKeywords = [
    'devotional', 'bakthi', 'bhajan', 'god', 'murugan', 'shivan', 'siva',
    'ayyappa', 'ayyappan', 'vinayagar', 'ganesha', 'amman', 'krishna',
    'perumal', 'vishnu', 'venkateshwara', 'tirupati', 'hanuman', 'jesus',
    'allah', 'kavasam', 'namavali', 'suprabhatam', 'sairam', 'sai baba',
    'temple', 'pooja', 'aarathi', 'slokam', 'stotram', 'mahaan',
    'gayatri mantra', 'om namah shivaya', 'harivarasanam'
  ];

  static const _devotionalArtists = [
    'tms', 't.m. soundararajan', 'seerkazhi govindarajan', 'k.j. yesudas',
    'veeramani', 'bombay saradha', 'mahanadhi shobana', 'l.r. eswari'
  ];

  // ── Known Film Years ───────────────────────────────────────────────────────

  static const Map<String, int> knownFilmYears = {
    // 1990s
    'roja': 1992, 'gentleman': 1993, 'kadhalan': 1994, 'bombay': 1995,
    'baasha': 1995, 'muthu': 1995, 'indian': 1996, 'kadhal desam': 1996,
    'suryavamsam': 1997, 'jeans': 1998, 'mudhalvan': 1999,
    'padayappa': 1999, 'vaali': 1999, 'sangamam': 1999,
    // 2000s
    'kandukondain': 2000, 'alaipayuthey': 2000, 'kushi': 2000, 'rhythm': 2000,
    'minnale': 2001, 'dhill': 2001, 'dheena': 2001, 'nandha': 2001,
    'aanandham': 2001, 'shahjahan': 2001, 'run': 2002, 'gemini': 2002,
    'mounam pesiyadhe': 2002, 'samurai': 2002, 'baba': 2002, 'panchathanthiram': 2002,
    'red': 2002, 'villain': 2002, 'thamizhan': 2002,
    'dhool': 2003, 'saamy': 2003, 'kaakha kaakha': 2003, 'boys': 2003, 'thirumalai': 2003,
    'pithamagan': 2003, 'ghilli': 2004, 'aayutha ezhuthu': 2004, 'autograph': 2004,
    'manmadhan': 2004, '7g rainbow colony': 2004, '7g': 2004, 'madhurey': 2004,
    'anniyan': 2005, 'chandramukhi': 2005, 'ghajini': 2005, 'sachein': 2005,
    'thirupaachi': 2005, 'kanda naal mudhal': 2005,
    // 2006-2010
    'sillunu oru kadhal': 2006, 'pudhupettai': 2006, 'vettaiyaadu vilaiyaadu': 2006,
    'pokkiri': 2007, 'sivaji': 2007, 'billa': 2007, 'paruthiveeran': 2007, 'polladhavan': 2007,
    'dasavathaaram': 2008, 'vaaranam aayiram': 2008, 'subramaniapuram': 2008,
    'ayan': 2009, 'aadhavan': 2009, 'padikathavan': 2009,
    'paiyaa': 2010, 'vinnaithaandi varuvaayaa': 2010, 'madharasapattinam': 2010,
    'enthiran': 2010, 'singam': 2010,
    // 2011-2015
    'mankatha': 2011, 'mayakkam enna': 2011, '7aum arivu': 2011,
    '3': 2012, 'thuppakki': 2012, 'nanban': 2012,
    'raja rani': 2013, 'maryan': 2013, 'vanakkam chennai': 2013,
    'kaththi': 2014, 'vip': 2014, 'jigarthanda': 2014,
    'i': 2015, 'vedalam': 2015, 'naanum rowdy dhaan': 2015, 'ok kanmani': 2015,
    // 2016-2025
    'theri': 2016, 'kabali': 2016, '24': 2016,
    'mersal': 2017, 'vikram vedha': 2017, 'kaatru veliyidai': 2017,
    '96': 2018, 'sarkar': 2018, 'vada chennai': 2018,
    'bigil': 2019, 'petta': 2019, 'viswasam': 2019, 'kaithi': 2019, 'asuran': 2019,
    'soorarai pottru': 2020,
    'master': 2021, 'doctor': 2021, 'karnan': 2021,
    'vikram': 2022, 'ponniyin selvan': 2022, 'thiruchitrambalam': 2022,
    'beast': 2022, 'love today': 2022,
    'jailer': 2023, 'leo': 2023, 'varisu': 2023, 'chithha': 2023, 'joe': 2023,
    'lover': 2024, 'goat': 2024, 'vettaiyan': 2024, 'amaran': 2024,
  };

  // ── Playlist Exclusion ─────────────────────────────────────────────────────

  static final _playlistRegex = RegExp(
    r'\b(p{1,2}laylist|jukebox|audio jukebox|video jukebox|full album|all songs|songs collection|best of|non stop|nonstop|compilation|mashup|mega mix|megamix|discography|top \d+|hit songs collection)\b',
    caseSensitive: false,
  );

  // ── Core Methods ───────────────────────────────────────────────────────────

  static String _normalize(String? text) {
    return (text ?? '')
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-zA-Z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String normalizeLanguage(String? lang) {
    if (lang == null || lang.trim().isEmpty) return 'tamil';
    final clean = lang.trim().toLowerCase();
    switch (clean) {
      case 'ta':
      case 'tamil':
        return 'tamil';
      case 'te':
      case 'telugu':
        return 'telugu';
      case 'hi':
      case 'hindi':
        return 'hindi';
      case 'ml':
      case 'malayalam':
        return 'malayalam';
      case 'kn':
      case 'kannada':
        return 'kannada';
      case 'pa':
      case 'punjabi':
        return 'punjabi';
      case 'en':
      case 'english':
        return 'english';
      default:
        return clean;
    }
  }

  static String detectSongLanguage(Song song) {
    if (song.language.isNotEmpty) {
      final normalized = normalizeLanguage(song.language);
      if (normalized != 'unknown') return normalized;
    }

    final combined = '${song.title} ${song.channelTitle}'.toLowerCase();

    // Unicode script detection
    if (RegExp(r'[\u0B80-\u0BFF]').hasMatch(combined)) return 'tamil';
    if (RegExp(r'[\u0C00-\u0C7F]').hasMatch(combined)) return 'telugu';
    if (RegExp(r'[\u0D00-\u0D7F]').hasMatch(combined)) return 'malayalam';
    if (RegExp(r'[\u0C80-\u0CFF]').hasMatch(combined)) return 'kannada';
    if (RegExp(r'[\u0900-\u097F]').hasMatch(combined)) return 'hindi';
    if (RegExp(r'[\u0A00-\u0A7F]').hasMatch(combined)) return 'punjabi';

    // Language keyword tokens
    final langPatterns = {
      'tamil': RegExp(r'\b(tamil|kollywood|tamizh)\b', caseSensitive: false),
      'telugu': RegExp(r'\b(telugu|tollywood)\b', caseSensitive: false),
      'malayalam': RegExp(r'\b(malayalam|mollywood)\b', caseSensitive: false),
      'kannada': RegExp(r'\b(kannada|sandalwood)\b', caseSensitive: false),
      'hindi': RegExp(r'\b(hindi|bollywood)\b', caseSensitive: false),
      'punjabi': RegExp(r'\b(punjabi)\b', caseSensitive: false),
      'english': RegExp(r'\b(english|hollywood)\b', caseSensitive: false),
    };
    for (final entry in langPatterns.entries) {
      if (entry.value.hasMatch(combined)) return entry.key;
    }

    // Telugu artist/label heuristics
    if (RegExp(
      r'thaman|s thaman|devi sri prasad|dsp\b|keeravani|samajavaragamana|butta bomma|srivalli|pushpa|devara|salaar|chuttamalle',
      caseSensitive: false,
    ).hasMatch(combined)) {
      return 'telugu';
    }

    // Hindi
    if (RegExp(
      r'arijit singh|pritam|badshah|armaan malik|neha kakkar|t-series|tseries|zee music|tum hi ho|channa mereya|kesariya|tauba tauba',
      caseSensitive: false,
    ).hasMatch(combined)) {
      return 'hindi';
    }

    // Malayalam
    if (RegExp(
      r'sushin shyam|dabzee|jassie gift|shaan rahman|gopi sundar|hesham abdul wahab|muzik247|manorama music|premam|hridayam|malare ninne|darshana|manjummel boys',
      caseSensitive: false,
    ).hasMatch(combined)) {
      return 'malayalam';
    }

    // Kannada
    if (RegExp(
      r'arjun janya|b ajaneesh loknath|ravi basrur|v harikrishna|anand audio|jhankar music|kgf|kantara',
      caseSensitive: false,
    ).hasMatch(combined)) {
      return 'kannada';
    }

    // Punjabi
    if (RegExp(
      r'diljit dosanjh|sidhu moose|ap dhillon|karan aujla|honey singh|guru randhawa|ammy virk|b praak|speed records',
      caseSensitive: false,
    ).hasMatch(combined)) {
      return 'punjabi';
    }

    // English
    if (RegExp(
      r'ed sheeran|taylor swift|billie eilish|the weeknd|dua lipa|coldplay|eminem|drake|post malone|bruno mars|justin bieber',
      caseSensitive: false,
    ).hasMatch(combined)) {
      return 'english';
    }

    // Tamil artists
    if (RegExp(
      r'anirudh|a\.?r\.?\s?rahman|arr\b|yuvan|u1\b|harris jayaraj|vidyasagar|ilaiyaraaja|ilayaraja|santhosh narayanan|sana\b|g\.?v\.?\s?prakash|gv prakash|dhibu|sai abhyankkar|pradeep kumar|dhanush|gana bala|marana gana|anthony daasan|hiphop tamizha|sean roldan|sam cs|d imman|vijay antony|govind vasantha|justin prabhakaran|sony music south|think music india|thalapathy|vijay\b|ajith|rajini|kamal\b|suriya|sivakarthikeyan|vikram\b|silambarasan|simbu|vijay sethupathi|coolie|amaran|leo\b|jailer|thug life|vettaiyan',
      caseSensitive: false,
    ).hasMatch(combined)) {
      return 'tamil';
    }

    return '';
  }

  static bool isSongInLanguage(Song song, List<String> preferredLanguages) {
    final normLangs = preferredLanguages
        .map(normalizeLanguage)
        .where((l) => l.isNotEmpty)
        .toList();
    if (normLangs.isEmpty) return true;

    if (song.language.isNotEmpty) {
      final songNorm = normalizeLanguage(song.language);
      if (songNorm != 'unknown') return normLangs.contains(songNorm);
    }

    final detected = detectSongLanguage(song);
    if (detected.isNotEmpty) return normLangs.contains(detected);

    final allKnownLangs = ['tamil', 'telugu', 'hindi', 'malayalam', 'kannada', 'punjabi', 'english', 'bhojpuri', 'bengali', 'marathi', 'gujarati'];
    final nonPreferred = allKnownLangs.where((l) => !normLangs.contains(l)).toList();
    final text = '${song.title} ${song.channelTitle}'.toLowerCase();
    for (final np in nonPreferred) {
      if (RegExp('\\b$np\\b', caseSensitive: false).hasMatch(text)) return false;
    }

    if (normLangs.contains('tamil')) {
      final hasNonTamilTrace = RegExp(
        r't-series|tseries|zee music|tips official|yrf|aditya music|lahari music|muzik247|manorama music|anand audio|jhankar music|arijit|pritam|badshah|thaman|devi sri prasad|dsp\b|sushin shyam|dabzee|diljit|sidhu moose|b praak',
        caseSensitive: false,
      ).hasMatch(text);
      if (hasNonTamilTrace) return false;
      return true;
    }
    return false;
  }

  static SongMood detectSongMood(Song song) {
    final text = _normalize('${song.title} ${song.channelTitle}');

    // 1. Devotional
    if (_devotionalArtists.any(text.contains)) return SongMood.devotional;
    if (_devotionalKeywords.any(text.contains)) return SongMood.devotional;

    // 2. Motivational
    if (_motivationKeywords.any(text.contains)) return SongMood.motivationInspiring;

    // 3. Gaana / Folk
    if (_ganaArtists.any(text.contains)) return SongMood.ganaFolk;
    if (_ganaKeywords.any(text.contains)) return SongMood.ganaFolk;

    // 4. Sad
    if (_sadKeywords.any(text.contains)) return SongMood.sadHeartbreak;

    // 5. Intro / Mass
    if (_introMassKeywords.any(text.contains)) return SongMood.introMass;

    // 6. Party / Kuthu
    if (_kuthuKeywords.any(text.contains)) return SongMood.partyKuthu;

    // 7. Melody
    if (_melodyArtists.any(text.contains)) return SongMood.melodyRomance;
    if (_melodyKeywords.any(text.contains)) return SongMood.melodyRomance;

    return SongMood.general;
  }

  static String cleanBaseTitle(String? rawTitle) {
    if (rawTitle == null || rawTitle.isEmpty) return '';
    return rawTitle
        .toLowerCase()
        .replaceAll(RegExp(r'\b(official\s*(video|audio|lyrical?\s*video)?|lyrical?\s*video|video\s*song|full\s*song|audio\s*song|hd\s*video|4k|reprise|cover|instrumental|karaoke|acoustic|8d|remix|unplugged|slowed|reverb|status|bgm|ringtone|teaser|trailer|promo)\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\(.*?\)'), '')
        .replaceAll(RegExp(r'\[.*?\]'), '')
        .replaceAll(RegExp(r'\s*[|\u2013\u2014:-].*'), '')
        .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
        .trim();
  }

  static bool isPlaylistOrCompilation(Song song) {
    return _playlistRegex.hasMatch(song.title) || _playlistRegex.hasMatch(song.channelTitle);
  }

  static bool isSameSongOrDuplicate(Song songA, Song songB) {
    if (songA.videoId == songB.videoId) return true;

    final langA = songA.language.isEmpty ? detectSongLanguage(songA) : songA.language.toLowerCase();
    final langB = songB.language.isEmpty ? detectSongLanguage(songB) : songB.language.toLowerCase();
    if (langA.isNotEmpty && langB.isNotEmpty && langA != langB) return false;

    final baseA = cleanBaseTitle(songA.title);
    final baseB = cleanBaseTitle(songB.title);
    if (baseA.isEmpty || baseB.isEmpty) return false;
    if (baseA == baseB) return true;
    if (baseA.length >= 4 && baseB.contains(baseA)) return true;
    if (baseB.length >= 4 && baseA.contains(baseB)) return true;
    return false;
  }

  static int? extractReleaseYear(Song song) {
    if (song.year != null && song.year!.isNotEmpty) {
      final y = int.tryParse(song.year!.trim());
      if (y != null && y >= 1950 && y <= 2030) return y;
    }

    final cleanTitle = _normalize(song.title);
    final cleanChannel = _normalize(song.channelTitle);
    final combined = ' $cleanTitle $cleanChannel ';

    for (final entry in knownFilmYears.entries) {
      final normFilm = _normalize(entry.key);
      if (normFilm.length >= 2 && combined.contains(' $normFilm ')) {
        return entry.value;
      }
    }

    final regex = RegExp(r'\b(19[6-9]\d|20[0-2]\d)\b');
    for (final match in regex.allMatches('${song.title} ${song.channelTitle}')) {
      final y = int.tryParse(match.group(0) ?? '');
      if (y != null && y >= 1960 && y <= 2026) return y;
    }
    return null;
  }

  static String? detectSongEra(Song song) {
    final y = extractReleaseYear(song);
    if (y == null) return null;
    if (y < 1980) return '70s';
    if (y < 1990) return '80s';
    if (y < 2000) return '90s';
    if (y < 2010) return '2000s';
    if (y < 2020) return '2010s';
    return '2020s';
  }

  static String extractPrimaryArtist(String? channelOrArtist) {
    final norm = _normalize(channelOrArtist)
        .replaceAll(RegExp(r'topic|official|vevo|channel|sun tv|sony music south|think music india|wunderbar films'), '')
        .trim();

    if (norm.contains('anirudh')) return 'anirudh ravichander';
    if (norm.contains('rahman') || norm.contains('a r rahman')) return 'a r rahman';
    if (norm.contains('yuvan') || norm.contains('u1')) return 'yuvan shankar raja';
    if (norm.contains('harris')) return 'harris jayaraj';
    if (norm.contains('santhosh narayanan') || norm.contains('sana')) return 'santhosh narayanan';
    if (norm.contains('g v prakash') || norm.contains('gv prakash')) return 'g v prakash';
    if (norm.contains('ilaiyaraaja') || norm.contains('ilayaraja')) return 'ilaiyaraaja';
    if (norm.contains('sid sriram')) return 'sid sriram';
    if (norm.contains('gana bala')) return 'gana bala';
    if (norm.contains('marana gana viji')) return 'marana gana viji';
    if (norm.contains('anthony daasan')) return 'anthony daasan';
    if (norm.contains('deva')) return 'deva';
    return norm.split(' ').firstOrNull ?? '';
  }

  static int scoreSongRelevance(
    Song target,
    Song candidate,
    List<String> preferredLanguages, {
    Song? sessionSeed,
  }) {
    if (target.videoId == candidate.videoId) return -999;
    if (isPlaylistOrCompilation(candidate)) return -9999;
    if (isSameSongOrDuplicate(target, candidate)) return -999;

    final targetBase = cleanBaseTitle(target.title);
    final candBase = cleanBaseTitle(candidate.title);
    if (targetBase.length >= 4 && candBase.length >= 4) {
      if (targetBase == candBase || targetBase.contains(candBase) || candBase.contains(targetBase)) {
        return -999;
      }
    }

    final targetLang = target.language.isEmpty ? detectSongLanguage(target) : target.language.toLowerCase();
    final candidateLang = candidate.language.isEmpty ? detectSongLanguage(candidate) : candidate.language.toLowerCase();

    if (targetLang.isNotEmpty && candidateLang.isNotEmpty && targetLang != candidateLang) return -999;

    final requiredLangs = targetLang.isNotEmpty ? [targetLang] : preferredLanguages;
    if (!isSongInLanguage(candidate, requiredLangs)) return -999;

    var score = 0;
    final targetMood = detectSongMood(target);
    final candidateMood = detectSongMood(candidate);

    // Mood matching
    if (targetMood == SongMood.devotional || candidateMood == SongMood.devotional) {
      if (targetMood == SongMood.devotional && candidateMood == SongMood.devotional) {
        score += 120;
      } else {
        return -500;
      }
    } else if (targetMood == candidateMood && targetMood != SongMood.general) {
      score += 100;
    } else if (targetMood == candidateMood && targetMood == SongMood.general) {
      score += 60;
    } else if (targetMood == SongMood.motivationInspiring) {
      if (candidateMood == SongMood.introMass) {
        score += 35;
      } else {
        return -100;
      }
    } else if (targetMood == SongMood.melodyRomance) {
      if (candidateMood == SongMood.sadHeartbreak) {
        score += 25;
      } else {
        return -100;
      }
    } else if (targetMood == SongMood.sadHeartbreak) {
      if (candidateMood == SongMood.melodyRomance) {
        score += 25;
      } else {
        return -100;
      }
    } else if (targetMood == SongMood.partyKuthu) {
      if (candidateMood == SongMood.ganaFolk) {
        score += 50;
      } else if (candidateMood == SongMood.introMass) {
        score += 40;
      } else {
        return -100;
      }
    } else if (targetMood == SongMood.ganaFolk) {
      if (candidateMood == SongMood.partyKuthu) {
        score += 50;
      } else {
        return -100;
      }
    } else if (targetMood == SongMood.introMass) {
      if (candidateMood == SongMood.partyKuthu) {
        score += 45;
      } else if (candidateMood == SongMood.motivationInspiring) {
        score += 40;
      } else {
        return -100;
      }
    }

    if (score <= 0 && targetMood != SongMood.general) return -100;

    // Artist match
    final targetArtist = extractPrimaryArtist(target.channelTitle);
    final candidateArtist = extractPrimaryArtist(candidate.channelTitle);
    if (targetArtist.isNotEmpty && candidateArtist.isNotEmpty && targetArtist == candidateArtist) {
      score += 35;
    }

    // Film match
    final targetNorm = _normalize(target.title);
    final candNorm = _normalize(candidate.title);
    for (final film in knownFilmYears.keys) {
      if (film.length >= 4 && targetNorm.contains(film) && candNorm.contains(film)) {
        score += 25;
        break;
      }
    }

    // Era match
    final yearA = extractReleaseYear(target);
    final yearB = extractReleaseYear(candidate);
    if (yearA != null && yearB != null) {
      final diff = (yearA - yearB).abs();
      if (diff <= 3) {
        score += 45;
      } else if (diff <= 6) {
        score += 30;
      } else if (diff <= 10) {
        score += 15;
      } else if (diff <= 20) {
        score -= 30;
      } else {
        score -= 60;
      }
    }

    // Session seed drift prevention
    if (sessionSeed != null && sessionSeed.videoId != target.videoId) {
      final seedMood = detectSongMood(sessionSeed);
      if (candidateMood != seedMood) score -= 80;
      final seedYear = extractReleaseYear(sessionSeed);
      if (seedYear != null && yearB != null) {
        final seedDiff = (seedYear - yearB).abs();
        if (seedDiff > 12) score -= 25;
        if (seedDiff > 20) score -= 50;
      }
    }

    // Language boost
    for (final lang in preferredLanguages) {
      if (candNorm.contains(lang.toLowerCase())) {
        score += 20;
        break;
      }
    }

    return score;
  }

  static List<Song> buildRelevantQueue(
    Song target,
    List<Song> candidatePool, {
    List<String> preferredLanguages = const ['tamil'],
    int maxItems = 50,
    Song? sessionSeed,
  }) {
    final normLangs = preferredLanguages.isEmpty ? ['tamil'] : preferredLanguages;
    final others = candidatePool.where((s) =>
        s.videoId != target.videoId &&
        !isSameSongOrDuplicate(target, s) &&
        !isPlaylistOrCompilation(s) &&
        isSongInLanguage(s, normLangs)).toList();

    final scored = others
        .map((s) => MapEntry(s, scoreSongRelevance(target, s, normLangs, sessionSeed: sessionSeed)))
        .where((e) => e.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final seenBaseTitles = <String>{cleanBaseTitle(target.title)};
    final distinctOthers = <Song>[];
    for (final entry in scored) {
      final base = cleanBaseTitle(entry.key.title);
      if (base.isNotEmpty && !seenBaseTitles.contains(base) && !isSameSongOrDuplicate(target, entry.key)) {
        seenBaseTitles.add(base);
        distinctOthers.add(entry.key);
      }
      if (distinctOthers.length >= maxItems - 1) break;
    }

    return [target, ...distinctOthers].take(maxItems).toList();
  }

  static List<Song> deduplicateSongs(List<Song> songs) {
    if (songs.isEmpty) return [];
    final result = <Song>[];
    final seenIds = <String>{};
    final seenBaseTitles = <String>{};
    for (final song in songs) {
      if (song.title.isEmpty || isPlaylistOrCompilation(song)) continue;
      if (song.videoId.isNotEmpty && !seenIds.add(song.videoId)) continue;
      final base = cleanBaseTitle(song.title);
      if (base.isNotEmpty && !seenBaseTitles.add(base)) continue;
      if (result.none((s) => isSameSongOrDuplicate(s, song))) {
        result.add(song);
      }
    }
    return result;
  }

  static String getRelevantSearchQuery(Song song, {String preferredLang = 'tamil'}) {
    final lang = preferredLang.isEmpty ? 'tamil' : preferredLang.toLowerCase().trim();
    final mood = detectSongMood(song);
    final artist = extractPrimaryArtist(song.channelTitle);
    final artistPrefix = artist.isNotEmpty ? '$artist ' : '';
    final era = detectSongEra(song) != null ? '${detectSongEra(song)} ' : '';

    switch (mood) {
      case SongMood.motivationInspiring:
        return '$lang ${era}motivational inspiring confidence success hit songs $artistPrefix';
      case SongMood.melodyRomance:
        return '$lang ${era}feel good romantic love melody hit songs $artistPrefix';
      case SongMood.devotional:
        return '$lang devotional bakthi songs ${artistPrefix}temple prayers';
      case SongMood.ganaFolk:
        return '$lang ${era}gana songs ${artistPrefix}super hit marana gana kuthu';
      case SongMood.partyKuthu:
        return '$lang ${era}party kuthu dance fast beat songs $artistPrefix';
      case SongMood.introMass:
        return '$lang ${era}mass hero intro entry hit songs $artistPrefix';
      case SongMood.sadHeartbreak:
        return '$lang ${era}sad breakup emotional hit songs $artistPrefix';
      default:
        return artist.isNotEmpty
            ? '$artist $lang ${era}super hit songs'
            : '$lang ${era}top trending hit songs';
    }
  }

  static String getSafeThumbnailUrl(String? thumbnailUrl, {String videoId = ''}) {
    final raw = thumbnailUrl?.trim() ?? '';
    if (raw.isNotEmpty && !raw.contains('null') && !raw.endsWith('/default.jpg')) return raw;
    if (videoId.isNotEmpty && videoId.length == 11) {
      return 'https://img.youtube.com/vi/$videoId/hqdefault.jpg';
    }
    return raw.isNotEmpty && !raw.contains('null') ? raw : '';
  }
}

// Extension for collection.none
extension ListExtension<T> on List<T> {
  bool none(bool Function(T) test) => !any(test);
}
