import 'models.dart';

String _logo(String id) =>
    'https://a.espncdn.com/i/leaguelogos/soccer/500-dark/$id.png';
// Every slug below was verified live against ESPN's scoreboard endpoint
// (200 + valid leagues/events payload) before being listed.
final leagues = <LeagueDef>[
  // مصر
  const LeagueDef('egy.1', 'الدوري المصري', viaEgyptApi: true, group: 'مصر'),
  // إنجلترا
  LeagueDef('eng.1', 'الدوري الإنجليزي', logoUrl: _logo('23'), group: 'إنجلترا'),
  LeagueDef('eng.2', 'التشامبيونشيب', logoUrl: _logo('24'), group: 'إنجلترا'),
  LeagueDef('eng.fa', 'كأس الاتحاد الإنجليزي', logoUrl: _logo('40'), group: 'إنجلترا'),
  LeagueDef('eng.league_cup', 'كأس الرابطة الإنجليزية', logoUrl: _logo('41'), group: 'إنجلترا'),
  // إسبانيا
  LeagueDef('esp.1', 'الدوري الإسباني', logoUrl: _logo('15'), group: 'إسبانيا'),
  LeagueDef('esp.2', 'الدوري الإسباني الدرجة الثانية', logoUrl: _logo('107'), group: 'إسبانيا'),
  LeagueDef('esp.copa_del_rey', 'كأس ملك إسبانيا', logoUrl: _logo('80'), group: 'إسبانيا'),
  // إيطاليا
  LeagueDef('ita.1', 'الدوري الإيطالي', logoUrl: _logo('12'), group: 'إيطاليا'),
  // ESPN has no dark-path file for the Coppa Italia crest (2192 returns 404
  // under 500-dark and 200 under 500), which left a blank tile now that every
  // competition crest sits on a chip.
  LeagueDef('ita.coppa_italia', 'كأس إيطاليا',
      logoUrl: 'https://a.espncdn.com/i/leaguelogos/soccer/500/2192.png',
      group: 'إيطاليا'),
  // ألمانيا
  LeagueDef('ger.1', 'الدوري الألماني', logoUrl: _logo('10'), group: 'ألمانيا'),
  LeagueDef('ger.dfb_pokal', 'كأس ألمانيا', logoUrl: _logo('2061'), group: 'ألمانيا'),
  // فرنسا
  LeagueDef('fra.1', 'الدوري الفرنسي', logoUrl: _logo('9'), group: 'فرنسا'),
  LeagueDef('fra.coupe_de_france', 'كأس فرنسا', logoUrl: _logo('182'), group: 'فرنسا'),
  // أوروبا
  LeagueDef('uefa.champions', 'دوري أبطال أوروبا', logoUrl: _logo('2'), group: 'أوروبا'),
  LeagueDef('uefa.europa', 'الدوري الأوروبي', logoUrl: _logo('2310'), group: 'أوروبا'),
  LeagueDef('uefa.europa.conf', 'دوري المؤتمر الأوروبي', logoUrl: _logo('20296'), group: 'أوروبا'),
  // إفريقيا
  LeagueDef('caf.champions', 'دوري أبطال إفريقيا', logoUrl: _logo('2391'), group: 'إفريقيا'),
  // 365 carries this competition (id 627) and its own crest; the app routes it
  // through our image proxy like every other crest.
  const LeagueDef('caf.confed', 'كأس الكونفيدرالية الإفريقية',
      logoUrl: 'https://imagecache.365scores.com/image/upload/f_png,w_100/v1/Competitions/627',
      group: 'إفريقيا'),
  // دوريات أخرى
  LeagueDef('por.1', 'الدوري البرتغالي', logoUrl: _logo('14'), group: 'دوريات أخرى'),
  LeagueDef('ned.1', 'الدوري الهولندي', logoUrl: _logo('11'), group: 'دوريات أخرى'),
  LeagueDef('bel.1', 'الدوري البلجيكي', logoUrl: _logo('6'), group: 'دوريات أخرى'),
  LeagueDef('sco.1', 'الدوري الاسكتلندي', logoUrl: _logo('45'), group: 'دوريات أخرى'),
  LeagueDef('tur.1', 'الدوري التركي', logoUrl: _logo('18'), group: 'دوريات أخرى'),
  LeagueDef('usa.1', 'الدوري الأمريكي MLS', logoUrl: _logo('19'), group: 'دوريات أخرى'),
  // العالم
  LeagueDef('fifa.cwc', 'كأس العالم للأندية', logoUrl: _logo('1932'), group: 'العالم'),
  // ───────────────────────── سلة ─────────────────────────
  // Verified live: nba + mens-college-basketball scoreboards return real
  // events; euroleague excluded (ESPN feed stale/empty).
  // Basketball/tennis tile logos: URLs verified live from each sport's
  // scoreboard payload (ESPN serves them under teamlogos/leagues + icons).
  LeagueDef('nba', 'الدوري الأمريكي NBA',
      logoUrl: 'https://a.espncdn.com/i/teamlogos/leagues/500/nba.png',
      group: 'أمريكا', sport: 'basketball'),
  LeagueDef('mens-college-basketball', 'دوري الجامعات NCAA',
      logoUrl:
          'https://a.espncdn.com/redesign/assets/img/icons/NCAASports_MensBasketball.png',
      group: 'أمريكا', sport: 'basketball'),
  LeagueDef('wnba', 'الدوري الأمريكي للسيدات WNBA',
      logoUrl: 'https://a.espncdn.com/i/teamlogos/leagues/500/wnba.png',
      group: 'أمريكا', sport: 'basketball'),
  // ───────────────────────── تنس ─────────────────────────
  const LeagueDef('atp', 'جولة المحترفين ATP',
      logoUrl:
          'https://a.espncdn.com/combiner/i?img=/redesign/assets/img/icons/ESPN-icon-tennis.png',
      group: 'الرجال', sport: 'tennis'),
  const LeagueDef('wta', 'جولة المحترفات WTA',
      logoUrl:
          'https://a.espncdn.com/combiner/i?img=/redesign/assets/img/icons/ESPN-icon-tennis.png',
      group: 'السيدات', sport: 'tennis'),
];

/// Ordered (group, leagues) sections for pickers, one sport at a time.
List<MapEntry<String, List<LeagueDef>>> leagueGroups(
    {String sport = 'football'}) {
  final order = <String>[];
  final byGroup = <String, List<LeagueDef>>{};
  for (final l in leagues.where((l) => l.sport == sport)) {
    final g = l.group.isEmpty ? 'أخرى' : l.group;
    byGroup.putIfAbsent(g, () {
      order.add(g);
      return [];
    }).add(l);
  }
  return [for (final g in order) MapEntry(g, byGroup[g]!)];
}

LeagueDef? leagueDef(String slug) {
  for (final l in leagues) {
    if (l.slug == slug) return l;
  }
  return null;
}

String leagueNameAr(String slug, {String? fallback}) {
  for (final l in leagues) {
    if (l.slug == slug) return l.nameAr;
  }
  return fallback ?? slug;
}

/// Which app sport a league slug belongs to.
String sportOfLeague(String slug) {
  for (final l in leagues) {
    if (l.slug == slug) return l.sport;
  }
  return 'football';
}

/// ESPN API sport path segment for an app sport id.
String espnSportOf(String appSport) => sportById(appSport).espnSport;

String _norm(String s) {
  var t = s.toLowerCase();
  // Folded accents. The two strings are index-aligned one letter to one
  // letter: the previous table drifted by one from the 'i' group onward, so
  // Vitória, León and Çorum never matched their Arabic names.
  const from = 'áàâäãåéèêëíìîïóòôöõøúùûüçñýÿ';
  const to = 'aaaaaaeeeeiiiioooooouuuucnyy';
  assert(from.length == to.length);
  for (var i = 0; i < from.length; i++) {
    t = t.replaceAll(from[i], to[i]);
  }
  // Combining marks, if a provider sends decomposed text.
  t = t.replaceAll(RegExp(r'[\u0300-\u036f]'), '');
  return t.replaceAll('&', 'and').trim();
}

const _teamArRaw = <String, String>{
  // England
  'arsenal': 'أرسنال',
  'aston villa': 'أستون فيلا',
  'bournemouth': 'بورنموث',
  'brentford': 'برينتفورد',
  'brighton and hove albion': 'برايتون',
  'brighton': 'برايتون',
  'burnley': 'بيرنلي',
  'chelsea': 'تشيلسي',
  'crystal palace': 'كريستال بالاس',
  'everton': 'إيفرتون',
  'fulham': 'فولهام',
  'leeds united': 'ليدز يونايتد',
  'leicester city': 'ليستر سيتي',
  'liverpool': 'ليفربول',
  'luton town': 'لوتون تاون',
  'manchester city': 'مانشستر سيتي',
  'manchester united': 'مانشستر يونايتد',
  'newcastle united': 'نيوكاسل يونايتد',
  'nottingham forest': 'نوتينغهام فورست',
  'sheffield united': 'شيفيلد يونايتد',
  'sunderland': 'سندرلاند',
  'tottenham hotspur': 'توتنهام',
  'west ham united': 'وست هام',
  'wolverhampton wanderers': 'ولفرهامبتون',
  'ipswich town': 'إيبسويتش تاون',
  'hull city': 'هال سيتي',
  'southampton': 'ساوثهامبتون',
  // Spain
  'real madrid': 'ريال مدريد',
  'barcelona': 'برشلونة',
  'atletico madrid': 'أتلتيكو مدريد',
  'athletic club': 'أتلتيك بيلباو',
  'sevilla': 'إشبيلية',
  'valencia': 'فالنسيا',
  'villarreal': 'فياريال',
  'real sociedad': 'ريال سوسيداد',
  'real betis': 'ريال بيتيس',
  'girona': 'جيرونا',
  'getafe': 'خيتافي',
  'osasuna': 'أوساسونا',
  'celta vigo': 'سيلتا فيغو',
  'rayo vallecano': 'رايو فاليكانو',
  'mallorca': 'مايوركا',
  'alaves': 'ألافيس',
  'espanyol': 'إسبانيول',
  'las palmas': 'لاس بالماس',
  'levante': 'ليفانتي',
  'elche': 'إلتشي',
  'real oviedo': 'ريال أوفييدو',
  // Italy
  'inter': 'إنتر ميلان',
  'inter milan': 'إنتر ميلان',
  'ac milan': 'ميلان',
  'juventus': 'يوفنتوس',
  'napoli': 'نابولي',
  'roma': 'روما',
  'as roma': 'روما',
  'lazio': 'لاتسيو',
  'atalanta': 'أتالانتا',
  'fiorentina': 'فيورنتينا',
  'bologna': 'بولونيا',
  'torino': 'تورينو',
  'udinese': 'أودينيزي',
  'genoa': 'جنوى',
  'como': 'كومو',
  'parma': 'بارما',
  'hellas verona': 'هيلاس فيرونا',
  'cagliari': 'كالياري',
  'lecce': 'ليتشي',
  'sassuolo': 'ساسولو',
  'pisa': 'بيزا',
  'cremonese': 'كريمونيزي',
  // Germany
  'bayern munich': 'بايرن ميونخ',
  'borussia dortmund': 'بوروسيا دورتموند',
  'rb leipzig': 'لايبزيغ',
  'bayer leverkusen': 'باير ليفركوزن',
  'bayer 04 leverkusen': 'باير ليفركوزن',
  'vfb stuttgart': 'شتوتغارت',
  'eintracht frankfurt': 'آينتراخت فرانكفورت',
  'borussia monchengladbach': 'بوروسيا مونشنغلادباخ',
  'vfl wolfsburg': 'فولفسبورغ',
  'sc freiburg': 'فرايبورغ',
  'fc union berlin': 'يونيون برلين',
  '1. fc union berlin': 'يونيون برلين',
  'werder bremen': 'فيردر بريمن',
  'fc augsburg': 'أوغسبورغ',
  'vfl bochum': 'بوخوم',
  '1. fc koln': 'كولن',
  'fc koln': 'كولن',
  'hamburger sv': 'هامبورغ',
  'fc st. pauli': 'سانت باولي',
  '1. fc heidenheim': 'هايدنهايم',
  'tsg hoffenheim': 'هوفنهايم',
  'mainz 05': 'ماينتز',
  '1. fsv mainz 05': 'ماينتز',
  // France
  'paris saint-germain': 'باريس سان جيرمان',
  'psg': 'باريس سان جيرمان',
  'marseille': 'مارسيليا',
  'olympique marseille': 'مارسيليا',
  'monaco': 'موناكو',
  'as monaco': 'موناكو',
  'lyon': 'ليون',
  'olympique lyon': 'ليون',
  'lille': 'ليل',
  'nice': 'نيس',
  'lens': 'لانس',
  'rennes': 'رين',
  'strasbourg': 'ستراسبورغ',
  'toulouse': 'تولوز',
  'nantes': 'نانت',
  'brest': 'بريست',
  'auxerre': 'أوكسير',
  'le havre': 'لوهافر',
  'metz': 'ميتز',
  'lorient': 'لوريان',
  'paris fc': 'باريس إف سي',
  'angers': 'أنجيه',
  // Netherlands / Portugal / others in Europe
  'ajax': 'أياكس',
  'psv': 'آيندهوفن',
  'psv eindhoven': 'آيندهوفن',
  'feyenoord': 'فينورد',
  'benfica': 'بنفيكا',
  'porto': 'بورتو',
  'sporting cp': 'سبورتنغ لشبونة',
  'sporting': 'سبورتنغ لشبونة',
  'galatasaray': 'غلطة سراي',
  'fenerbahce': 'فنربخشة',
  'celtic': 'سيلتيك',
  'rangers': 'رينجرز',
  'olympiacos': 'أولمبياكوس',
  'club brugge': 'كلوب بروج',
  'shakhtar donetsk': 'شاختار دونيتسك',
  'slavia prague': 'سلافيا براغ',
  'red bull salzburg': 'ريد بول سالزبورغ',
  'fc salzburg': 'ريد بول سالزبورغ',
  'fc copenhagen': 'كوبنهاغن',
  'rb salzburg': 'ريد بول سالزبورغ',
  'besiktas': 'بشكتاش',
  'dinamo zagreb': 'دينامو زغرب',
  'levski sofia': 'ليفسكي صوفيا',
  'hapoel beer sheva': 'هبوعيل بئر السبع',
  "hapoel be'er sheva": 'هبوعيل بئر السبع',
  'hapoel be\'er': 'هبوعيل بئر السبع',
  'ararat-armenia': 'أرارات أرمينيا',
  'lech poznan': 'ليخ بوزنان',
  'union st.-gilloise': 'أونيون سان جيلواز',
  'union saint-gilloise': 'أونيون سان جيلواز',
  'viktoria plzen': 'فيكتوريا بلزن',
  'coventry city': 'كوفنتري سيتي',
  'young boys': 'يونغ بويز',
  // Egypt / Africa / Arab
  'al ahly': 'الأهلي',
  'al-ahly': 'الأهلي',
  'zamalek': 'الزمالك',
  'al zamalek': 'الزمالك',
  'pyramids': 'بيراميدز',
  'pyramids fc': 'بيراميدز',
  'al masry': 'المصري',
  'ismaily': 'الإسماعيلي',
  'al ittihad alexandria': 'الاتحاد السكندري',
  'smouha': 'سموحة',
  'enppi': 'إنبي',
  'national bank of egypt': 'البنك الأهلي',
  'ceramica cleopatra': 'سيراميكا كليوباترا',
  'modern sport': 'مودرن سبورت',
  'zed': 'زد إف سي',
  'esperance sportive de tunis': 'الترجي',
  'etoile sahel': 'النجم الساحلي',
  'etoile du sahel': 'النجم الساحلي',
  'zed fc': 'زد إف سي',
  'zamalek sc': 'الزمالك',
  'esperance': 'الترجي',
  'esperance de tunis': 'الترجي',
  'wydad': 'الوداد',
  'wydad ac': 'الوداد',
  'wydad casablanca': 'الوداد',
  'raja casablanca': 'الرجاء',
  'mamelodi sundowns': 'صن داونز',
  'orlando pirates': 'أورلاندو بايرتس',
  'al hilal omdurman': 'هلال السودان',
  'tp mazembe': 'مازيمبي',
  'simba': 'سيمبا',
  'young africans': 'يانغ أفريكانز',
  'asfar': 'الجيش الملكي',
  // Saudi
  'al hilal': 'الهلال',
  'al nassr': 'النصر',
  'al-nassr': 'النصر',
  'al ittihad': 'الاتحاد',
  'al-ittihad': 'الاتحاد',
  'al ahli': 'الأهلي السعودي',
  'al-ahli': 'الأهلي السعودي',
  // --- added for one-script tables (1.6.1) ---
  'deportivo': 'ديبورتيفو',
  'malaga': 'ملقا',
  'racing santander': 'راسينغ سانتاندير',
  'frosinone': 'فروزينوني',
  'internazionale': 'إنتر ميلان',
  'monza': 'مونزا',
  'venezia': 'فينيسيا',
  'fc cologne': 'كولن',
  'hamburg sv': 'هامبورغ',
  'mainz': 'ماينز',
  'sc paderborn 07': 'بادربورن',
  'sv elversberg': 'إلفرسبيرغ',
  'schalke 04': 'شالكه',
  'aj auxerre': 'أوكسير',
  'le havre ac': 'لوهافر',
  'le mans': 'لومان',
  'stade rennais': 'رين',
  'troyes': 'تروا',
  'academico de viseu': 'أكاديميكو دي فيزيو',
  'alverca': 'ألفيركا',
  'arouca': 'أروكا',
  'braga': 'براغا',
  'c.d. nacional': 'ناسيونال',
  'casa pia': 'كازا بيا',
  'estoril': 'إستوريل',
  'estrela': 'إستريلا',
  'fc famalicao': 'فاماليكاو',
  'gil vicente': 'غيل فيسنتي',
  'maritimo': 'ماريتيمو',
  'moreirense': 'موريرينسي',
  'rio ave': 'ريو أفي',
  'santa clara': 'سانتا كلارا',
  'vitoria de guimaraes': 'فيتوريا غيماريش',
  'ado den haag': 'أدو دن هاخ',
  'az alkmaar': 'ألكمار',
  'ajax amsterdam': 'أياكس',
  'excelsior': 'إكسلسيور',
  'fc groningen': 'غرونينغن',
  'fc twente': 'تفينتي',
  'fc utrecht': 'أوتريخت',
  'feyenoord rotterdam': 'فاينورد',
  'fortuna sittard': 'فورتونا سيتارد',
  'go ahead eagles': 'غو أهيد إيغلز',
  'heerenveen': 'هيرينفين',
  'nec nijmegen': 'نيميغن',
  'pec zwolle': 'زفوله',
  'sc cambuur': 'كامبور',
  'sparta rotterdam': 'سبارتا روتردام',
  'telstar': 'تيلستار',
  'willem ii': 'فيليم الثاني',
  'alanyaspor': 'ألانيا سبور',
  'amed sfk': 'آمد سبور',
  'caykur rizespor': 'ريزه سبور',
  'erzurum bb': 'إرزوروم سبور',
  'eyupspor': 'أيوب سبور',
  'gaziantep fk': 'غازي عنتاب',
  'genclerbirligi': 'غنتشلر بيرليغي',
  'goztepe': 'غوزتبه',
  'istanbul basaksehir': 'باشاك شهير',
  'kasimpasa': 'قاسم باشا',
  'kocaelispor': 'كوجالي سبور',
  'konyaspor': 'قونية سبور',
  'samsunspor': 'صامسون سبور',
  'trabzonspor': 'طرابزون سبور',
  'corum fk': 'تشوروم سبور',
  'abha': 'أبها',
  'al diriyah': 'الدرعية',
  'al ettifaq': 'الاتفاق',
  'al faisaly': 'الفيصلي',
  'al fateh': 'الفتح',
  'al fayha': 'الفيحاء',
  'al hazem': 'الحزم',
  'al khaleej': 'الخليج',
  'al kholood': 'الخلود',
  'al qadsiah': 'القادسية',
  'al riyadh': 'الرياض',
  'al shabab': 'الشباب',
  'al taawoun': 'التعاون',
  'neom sc': 'نيوم',
  'amazulu': 'أمازولو',
  'chippa united': 'تشيبا يونايتد',
  'durban city': 'ديربان سيتي',
  'golden arrows': 'غولدن أروز',
  'kaizer chiefs': 'كايزر تشيفز',
  'kruger united': 'كروغر يونايتد',
  'marumo gallants': 'مارومو غالانتس',
  'milford fc': 'ميلفورد',
  'polokwane city fc': 'بولوكواني سيتي',
  'richards bay fc': 'ريتشاردز باي',
  'sekhukhune united fc': 'سيكوخوني يونايتد',
  'siwelele': 'سيويليلي',
  'stellenbosch': 'ستيلينبوش',
  'ts galaxy fc': 'تي إس غالاكسي',
  'athletico-pr': 'أتلتيكو بارانينسي',
  'athletico paranaense': 'أتلتيكو بارانينسي',
  'atletico-mg': 'أتلتيكو مينيرو',
  'bahia': 'باهيا',
  'botafogo': 'بوتافوغو',
  'chapecoense': 'شابيكوينسي',
  'corinthians': 'كورينثيانز',
  'coritiba': 'كوريتيبا',
  'cruzeiro': 'كروزيرو',
  'flamengo': 'فلامنغو',
  'fluminense': 'فلومينينسي',
  'gremio': 'غريميو',
  'internacional': 'إنترناسيونال',
  'mirassol': 'ميراسول',
  'palmeiras': 'بالميراس',
  'red bull bragantino': 'ريد بول براغانتينو',
  'remo': 'ريمو',
  'santos': 'سانتوس',
  'sao paulo': 'ساو باولو',
  'vasco da gama': 'فاسكو دا غاما',
  'vitoria': 'فيتوريا',
  'america': 'أمريكا',
  'atlante': 'أتلانتي',
  'atlas': 'أطلس',
  'atletico de san luis': 'أتلتيكو سان لويس',
  'cruz azul': 'كروز أزول',
  'fc juarez': 'خواريز',
  'guadalajara': 'غوادالاخارا',
  'leon': 'ليون',
  'monterrey': 'مونتيري',
  'necaxa': 'نيكاكسا',
  'pachuca': 'باتشوكا',
  'puebla': 'بويبلا',
  'pumas unam': 'بوماس',
  'queretaro': 'كيريتارو',
  'santos laguna': 'سانتوس لاغونا',
  'tigres uanl': 'تيغريس',
  'tijuana': 'تيخوانا',
  'toluca': 'تولوكا',
  // --- MLS (1.6.2) ---
  'nashville sc': 'ناشفيل',
  'inter miami cf': 'إنتر ميامي',
  'new england revolution': 'نيو إنجلاند ريفولوشن',
  'chicago fire fc': 'شيكاغو فاير',
  'charlotte fc': 'شارلوت',
  'philadelphia union': 'فيلادلفيا يونيون',
  'columbus crew': 'كولومبوس كرو',
  'orlando city sc': 'أورلاندو سيتي',
  'fc cincinnati': 'سينسيناتي',
  'red bull new york': 'نيويورك ريد بولز',
  'new york city fc': 'نيويورك سيتي',
  'toronto fc': 'تورونتو',
  'atlanta united fc': 'أتلانتا يونايتد',
  'd.c. united': 'دي سي يونايتد',
  'cf montreal': 'مونتريال',
  'vancouver whitecaps': 'فانكوفر وايتكابس',
  'fc dallas': 'دالاس',
  'st. louis city sc': 'سانت لويس سيتي',
  'san jose earthquakes': 'سان خوسيه إيرثكويكس',
  'houston dynamo fc': 'هيوستن دينامو',
  'lafc': 'لوس أنجلوس',
  'portland timbers': 'بورتلاند تيمبرز',
  'seattle sounders fc': 'سياتل ساوندرز',
  'real salt lake': 'ريال سالت ليك',
  'minnesota united fc': 'مينيسوتا يونايتد',
  'la galaxy': 'لوس أنجلوس غالاكسي',
  'colorado rapids': 'كولورادو رابيدز',
  'san diego fc': 'سان دييغو',
  'austin fc': 'أوستن',
  'sporting kansas city': 'سبورتينغ كانساس سيتي',
  // --- Argentina (1.6.2) ---
  'instituto (cordoba)': 'إنستيتوتو',
  'boca juniors': 'بوكا جونيورز',
  'velez sarsfield': 'فيليز سارسفيلد',
  'defensa y justicia': 'ديفينسا إي خوستيسيا',
  'lanus': 'لانوس',
  "newell's old boys": 'نيويلز أولد بويز',
  'independiente': 'إندبندينتي',
  'gimnasia (mendoza)': 'خيمناسيا (ميندوزا)',
  'union (santa fe)': 'أونيون (سانتا في)',
  'platense': 'بلاتينسي',
  'san lorenzo': 'سان لورينزو',
  'estudiantes de la plata': 'إستوديانتس دي لا بلاتا',
  'talleres (cordoba)': 'تاليريس (كوردوبا)',
  'deportivo riestra': 'ديبورتيفو ريسترا',
  'central cordoba (santiago del estero)': 'سنترال كوردوبا',
  'rosario central': 'روزاريو سنترال',
  'argentinos juniors': 'أرخنتينوس جونيورز',
  'gimnasia la plata': 'خيمناسيا دي لا بلاتا',
  'river plate': 'ريفر بليت',
  'barracas central': 'باراكاس سنترال',
  'belgrano (cordoba)': 'بيلغرانو (كوردوبا)',
  'independiente rivadavia': 'إندبندينتي ريفادافيا',
  'huracan': 'هوراكان',
  'sarmiento (junin)': 'سارميينتو (خونين)',
  'tigre': 'تيغري',
  'atletico tucuman': 'أتلتيكو توكومان',
  'banfield': 'بانفيلد',
  'racing club': 'راسينغ كلوب',
  'aldosivi': 'ألدوسيفي',
  'estudiantes de rio cuarto': 'إستوديانتس دي ريو كوارتو',
  'gimnasia mendoza': 'خيمناسيا (ميندوزا)',
  'union santa fe': 'أونيون (سانتا في)',
  'riestra': 'ديبورتيفو ريسترا',
  'central cordoba': 'سنترال كوردوبا',
  'sarmiento junin': 'سارميينتو (خونين)',
  'estudiantes rio cuarto': 'إستوديانتس دي ريو كوارتو',

};

/// True when the string carries at least one Arabic letter, which is how we
/// tell a name that already reads Arabic from a provider's Latin spelling.
bool hasArabic(String s) =>
    s.runes.any((r) => r >= 0x0600 && r <= 0x06FF);

String _squash(String s) =>
    s.replaceAll(RegExp(r"[^a-z0-9]"), '');

final Map<String, String> _teamArSquashed = () {
  final m = <String, String>{};
  _teamArRaw.forEach((k, v) => m.putIfAbsent(_squash(k), () => v));
  return m;
}();

/// Arabic name for a provider club name, or the provider name itself when we
/// genuinely have no Arabic form. Diacritics and punctuation do not change
/// the answer.
String teamNameAr(String englishName) {
  final key = _norm(englishName);
  final hit = _teamArRaw[key];
  if (hit != null) return hit;
  final stripped = key
      .replaceAll(RegExp(r'^(fc|sc|cf|as|ss|ac|afc|rcd|rc|ud|us|ogc|1\.)\s+'), '')
      .trim();
  final hit2 = _teamArRaw[stripped];
  if (hit2 != null) return hit2;
  final sq = _squash(key);
  final hit3 = _teamArSquashed[sq];
  if (hit3 != null) return hit3;
  final hit4 = _teamArSquashed[_squash(stripped)];
  if (hit4 != null) return hit4;
  return englishName;
}

/// One script per table: true when every name in the list already has an
/// Arabic form, so the whole table can be drawn in Arabic. A single club with
/// no Arabic name keeps the table in the provider's Latin names instead of
/// mixing the two scripts in one list.
bool allHaveArabic(Iterable<String> englishNames) {
  var any = false;
  for (final n in englishNames) {
    if (n.trim().isEmpty) continue;
    any = true;
    if (teamNameAr(n) == n) return false;
  }
  return any;
}

/// The name to draw in a table, decided once for the whole table.
String tableTeamName(String englishName, {required bool useArabic}) =>
    useArabic ? teamNameAr(englishName) : englishName;

LeagueDef? leagueBySlug(String slug) {
  for (final l in leagues) {
    if (l.slug == slug) return l;
  }
  return null;
}
