// Shared by the three apps' links pages (/alislam/, /alquran/, /aladhan/). Each page says which
// app it is on its <main>: data-app (the name), data-scheme (the app's own URL scheme, which is
// also its folder here) and data-store (its App Store id). The link grammar is the same in all
// three apps (iPhone/Helpers/System/AppLink.swift).
(function () {
  "use strict";
  var main = document.querySelector("main[data-scheme]");
  if (!main) return;
  var APP = main.getAttribute("data-app");
  var SCHEME = main.getAttribute("data-scheme");
  var STORE = "https://apps.apple.com/app/id" + main.getAttribute("data-store");
  var BOOKS = {
    bukhari: "Sahih al-Bukhari", muslim: "Sahih Muslim", ibnmajah: "Sunan Ibn Majah",
    abudawud: "Sunan Abi Dawud", tirmidhi: "Jami‘ at-Tirmidhi", nasai: "Sunan an-Nasa’i",
    malik: "Muwatta Malik", ahmed: "Musnad Ahmad", darimi: "Sunan ad-Darimi",
    qudsi40: "Forty Hadith Qudsi", nawawi40: "The Forty Hadith of Imam Nawawi",
    shahwaliullah40: "Forty Hadith of Shah Waliullah", aladab_almufrad: "Al-Adab Al-Mufrad",
    shamail_muhammadiyah: "Shama’il Muhammadiyah", riyad_assalihin: "Riyad as-Salihin",
    mishkat_almasabih: "Mishkat al-Masabih", bulugh_almaram: "Bulugh al-Maram"
  };
  var RESOURCES = {
    arabicalphabet: "Arabic Alphabet", quranwords: "Quran Words", arabicpractice: "Arabic Practice",
    grammarfoundations: "Grammar Foundations", arabicgrammar: "Grammar Course", grammarpractice: "Grammar Practice",
    tajweedfoundations: "Tajweed Foundations", tajweedcourse: "Tajweed Course", tajweedpractice: "Tajweed Practice",
    commonadhkar: "Dhikr & Remembrances", commonduas: "Dua & Supplications", tasbihcounter: "Tasbih Counter",
    namesofallah: "99 Names of Allah", zakahcalculator: "Zakah Calculator",
    inheritancecalculator: "Inheritance Calculator", hijricalendarconverter: "Hijri Date Converter",
    masjidlocator: "Masjid Locator", halalfoodlocator: "Halal Food Locator", islamicwallpapers: "Islamic Wallpapers",
    pillarsandbasics: "Pillars & Beliefs", howtoguides: "How-To Guides", miraclesofquran: "Miracles of the Quran",
    miraclesofprophets: "Miracles of the Prophets", propheciesofprophet: "Prophecies of the Prophet",
    sunnahsofprophet: "Sunnahs of the Prophet", provingislam: "Proving Islam", askai: "Ask AI"
  };
  // The pages of Tajweed Foundations, by the key a link carries (`TajweedTopic.linkKey` in the app).
  var TAJWEED = {
    overview: "Tajweed Overview", improving: "Improving Your Recitation", lips: "Lip Movement",
    makharij: "Makhaarij (Articulation)", sifaat: "Sifaat (Letter Qualities)", "heavy-light": "Heavy and Light",
    "shams-qamar": "Shams and Qamar", madd: "Madd (Elongation)", qalqalah: "Qalqalah",
    "noon-sakinah": "Noon Sakinah and Tanween", "meem-sakinah": "Meem Sakinah",
    "mushaf-hints": "Tajweed Hints in the Mushaf", sukoon: "The 4 Sukoon", "hamzatul-wasl": "Hamzatul Wasl",
    waqf: "Waqf (Stopping)"
  };
  // The pages of Grammar Foundations, by the key a link carries (`GrammarFoundation.linkKey` in the app).
  var FOUNDATIONS = {
    overview: "Grammar Foundations", "word-kinds": "Noun, Verb or Harf", roots: "Roots and Patterns",
    "three-cases": "The Three Cases", "gender-number": "Gender and Number", "the-and-a": "The and A",
    pronouns: "Pronouns", tenses: "The Verb Tenses", "verb-forms": "The Verb Forms",
    "two-sentences": "The Two Sentences", "idaafah-adjectives": "IDaafah and Adjectives",
    "little-words": "Little Words", numbers: "Numbers",
    "what-changes": "What Changes, What Stays", two: "Two of a Thing",
    "sound-plurals": "Plurals by Ending", "broken-plurals": "Broken Plurals",
    "every-noun-ending": "Every Noun Ending", "no-tanween": "Nouns Without Tanwīn",
    "five-nouns": "The Five Nouns", "hidden-endings": "Endings You Cannot See",
    "who-does-it": "He, She, They", passive: "It Was Done",
    "weak-letters": "Weak Letters", "verb-endings": "The Verb's Three Endings",
    "five-verbs": "The Five Verbs", "verb-kasrah": "A Kasrah on a Verb"
  };
  // The lessons of the Grammar Course, by the key a link carries (`ArabicGrammarTopic.linkKey`
  // in the app). `basics`, Basic Grammar's key before the course, opens The Last Mark.
  var GRAMMAR = {
    overview: "What Grammar Is", "word-kinds": "Noun, Verb or Harf", roots: "Roots and Patterns",
    endings: "The Last Mark: Why Endings Change", basics: "The Last Mark: Why Endings Change",
    gender: "Masculine and Feminine", plurals: "One, Two, Many", "broken-plurals": "Broken Plurals",
    definite: "Definite and Indefinite", noun: "The Three Cases", diptotes: "Nouns Without Tanween",
    "five-nouns": "The Five Nouns", pronouns: "I, You, He", "attached-pronouns": "My, Your, His",
    pointing: "This, That and Who", harf: "In, From, To", "and-then-not": "And, Then, Not",
    verb: "The Past", present: "The Present and the Command", moods: "The Present’s Three Moods", "five-verbs": "The Five Verbs",
    "verb-forms": "The Verb Forms", "weak-verbs": "Weak Verbs", derived: "Nouns Made from Verbs",
    nominal: "The Nominal Sentence", verbal: "The Verbal Sentence", idaafah: "IDaafah", adjectives: "Adjectives",
    kaana: "Kaana and Its Sisters", inna: "Inna and Its Sisters", objects: "The Five Objects",
    "haal-tamyeez": "Haal and Tamyeez", counting: "Numbers and Counting", exception: "Exception with Illaa", negation: "Negation and Questions",
    conditional: "If and Then", faatiha: "Al-Faatiha, Word by Word", "in-numbers": "Grammar Stats",
    terms: "Grammar Terms"
  };
  var KINDS = ["quran", "hadith", "article", "sunnah", "prophecy", "sign", "miracle", "name", "islam", "tajweed",
               "lesson", "grammar", "foundation", "tafsir", "translations", "qiraah", "explanation", "dua", "dhikr", "letter", "arabic", "tab"];
  var SAFE = /^[A-Za-z0-9._:\-]{1,96}$/;

  // The link is one key=value pair. An older or hand-made link may carry it as a path
  // (/alislam/quran/2/255, which 404.html hands over after a #); both are read the same way.
  function pair() {
    var query = new URLSearchParams(location.search);
    for (var i = 0; i < KINDS.length; i++) {
      var value = query.get(KINDS[i]);
      if (value && SAFE.test(value)) return [KINDS[i], value];
    }
    var rest = location.hash.replace(/^#\/?/, "");
    var parts = rest.split("/").filter(Boolean);
    if (parts.length > 1 && KINDS.indexOf(parts[0].toLowerCase()) >= 0) {
      var joined = parts.slice(1).join(":");
      if (SAFE.test(joined)) return [parts[0].toLowerCase(), joined];
    }
    return null;
  }

  // A run of ayahs and a hadith chapter add a second pair to the first: quran=2:255&to=257 and
  // hadith=bukhari&chapter=11. An app from before them reads the first pair alone.
  var NARROWS = { quran: "to", hadith: "chapter" };
  function narrowing(kind) {
    var name = NARROWS[kind];
    var value = name ? new URLSearchParams(location.search).get(name) : null;
    return value && /^[0-9]{1,4}$/.test(value) ? [name, value] : null;
  }

  function describe(kind, value, extra) {
    var lower = value.toLowerCase();
    if (kind === "quran") {
      var q = value.split(/[:.\-]/);
      var last = extra ? extra[1] : q[2];
      if (q.length > 1 && last && last !== q[1]) return ["Quran " + q[0] + ":" + q[1] + "\u2013" + last, "Ayahs of the Quran."];
      return q.length > 1 ? ["Quran " + q[0] + ":" + q[1], "An ayah of the Quran."] : ["Surah " + q[0], "A surah of the Quran."];
    }
    if (kind === "hadith") {
      var cut = lower.indexOf(":");
      var slug = cut < 0 ? lower : lower.slice(0, cut);
      var ref = cut < 0 ? "" : lower.slice(cut + 1);
      var book = BOOKS[slug] || "A hadith";
      var chapter = extra && cut < 0 ? extra[1] : (ref.indexOf("ch-") === 0 ? ref.slice(3) : "");
      if (chapter) return [book + ", Chapter " + chapter, "A chapter of hadith."];
      if (!ref || ref.indexOf("id-") === 0) return [book, cut < 0 ? "A book of hadith." : "A hadith."];
      if (ref.indexOf("intro-") === 0) return [book + ", Introduction " + ref.slice(6), "A hadith."];
      return [book + " " + ref, "A hadith."];
    }
    if (kind === "name") return ["The 99 Names of Allah", "Name " + value + " of the 99."];
    if (kind === "dua") return ["A dua", "A supplication from Dua & Supplications."];
    if (kind === "dhikr") return ["A dhikr", "A remembrance from Dhikr & Remembrances."];
    if (kind === "letter") return ["A letter of the Arabic alphabet", "Its forms, its sound and where it is made."];
    if (kind === "arabic") return ["Arabic Alphabet", "A page of the Arabic Alphabet."];
    if (kind === "islam") return [RESOURCES[lower] || APP, "A page of " + APP + "."];
    if (kind === "article") return ["An article", "From Pillars & Beliefs, the How-To Guides or Proving Islam."];
    if (kind === "sunnah") return ["A sunnah of the Prophet ﷺ", "From Sunnahs of the Prophet."];
    if (kind === "prophecy") return ["A prophecy of the Prophet ﷺ", "From Prophecies of the Prophet."];
    if (kind === "sign") return ["A sign given to the prophets", "From Miracles of the Prophets."];
    if (kind === "miracle") return ["A miracle of the Quran", "From Miracles of the Quran."];
    if (kind === "tajweed") return [TAJWEED[lower] || "Tajweed Foundations", "A page of Tajweed Foundations."];
    if (kind === "lesson") return ["A tajweed lesson", "A lesson of the Tajweed Course."];
    if (kind === "grammar") return [GRAMMAR[lower] || "Grammar Course", "A lesson of the Grammar Course."];
    if (kind === "foundation") return [FOUNDATIONS[lower] || "Grammar Foundations", "A page of Grammar Foundations."];
    if (kind === "tafsir" || kind === "translations" || kind === "qiraah") {
      var a = value.split(/[:.\-]/);
      var where = "Quran " + a[0] + ":" + (a[1] || "");
      if (kind === "tafsir") return ["Tafsir of " + where, "The tafsir of an ayah."];
      if (kind === "translations") return ["Translation Comparison of " + where, "An ayah in every translation."];
      return ["Qiraah Comparison of " + where, "An ayah in every riwayah."];
    }
    if (kind === "explanation") {
      var at = lower.indexOf(":");
      if (at < 0) return ["A hadith explained", "From the Hadith Encyclopedia."];
      var explained = BOOKS[lower.slice(0, at)];
      var number = lower.slice(at + 1);
      return [explained && number.indexOf("id-") !== 0 ? "Explanation of " + explained + " " + number : "A hadith explained",
              "A hadith and its explanation."];
    }
    return ["Open in " + APP, ""];
  }

  var found = pair();
  var open = document.getElementById("open");
  if (found) {
    var extra = narrowing(found[0]);
    var text = describe(found[0], found[1], extra);
    document.getElementById("what").textContent = text[0];
    document.title = text[0] + " · " + APP;
    if (text[1]) {
      document.getElementById("about").textContent =
        text[1] + " It opens in " + APP + ", a free app for iPhone, iPad, Mac and Apple Watch.";
    }
    open.href = SCHEME + "://open?" + encodeURIComponent(found[0]) + "=" + encodeURIComponent(found[1]).replace(/%3A/g, ":") +
      (extra ? "&" + extra[0] + "=" + extra[1] : "");
  }

  // An iPhone or iPad that reaches this page does not have the app (with the app, the link opens
  // it and this page never loads), so it goes on to the App Store. Once per visit: coming back
  // from the store leaves the page and its two buttons in place.
  var ua = navigator.userAgent || "";
  var handheld = /iPhone|iPad|iPod/.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1);
  var seen = false;
  try { seen = sessionStorage.getItem(SCHEME + "-store") === "1"; sessionStorage.setItem(SCHEME + "-store", "1"); } catch (e) {}
  if (handheld && !seen) {
    document.getElementById("note").textContent = "Taking you to the App Store…";
    var timer = setTimeout(function () { location.href = STORE; }, 1600);
    open.addEventListener("click", function () {
      clearTimeout(timer);
      document.getElementById("note").textContent = "";
    });
  }
})();
