import UIKit

/// تخطيط لوحة آبل العربية، مقيس من النظام نفسه. الصفوف الثلاثة ثم صف القاعدة.
enum Cap: Equatable {
    case letter(String)
    case shift, delete, digits, letters, symbols, emoji, globe, space, ret, mic, dict
}

enum Layout {
    // ما قيس من المحاكي: 11 / 11 / (شفت + 8 + حذف) ، ثم القاعدة.
    static let arabic: [[Cap]] = [
        "ض ص ث ق ف غ ع ه خ ح ج".split(separator: " ").map { .letter(String($0)) },
        "ش س ي ب ل ا ت ن م ك ة".split(separator: " ").map { .letter(String($0)) },
        [.shift] + "ئ ء ظ ط ذ د ز ر و".split(separator: " ").map { .letter(String($0)) } + [.delete],
    ]
    // لوحة أعداد عربية — الأرقام تتبع ضبط الهاتف، فالعرض يصير وقت التشغيل.
    static let digitsRows: [[String]] = [
        ["١","٢","٣","٤","٥","٦","٧","٨","٩","٠"],
        ["-","/",":","؛","(",")","…","&","@","«"],
        ["»",".","،","؟","!","'","\""],
    ]
    static let symbolRows: [[String]] = [
        ["[","]","{","}","#","٪","^","*","+","="],
        ["_","\\","|","~","<",">","€","$","£","•"],
        ["%",".","،","؟","!","'","\""],
    ]
}
