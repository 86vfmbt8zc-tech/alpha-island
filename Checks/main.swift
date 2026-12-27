// swiftc Shared/Plain.swift Checks/main.swift -o /tmp/plain && /tmp/plain
import Foundation

var bad = 0
func check(_ given: String, _ wanted: String, tunisian: Bool = false) {
    let got = Plain.words(given, tunisian: tunisian)
    if got != wanted { bad += 1 }
    print(got == wanted ? "ok  " : "FAIL", "«\(given)» → «\(got)»", got == wanted ? "" : "wanted «\(wanted)»")
}

check("أهلًا، شنوة أحوالك؟ إن شاء الله لاباس!", "اهلا شنوة احوالك ان شاء الله لاباس".replacingOccurrences(of: "شاء", with: "شا"))
check("أُرِيدُ أَنْ أَتَحَدَّثَ مَعَكَ غَدًا.", "اريد ان اتحدث معك غدا")
check("شيء آخر، والمسؤول قال شيئًا", "شي اخر والمسوول قال شيا")
check("القائد عائد من البئر", "القايد عايد من البير")
check("قال: «تعال»… ثم سكت (قليلًا) - وذهب", "قال تعال ثم سكت قليلا وذهب")
check("نجي مع 10:30 والا ١٠:٣٠، بـ 3.5 أورو", "نجي مع 10:30 والا ١٠:٣٠ ب 3.5 اورو")
check("كلمة،كلمة.كلمة", "كلمة كلمة كلمة")
check("شوف dh4hr1.com وابعث على amine@example.com!", "شوف dh4hr1.com وابعث على amine@example.com")
check("الكتـــاب", "الكتاب")
check("Ahla, chna7walek? Labes!", "Ahla chna7walek Labes", tunisian: true)
check("so2al sghir: ma3andich l'wa9t", "soal sghir ma3andich lwa9t", tunisian: true)
check("3andi 2 billets w 25 euro", "3andi 2 billets w 25 euro", tunisian: true)
check("Hallo, wie geht's? Ich komme um 10:30 Uhr.", "Hallo wie geht's Ich komme um 10:30 Uhr")
check("L’acqua è fredda, vero?!", "L'acqua è fredda vero")
check("¿Qué tal? ¡Bien! — Sí…", "Qué tal Bien Sí")
check("un rendez-vous", "un rendez-vous")
check("你好，我们走吧。", "你好 我们走吧")
check("على الهمزة ء وحدها", "على الهمزة وحدها")
check("تمام 👍🏽 يلا", "تمام 👍🏽 يلا")
check("", "")
print(bad == 0 ? "all plain" : "\(bad) wrong")
exit(bad == 0 ? 0 : 1)
